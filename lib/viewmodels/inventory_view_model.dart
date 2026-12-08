import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../services/inventory_database.dart';
import '../services/product_image_storage.dart';
import '../services/inventory_api_service.dart';
import '../services/notification_service.dart';

/// MVVM state: the UI reacts to SQLite cache changes and optional REST refreshes.
class InventoryViewModel extends ChangeNotifier {
  final InventoryDatabase _database;
  final ProductImageStorage _photos;
  final InventoryApiService _api;
  List<Product> products = [];
  bool isLoading = true;
  String? error;
  String? _token;

  InventoryViewModel({
    String ownerKey = 'anonymous',
    InventoryDatabase? database,
    ProductImageStorage? photos,
    InventoryApiService? api,
  }) : _database = database ?? InventoryDatabase(ownerKey: ownerKey),
       _photos = photos ?? ProductImageStorage(ownerKey: ownerKey),
       _api = api ?? InventoryApiService();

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
      if (_token != null && _token!.isNotEmpty) {
        await refreshFromApi(_token!, silent: true);
      }
      await _showInventoryAlert();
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
      // An empty server response is meaningful: it must clear a stale local
      // cache rather than leave deleted cloud products on screen.
      if (_api.hasRemoteBackend) {
        await _database.replaceAll(remote);
        products = await _database.all();
      }
    } catch (e) {
      if (!silent) error = 'Could not refresh inventory from API: $e';
    } finally {
      if (!silent) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> addProduct(Product draft) async {
    var saved = draft.copyWith(imagePath: await _photos.keep(draft.imagePath));
    try {
      if (_api.hasRemoteBackend) {
        final cloud = await _api.create(saved, token: _token ?? '');
        if (cloud.imagePath != saved.imagePath) {
          await _photos.removeIfManaged(saved.imagePath);
        }
        saved = cloud;
      }
      await _database.insert(saved);
    } catch (_) {
      if (saved.imagePath != draft.imagePath) {
        await _photos.removeIfManaged(saved.imagePath);
      }
      rethrow;
    }
    products = await _database.all();
    notifyListeners();
    await _showInventoryAlert();
  }

  Future<void> updateProduct(Product draft) async {
    if (draft.id == null) throw StateError('Missing product ID');
    final old = products.firstWhere((p) => p.id == draft.id);
    var saved = draft.copyWith(imagePath: await _photos.keep(draft.imagePath));
    try {
      if (_api.hasRemoteBackend) {
        final cloud = await _api.update(saved, token: _token ?? '');
        if (cloud.imagePath != saved.imagePath) {
          await _photos.removeIfManaged(saved.imagePath);
        }
        saved = cloud;
      }
      await _database.update(saved);
    } catch (_) {
      if (saved.imagePath != draft.imagePath) {
        await _photos.removeIfManaged(saved.imagePath);
      }
      rethrow;
    }
    if (old.imagePath != saved.imagePath) {
      await _photos.removeIfManaged(old.imagePath);
    }
    products = await _database.all();
    notifyListeners();
    await _showInventoryAlert();
  }

  Future<void> deleteProduct(Product product) async {
    if (product.id == null) return;
    if (_api.hasRemoteBackend) {
      await _api.delete(product.id!, token: _token ?? '');
    }
    await _database.delete(product.id!);
    await _photos.removeIfManaged(product.imagePath);
    products = await _database.all();
    notifyListeners();
    await _showInventoryAlert();
  }

  Future<void> _showInventoryAlert() async {
    // Inventory persistence must not fail merely because the operating system
    // declines a notification permission or the notification plug-in errors.
    try {
      await NotificationService.instance.showInventoryAlert(products);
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
