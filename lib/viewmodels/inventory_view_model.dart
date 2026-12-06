import 'package:flutter/foundation.dart';
import '../models/product.dart';
import '../services/inventory_database.dart';
import '../services/product_image_storage.dart';

/// ViewModel: dashboard and inventory react to notifyListeners().
/// Data comes from SQLite, not from an API (backend integration is future work).
class InventoryViewModel extends ChangeNotifier {
  final InventoryDatabase _database = InventoryDatabase();
  final ProductImageStorage _photos = ProductImageStorage();
  List<Product> products = [];
  bool isLoading = true;
  String? error;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      products = await _database.all();
    } catch (e) {
      error = 'Unable to open offline inventory: $e';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addProduct(Product draft) async {
    final saved = draft.copyWith(imagePath: await _photos.keep(draft.imagePath));
    try {
      await _database.insert(saved);
    } catch (_) {
      if (saved.imagePath != draft.imagePath) await _photos.removeIfManaged(saved.imagePath);
      rethrow;
    }
    products = await _database.all();
    notifyListeners();
  }

  Future<void> updateProduct(Product draft) async {
    if (draft.id == null) throw StateError('Missing product ID');
    final old = products.firstWhere((p) => p.id == draft.id);
    final saved = draft.copyWith(imagePath: await _photos.keep(draft.imagePath));
    try {
      await _database.update(saved);
    } catch (_) {
      if (saved.imagePath != draft.imagePath) await _photos.removeIfManaged(saved.imagePath);
      rethrow;
    }
    if (old.imagePath != saved.imagePath) await _photos.removeIfManaged(old.imagePath);
    products = await _database.all();
    notifyListeners();
  }

  Future<void> deleteProduct(Product product) async {
    if (product.id == null) return;
    await _database.delete(product.id!);
    await _photos.removeIfManaged(product.imagePath);
    products = await _database.all();
    notifyListeners();
  }

  int get expiringCount => products.where((p) => p.status == 'Expiring Soon').length;
  int get expiredCount => products.where((p) => p.status == 'Expired').length;
  int get lowStockCount => products.where((p) => p.quantity <= p.minStock).length;

  @override
  void dispose() {
    // close() completes asynchronously and is harmless during widget teardown.
    _database.close();
    super.dispose();
  }
}
