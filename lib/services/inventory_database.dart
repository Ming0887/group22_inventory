import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import '../models/product.dart';

/// SQLite is the on-device source of truth for the demo.
/// No fake REST endpoint or cloud syncing is claimed here.
class InventoryDatabase {
  /// A device may be shared by several signed-in users.  Keeping one SQLite
  /// file per account prevents one user's cached inventory appearing in the
  /// next user's offline session after logout.
  final String ownerKey;
  Database? _database;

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
      version: 1,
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
        // Only seed ONCE, on brand-new database creation.
        final now = DateTime.now();
        final samples = <Product>[
          Product(
            name: 'Fresh Milk',
            category: 'Dairy',
            quantity: 10,
            minStock: 5,
            expiryDate: now.add(const Duration(days: 2)),
            sku: 'DR-001',
          ),
          Product(
            name: 'Bread',
            category: 'Food',
            quantity: 5,
            minStock: 10,
            expiryDate: now.add(const Duration(days: 1)),
            sku: 'FD-002',
          ),
          Product(
            name: 'Orange Juice',
            category: 'Drinks',
            quantity: 24,
            minStock: 5,
            expiryDate: now.add(const Duration(days: 11)),
            sku: 'DR-003',
          ),
          Product(
            name: 'Eggs',
            category: 'Food',
            quantity: 30,
            minStock: 10,
            expiryDate: now.add(const Duration(days: 8)),
            sku: 'FD-004',
          ),
          Product(
            name: 'Cheese',
            category: 'Dairy',
            quantity: 3,
            minStock: 5,
            expiryDate: now.add(const Duration(days: 15)),
            sku: 'DY-005',
          ),
          Product(
            name: 'Mineral Water',
            category: 'Drinks',
            quantity: 50,
            minStock: 10,
            expiryDate: now.add(const Duration(days: 90)),
            sku: 'DR-006',
          ),
          Product(
            name: 'Biscuits',
            category: 'Food',
            quantity: 20,
            minStock: 5,
            expiryDate: now.subtract(const Duration(days: 2)),
            sku: 'FD-007',
          ),
          Product(
            name: 'Chocolate',
            category: 'Others',
            quantity: 15,
            minStock: 5,
            expiryDate: now.add(const Duration(days: 30)),
            sku: 'OT-008',
          ),
        ];
        for (final sample in samples) {
          await db.insert('products', sample.toMap());
        }
      },
    );
    return _database!;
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

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
