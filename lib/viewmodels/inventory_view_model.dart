import 'dart:math';

import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../services/inventory_database.dart';
import '../services/product_image_storage.dart';
import '../services/inventory_api_service.dart';
import '../services/notification_service.dart';

/// MVVM state: the UI reacts to SQLite cache changes and optional REST refreshes.
///
/// Writes are offline-first. A create/update/delete is persisted locally plus
/// queued in `pending_ops`, then replayed against the backend as soon as it is
/// reachable. A failed replay keeps the operation queued instead of losing the
/// user's edit.
class InventoryViewModel extends ChangeNotifier {
  final InventoryDatabase _database;
  final ProductImageStorage _photos;
  final InventoryApiService _api;
  List<Product> products = [];
  bool isLoading = true;
  String? error;
  bool _sessionExpired = false;
  bool _offline = false;
  bool _syncPending = false;
  int _pendingOpsCount = 0;
  String? _token;
  final Random _random = Random();

  /// Names that a replayed create could not use because the product already
  /// existed. Populated by [flushPendingOps] so the UI can explain why a draft
  /// silently disappeared from the queue.
  final List<String> rejectedDuplicateNames = [];

  bool get hasRejectedDuplicates => rejectedDuplicateNames.isNotEmpty;

  InventoryViewModel({
    String ownerKey = 'anonymous',
    InventoryDatabase? database,
    ProductImageStorage? photos,
    InventoryApiService? api,
  }) : _database = database ?? InventoryDatabase(ownerKey: ownerKey),
       _photos = photos ?? ProductImageStorage(ownerKey: ownerKey),
       _api = api ?? InventoryApiService();

  /// True once the backend rejected our token. The UI is expected to send the
  /// user back to the login screen and then call [acknowledgeSessionExpired].
  bool get sessionExpired => _sessionExpired;

  /// True when the last backend call failed for a reason other than an expired
  /// token, i.e. the cache below is what the user is actually seeing.
  bool get isOffline => _offline;

  /// True while queued operations are being replayed.
  bool get syncPending => _syncPending;

  /// Number of writes still waiting for the backend.
  int get pendingOpsCount => _pendingOpsCount;

  void acknowledgeSessionExpired() {
    if (!_sessionExpired) return;
    _sessionExpired = false;
    notifyListeners();
  }

  void _markSessionExpired() {
    if (_sessionExpired) return;
    _sessionExpired = true;
    notifyListeners();
  }

