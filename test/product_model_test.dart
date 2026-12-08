import 'package:flutter_test/flutter_test.dart';
import 'package:smartstock/models/product.dart';

void main() {
  test('product map round trip preserves image path and SKU', () {
    final p = Product(
      id: 7,
      name: 'Fresh milk',
      category: 'Dairy',
      sku: 'FD-123',
      quantity: 5,
      minStock: 10,
      expiryDate: DateTime(2030, 2, 1),
      imagePath: '/mock/image.jpg',
      notes: 'Shelf B',
    );
    final row = <String, Object?>{'id': 7, ...p.toMap()};
    final recreated = Product.fromMap(row);
    expect(recreated.imagePath, '/mock/image.jpg');
    expect(recreated.sku, 'FD-123');
    expect(recreated.quantity, 5);
    expect(recreated.notes, 'Shelf B');
    expect(recreated.expiryDate, DateTime(2030, 2, 1));
  });
}
