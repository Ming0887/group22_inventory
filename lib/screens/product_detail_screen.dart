import 'dart:io';
import 'package:flutter/material.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';
import '../widgets/design_widgets.dart';

class ProductDetailScreen extends StatelessWidget {
  final Product product;
  final VoidCallback onEdit;
  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Product details')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            height: 215,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(23),
            ),
            child: product.imagePath.isEmpty
                ? Center(
                    child: ToneIcon(
                      icon: categoryIcon(product.category),
                      color: categoryColor(product.category),
                      size: 105,
                    ),
                  )
                : product.hasRemoteImage
                ? Image.network(
                    product.imagePath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => Center(
                      child: ToneIcon(
                        icon: categoryIcon(product.category),
                        color: categoryColor(product.category),
                        size: 105,
                      ),
                    ),
                  )
                : Image.file(
                    File(product.imagePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => Center(
                      child: ToneIcon(
                        icon: categoryIcon(product.category),
                        color: categoryColor(product.category),
                        size: 105,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 22),
          Text(
            product.name,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 25),
          ),
          const SizedBox(height: 10),
          StatusPill(product.status),
          const SizedBox(height: 24),
          Panel(
            child: Column(
              children: [
                _DetailsRow(
                  Icons.category_rounded,
                  'Category',
                  product.category,
                ),
                const Divider(height: 22),
                _DetailsRow(
                  Icons.qr_code_rounded,
                  'SKU',
                  product.sku.isEmpty ? 'Not provided' : product.sku,
                ),
                const Divider(height: 22),
                _DetailsRow(
                  Icons.inventory_2_rounded,
                  'Quantity',
                  '${product.quantity} units',
                ),
                const Divider(height: 22),
                _DetailsRow(
                  Icons.trending_down_rounded,
                  'Minimum stock',
                  '${product.minStock} units',
                ),
                const Divider(height: 22),
                _DetailsRow(
                  Icons.event_rounded,
                  'Expiry date',
                  formatDate(product.expiryDate),
                ),
                const Divider(height: 22),
                _DetailsRow(
                  Icons.timer_outlined,
                  'Days to expiry',
                  '${daysUntilExpiry(product.expiryDate)} days',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (product.notes.trim().isNotEmpty) ...[
            const SectionHeading(title: 'Product notes'),
            const SizedBox(height: 10),
            Panel(
              child: Text(product.notes, style: const TextStyle(height: 1.5)),
            ),
            const SizedBox(height: 20),
          ],
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Edit this product'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DetailsRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailsRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.primary, size: 19),
      const SizedBox(width: 11),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(color: AppColors.grey, fontSize: 12),
        ),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
        ),
      ),
    ],
  );
}