  Future<void> load({String? token}) async {
    if (token != null && token.isNotEmpty) {
      _token = token;
    }
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      // Cache-first: dashboard works instantly/offline, then an API refresh can
      // update every listening screen through this same notifier.
      products = await _database.all();
      _pendingOpsCount = await _database.pendingOpCount();
      if (_token != null && _token!.isNotEmpty) {
        await refreshFromApi(_token!, silent: true);
      }
      // Anything queued before the last shutdown gets another attempt now.
      await flushPendingOps();
      await _notifyInventory();
    } catch (e) {
      error = 'Unable to open offline inventory: $e';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshFromApi(String token, {bool silent = false}) async {
    if (!silent) {
      isLoading = true;
      error = null;
      notifyListeners();
    }
    try {
      final remote = await _api.fetchProducts(token);
      _offline = false;
      if (_api.hasRemoteBackend) {
        // An empty server response is meaningful: it must clear a stale local
        // cache rather than leave deleted cloud products on screen. It is NOT
        // meaningful while local writes are still queued - replacing the cache
        // would silently discard them.
        if (await _database.pendingOpCount() == 0) {
          await _database.replaceAll(remote);
        }
        products = await _database.all();
      }
      _pendingOpsCount = await _database.pendingOpCount();
      await _notifyInventory();
    } on SessionExpiredException catch (e) {
      // A dead token is not a network hiccup: surface it so the UI can sign out
      // instead of leaving a stale dashboard on screen.
      _markSessionExpired();
      if (!silent) error = 'Could not refresh inventory from API: $e';
    } catch (e) {
      // Offline / backend unreachable: keep the local cache untouched and only
      // report why a refresh did not happen.
      _offline = true;
      if (!silent) error = 'Could not refresh inventory from API: $e';
    } finally {
      if (!silent) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> addProduct(Product draft) async {
    // The inventory keeps one row per name: adding "cheese" while "Cheese"
    // exists would split the stock across two entries. Refuse before anything
    // is written so the caller can tell the user to edit the existing product.
    _ensureNameAvailable(draft.name);
    final saved = draft.copyWith(
      imagePath: await _photos.keep(draft.imagePath),
    );
    final clientRef = _newClientRef();
    int localId;
    try {
      // A brand-new product always gets a local row first so the list updates
      // even when the device never reaches the backend.
      localId = await _database.insert(_withoutId(saved));
      await _database.enqueuePendingOp('create', clientRef, {
        'clientRef': clientRef,
        'localId': localId,
        'id': localId,
        'product': saved.toMap(),
      });
    } catch (e) {
      if (saved.imagePath != draft.imagePath) {
        await _photos.removeIfManaged(saved.imagePath);
      }
      rethrow;
    }
    await _publishLocalState();
    await _attemptSync();
  }

  Future<void> updateProduct(Product draft) async {
    if (draft.id == null) throw StateError('Missing product ID');
    _ensureNameAvailable(draft.name, ignoreId: draft.id);
    final old = products.firstWhere((p) => p.id == draft.id);
    final saved = draft.copyWith(
      imagePath: await _photos.keep(draft.imagePath),
    );
    final clientRef = _newClientRef();
    await _database.update(saved);
    if (old.imagePath != saved.imagePath) {
      await _photos.removeIfManaged(old.imagePath);
    }
    final queuedCreate = await _pendingCreateFor(saved.id);
    if (queuedCreate != null) {
      // The server has never seen this row, so an update would fail. Fold the
      // edit into the queued create instead and keep the same client_ref.
      await _database.deletePendingOp(queuedCreate.id);
      await _database.enqueuePendingOp('create', queuedCreate.clientRef, {
        'clientRef': queuedCreate.clientRef,
        'localId': saved.id,
        'id': saved.id,
        'product': saved.toMap(),
      });
    } else {
      await _database.enqueuePendingOp('update', clientRef, {
        'clientRef': clientRef,
        'localId': saved.id,
        'id': saved.id,
        'product': saved.toMap(),
      });
    }
    await _publishLocalState();
    await _attemptSync();
  }

  Future<void> deleteProduct(Product product) async {
    if (product.id == null) return;
    final id = product.id!;
    final clientRef = _newClientRef();
    final queuedCreate = await _pendingCreateFor(id);
    await _database.delete(id);
    await _photos.removeIfManaged(product.imagePath);
    if (queuedCreate != null) {
      // Deleting a row that only exists locally: drop its queued create rather
      // than asking the backend to delete something it never stored.
      await _database.deletePendingOp(queuedCreate.id);
    } else {
      await _database.enqueuePendingOp('delete', clientRef, {
        'clientRef': clientRef,
        'id': id,
      });
    }
    await _publishLocalState();
    await _attemptSync();
  }

  /// Replays queued writes oldest-first. Replaying stops at the first failure so
  /// a later operation can never overtake an earlier one; the failing operation
  /// keeps its place in the queue with an incremented retry counter.
  Future<void> flushPendingOps() async {
    // A dead session cannot be replayed: every call would be rejected again.
    if (_sessionExpired || _syncPending) return;
    if (!_api.hasRemoteBackend) return;
    _syncPending = true;
    notifyListeners();
    var replayedAny = false;
    try {
      final ops = await _database.fetchPendingOps();
      for (final op in ops) {
        try {
          await _replay(op);
          await _database.deletePendingOp(op.id);
          replayedAny = true;
        } on SessionExpiredException {
          _markSessionExpired();
          break;
        } on DuplicateProductNameException catch (e) {
          // Another device took this name while the draft was queued, so the
          // replay can never succeed. Drop the local row and the operation
          // instead of blocking every later operation behind it, and keep the
          // name so the UI can tell the user which draft was discarded.
          final localId = _intFrom(op.payload['localId']);
          if (localId != null) await _database.delete(localId);
          await _database.deletePendingOp(op.id);
          final name = e.displayName;
          if (name.isNotEmpty && !rejectedDuplicateNames.contains(name)) {
            rejectedDuplicateNames.add(name);
          }
          replayedAny = true;
        } catch (_) {
          await _database.incrementPendingOpRetry(op.id);
          _offline = true;
          break;
        }
      }
    } finally {
      if (replayedAny) {
        products = await _database.all();
      }
      _pendingOpsCount = await _database.pendingOpCount();
      _syncPending = false;
      notifyListeners();
    }
    if (replayedAny) await _notifyInventory();
  }

  Future<void> _replay(PendingOp op) async {
    switch (op.op) {
      case 'create':
        final local = _productFromPayload(op);
        final cloud = await _api.create(
          local,
          token: _token ?? '',
          clientRef: op.clientRef,
        );
        await _adoptCloudProduct(op, local, cloud);
        break;
      case 'update':
        final local = _productFromPayload(op);
        final cloud = await _api.update(local, token: _token ?? '');
        await _adoptCloudProduct(op, local, cloud);
        break;
      case 'delete':
        final id = _intFrom(op.payload['id']);
        if (id != null) {
          await _api.delete(id, token: _token ?? '');
        }
        break;
      default:
        throw StateError('Unknown pending operation "${op.op}".');
    }
  }

  /// Mirrors the backend answer into the cache. A create that came back with a
  /// server id replaces the temporary local row, so later edits and deletes use
  /// the id the backend actually knows.
  Future<void> _adoptCloudProduct(
    PendingOp op,
    Product local,
    Product cloud,
  ) async {
    final localId = _intFrom(op.payload['localId']);
    if (cloud.imagePath != local.imagePath) {
      await _photos.removeIfManaged(local.imagePath);
    }
    if (cloud.id == null) return;
    if (localId != null && localId != cloud.id) {
      await _database.delete(localId);
      // The server row wins: any other local row holding the same name is
      // dropped first, otherwise the storage-level unique index would reject
      // the insert and leave the queue stuck on this operation.
      final key = cloud.nameKey;
      for (final other in await _database.all()) {
        if (other.id != cloud.id && other.nameKey == key) {
          final otherId = other.id;
          if (otherId != null) await _database.delete(otherId);
        }
      }
      await _database.insert(cloud);
    } else {
      await _database.update(cloud);
    }
  }

  Future<void> _attemptSync() async {
    if (!_api.hasRemoteBackend || _sessionExpired) return;
    await flushPendingOps();
  }

  /// Local state is authoritative for the UI now, so publish it before any
  /// network work happens.
  Future<void> _publishLocalState() async {
    products = await _database.all();
    _pendingOpsCount = await _database.pendingOpCount();
    notifyListeners();
    await _notifyInventory();
  }

  /// Shared guard for the one-row-per-name rule. [ignoreId] keeps an edit of
  /// the product itself from colliding with its own name.
  void _ensureNameAvailable(String name, {int? ignoreId}) {
    final key = productNameKey(name);
    for (final product in products) {
      if (ignoreId != null && product.id == ignoreId) continue;
      if (product.nameKey == key) throw DuplicateProductNameException(name);
    }
  }

  Future<PendingOp?> _pendingCreateFor(int? localId) async {
    if (localId == null) return null;
    try {
      final ops = await _database.fetchPendingOps();
      for (final op in ops) {
        if (op.op != 'create') continue;
        if (_intFrom(op.payload['localId']) == localId) return op;
      }
    } catch (_) {
      // A queue read failure must not block the local write.
    }
    return null;
  }

  Product _productFromPayload(PendingOp op) {
    final raw = op.payload['product'];
    final row = raw is Map
        ? raw.map((key, value) => MapEntry(key.toString(), value))
        : <String, Object?>{};
    row['id'] ??= op.payload['localId'] ?? op.payload['id'];
    return Product.fromMap(row);
  }

  int? _intFrom(Object? value) => switch (value) {
    int value => value,
    num value => value.toInt(),
    String value => int.tryParse(value),
    _ => null,
  };

  Product _withoutId(Product product) => Product(
    name: product.name,
    category: product.category,
    sku: product.sku,
    quantity: product.quantity,
    minStock: product.minStock,
    expiryDate: product.expiryDate,
    imagePath: product.imagePath,
    notes: product.notes,
  );

  /// Idempotency key shared with `public.products.client_ref`. Built from the
  /// clock plus a random suffix; no extra package is required.
  String _newClientRef() {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = _random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
    return '$stamp-$suffix';
  }

  Future<void> _notifyInventory() async {
    // Inventory persistence must not fail merely because the operating system
    // declines a notification permission or the notification plug-in errors.
    try {
      await NotificationService.instance.showInventoryAlert(products);
      // Per-product reminders survive the app being closed, so they are
      // rescheduled whenever the inventory they describe changes.
      await NotificationService.instance.scheduleExpiryAlerts(products);
    } catch (_) {
      // The in-app Alerts page remains the reliable fallback.
    }
  }

  int get expiringCount =>
      products.where((p) => p.status == 'Expiring Soon').length;
  int get expiredCount => products.where((p) => p.status == 'Expired').length;
  int get lowStockCount =>
      products.where((p) => p.quantity <= p.minStock).length;

  @override
  void dispose() {
    // close() completes asynchronously and is harmless during widget teardown.
    _database.close();
    super.dispose();
  }
}
