import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import '../models/product.dart';

/// One queued write that still has to reach the backend. The payload is stored
/// as JSON text so a new operation type can be added without another migration.
class PendingOp {
  final int id;

  /// `create`, `update` or `delete`.
  final String op;

  /// Client-generated idempotency key shared with `public.products.client_ref`.
  final String clientRef;
  final Map<String, Object?> payload;
  final int retryCount;
  final String createdAt;

  const PendingOp({
    required this.id,
    required this.op,
    required this.clientRef,
    required this.payload,
    required this.retryCount,
    required this.createdAt,
  });

  factory PendingOp.fromMap(Map<String, Object?> row) {
    final raw = row['payload'];
    final decoded = raw is String && raw.trim().isNotEmpty
        ? jsonDecode(raw)
        : const <String, Object?>{};
    return PendingOp(
      id: row['id'] as int,
      op: row['op'] as String,
      clientRef: row['client_ref'] as String,
      payload: decoded is Map
          ? decoded.map((key, value) => MapEntry(key.toString(), value))
          : <String, Object?>{},
      retryCount: (row['retry_count'] as int?) ?? 0,
      createdAt: row['created_at'] as String? ?? '',
    );
  }
}

/// SQLite is the on-device source of truth for the demo.
/// No fake REST endpoint or cloud syncing is claimed here.
class InventoryDatabase {
  /// A device may be shared by several signed-in users.  Keeping one SQLite
  /// file per account prevents one user's cached inventory appearing in the
  /// next user's offline session after logout.
  final String ownerKey;
  Database? _database;

  /// 1 = products only (shipped). 2 = products + pending_ops offline queue.
  /// 3 = seeded sample rows removed so the inventory holds real records only.
  /// 4 = one row per product name, enforced by `products_unique_name_idx`.
  static const int _schemaVersion = 4;

  InventoryDatabase({this.ownerKey = 'anonymous'});

  String get _databaseName {
    final encoded = base64Url
        .encode(utf8.encode(ownerKey.trim().toLowerCase()))
        .replaceAll('=', '');
    return 'smartstock_inventory_$encoded.db';
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    final path = '${await getDatabasesPath()}/$_databaseName';
    _database = await openDatabase(
      path,
      version: _schemaVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE products (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            sku TEXT NOT NULL DEFAULT '',
            quantity INTEGER NOT NULL,
            min_stock INTEGER NOT NULL,
            expiry_date TEXT NOT NULL,
            image_path TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT ''
          )
        ''');
        // A brand-new install starts with an empty inventory. Sample rows used
        // to be seeded here, which duplicated records the user entered by hand
        // (for example a seeded "Cheese" next to a real "Cheese"). Every row in
        // `products` now comes from the user or from Supabase.
        await _createPendingOpsTable(db);
        await _createProductNameIndex(db);
      },
      // Version 2 only adds the offline write queue; the `products` table is
      // left untouched so an upgrade never loses an inventory. Version 3 wipes
      // the sample rows an older build had seeded, matched on name + SKU so a
      // product the user added themselves is never touched. Version 4 folds
      // any remaining same-name rows into the oldest one and then refuses new
      // duplicates at the storage layer.
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createPendingOpsTable(db);
        }
        if (oldVersion < 3) {
          await _deleteSeededRows(db);
        }
        if (oldVersion < 4) {
          await _mergeDuplicateNames(db);
          await _createProductNameIndex(db);
        }
      },
    );
    return _database!;
  }

  /// Name + SKU pairs written by the seeding code that no longer ships. Only an
  /// exact pair match is deleted, so a genuine user record with the same name
  /// but a different (or empty) SKU survives.
  static const List<List<String>> _seededSamples = [
    ['Fresh Milk', 'DR-001'],
    ['Bread', 'FD-002'],
    ['Orange Juice', 'DR-003'],
    ['Eggs', 'FD-004'],
    ['Cheese', 'DY-005'],
    ['Mineral Water', 'DR-006'],
    ['Biscuits', 'FD-007'],
    ['Chocolate', 'OT-008'],
  ];

  static Future<void> _deleteSeededRows(Database db) async {
    for (final sample in _seededSamples) {
      await db.delete(
        'products',
        where: 'name = ? AND sku = ?',
        whereArgs: [sample[0], sample[1]],
      );
    }
  }

  /// The storage-level half of the one-row-per-name rule. The expression index
  /// mirrors [productNameKey] (`trim` + `lower`), so "Cheese", " cheese " and
  /// "CHEESE" collide exactly the way the form and the ViewModel expect.
  ///
  /// This is the layer that cannot be bypassed: even a code path that forgets
  /// to call the ViewModel guard (a future import, a replay from the offline
  /// queue) fails here instead of writing a second row.
  static Future<void> _createProductNameIndex(Database db) async {
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS products_unique_name_idx
      ON products (lower(trim(name)))
    ''');
  }

