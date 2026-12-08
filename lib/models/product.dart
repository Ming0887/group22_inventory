import '../utils/helpers.dart';

class Product {
  final int? id;
  final String name;
  final String category;
  final String sku;
  final int quantity;
  final int minStock;
  final DateTime expiryDate;
  final String imagePath;
  final String notes;

  const Product({
    this.id,
    required this.name,
    required this.category,
    this.sku = '',
    required this.quantity,
    required this.minStock,
    required this.expiryDate,
    this.imagePath = '',
    this.notes = '',
  });

  Product copyWith({
    int? id,
    String? name,
    String? category,
    String? sku,
    int? quantity,
    int? minStock,
    DateTime? expiryDate,
    String? imagePath,
    String? notes,
  }) => Product(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    sku: sku ?? this.sku,
    quantity: quantity ?? this.quantity,
    minStock: minStock ?? this.minStock,
    expiryDate: expiryDate ?? this.expiryDate,
    imagePath: imagePath ?? this.imagePath,
    notes: notes ?? this.notes,
  );

  String get status {
    final days = daysUntilExpiry(expiryDate);
    if (days < 0) return 'Expired';
    if (days <= 7) return 'Expiring Soon';
    if (quantity <= minStock) return 'Low Stock';
    return 'In Stock';
  }

  bool get hasRemoteImage =>
      imagePath.startsWith('https://') || imagePath.startsWith('http://');

  Map<String, Object?> toMap() => {
    'name': name,
    'category': category,
    'sku': sku,
    'quantity': quantity,
    'min_stock': minStock,
    'expiry_date': expiryDate.toIso8601String(),
    'image_path': imagePath,
    'notes': notes,
  };

  /// Wire representation for a conventional JSON inventory API.  SQLite uses
  /// snake_case column names, while the API deliberately receives field names
  /// that are independent of the device database implementation.
  Map<String, Object?> toApiMap() => {
    'name': name,
    'category': category,
    'sku': sku,
    'quantity': quantity,
    'minStock': minStock,
    'expiryDate': expiryDate.toIso8601String(),
    'imagePath': imagePath,
    'notes': notes,
  };

  factory Product.fromMap(Map<String, Object?> row) => Product(
    id: row['id'] as int,
    name: row['name'] as String,
    category: row['category'] as String,
    sku: row['sku'] as String? ?? '',
    quantity: row['quantity'] as int,
    minStock: row['min_stock'] as int,
    expiryDate: DateTime.parse(row['expiry_date'] as String),
    imagePath: row['image_path'] as String? ?? '',
    notes: row['notes'] as String? ?? '',
  );
}