  /// Version 4 migration step: an inventory that already holds "Cheese" twice
  /// must be fixed before a unique index can be created. The oldest row (lowest
  /// id) is kept, the quantities are summed into it - a duplicated entry is
  /// almost always the same physical stock counted twice - and the extra rows
  /// are deleted so nothing silently disappears from the total.
  static Future<void> _mergeDuplicateNames(Database db) async {
    final rows = await db.query(
      'products',
      columns: ['id', 'name', 'quantity'],
      orderBy: 'id ASC',
    );
    final kept = <String, int>{}; // nameKey -> surviving row id
    final merged = <int, int>{}; // surviving row id -> summed quantity
    final duplicates = <int>[];
    for (final row in rows) {
      final key = productNameKey(row['name'] as String? ?? '');
      final id = row['id'] as int;
      final quantity = (row['quantity'] as int?) ?? 0;
      final survivor = kept[key];
      if (survivor == null) {
        kept[key] = id;
        merged[id] = quantity;
      } else {
        merged[survivor] = (merged[survivor] ?? 0) + quantity;
        duplicates.add(id);
      }
    }
    if (duplicates.isEmpty) return;
    for (final entry in merged.entries) {
      final original = rows.firstWhere((row) => row['id'] == entry.key);
      if ((original['quantity'] as int?) == entry.value) continue;
      await db.update(
        'products',
        {'quantity': entry.value},
        where: 'id = ?',
        whereArgs: [entry.key],
      );
    }
    await db.delete(
      'products',
      where: 'id IN (${List.filled(duplicates.length, '?').join(',')})',
      whereArgs: duplicates,
    );
  }

  /// Queued writes stay in SQLite until the matching backend call succeeds, so
  /// an operation created offline survives a restart of the app.
  static Future<void> _createPendingOpsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_ops (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        op TEXT NOT NULL,
        client_ref TEXT NOT NULL,
        payload TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<List<Product>> all() async {
    final db = await database;
    final rows = await db.query('products', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(Product.fromMap).toList();
  }

  Future<int> insert(Product product) async {
    final row = product.toMap();
    if (product.id != null) row['id'] = product.id;
    return (await database).insert('products', row);
  }

  Future<void> replaceAll(List<Product> products) async {
    final db = await database;
    await db.transaction((transaction) async {
      await transaction.delete('products');
      for (final product in products) {
        final row = product.toMap();
        if (product.id != null) row['id'] = product.id;
        await transaction.insert('products', row);
      }
    });
  }

  Future<void> update(Product product) async {
    if (product.id == null) {
      throw StateError('Cannot edit a product without an ID');
    }
    await (await database).update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<void> delete(int id) async {
    final db = await database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  /// Records a write that still has to reach the backend. `created_at` is UTC
  /// ISO-8601 so ordering survives both restarts and time-zone changes.
  Future<int> enqueuePendingOp(
    String op,
    String clientRef,
    Map<String, Object?> payload,
  ) async {
    final db = await database;
    return db.insert('pending_ops', {
      'op': op,
      'client_ref': clientRef,
      'payload': jsonEncode(payload),
      'retry_count': 0,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Oldest first: the replay loop must apply operations in the order the user
  /// made them, otherwise a delete could overtake its own create.
  Future<List<PendingOp>> fetchPendingOps() async {
    final db = await database;
    final rows = await db.query(
      'pending_ops',
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(PendingOp.fromMap).toList();
  }

  Future<void> deletePendingOp(int id) async {
    final db = await database;
    await db.delete('pending_ops', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> incrementPendingOpRetry(int id) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE pending_ops SET retry_count = retry_count + 1 WHERE id = ?',
      [id],
    );
  }

  Future<int> pendingOpCount() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS pending_count FROM pending_ops',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
