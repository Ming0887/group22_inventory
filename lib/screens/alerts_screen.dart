import 'package:flutter/material.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';
import '../widgets/design_widgets.dart';

class AlertsScreen extends StatelessWidget {
  final List<Product> products;
  const AlertsScreen({super.key, required this.products});
  @override
  Widget build(BuildContext context) {
    final expired = products.where((p) => p.status == 'Expired').toList();
    final soon = products.where((p) => p.status == 'Expiring Soon').toList();
    final low = products
        .where(
          (p) =>
              p.quantity <= p.minStock &&
              p.status != 'Expired' &&
              p.status != 'Expiring Soon',
        )
        .toList();
    final count = expired.length + soon.length + low.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        const PageIntro(
          eyebrow: 'STAY ONE STEP AHEAD',
          title: 'Smart alerts',
          subtitle: 'Your action list for a healthier inventory.',
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.deep,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Row(
            children: [
              Container(
                height: 62,
                width: 62,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: Color(0xFFB1EBC8),
                  size: 29,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count attention items',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Review these items to reduce waste.',
                      style: TextStyle(color: Color(0xFFC6DDCD), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),
        if (count == 0)
          const Panel(
            child: Column(
              children: [
                ToneIcon(
                  icon: Icons.verified_rounded,
                  color: AppColors.primary,
                  size: 70,
                ),
                SizedBox(height: 12),
                Text(
                  'All caught up!',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19),
                ),
                SizedBox(height: 6),
                Text(
                  'No action needed right now.',
                  style: TextStyle(color: AppColors.grey),
                ),
              ],
            ),
          ),
        if (expired.isNotEmpty) ...[
          _GroupTitle('Expired products', expired.length, AppColors.red),
          const SizedBox(height: 12),
          ...expired.map(
            (p) => _AlertTile(
              product: p,
              description: 'Expired ${-daysUntilExpiry(p.expiryDate)} days ago',
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (soon.isNotEmpty) ...[
          _GroupTitle('Expiring soon', soon.length, AppColors.orange),
          const SizedBox(height: 12),
          ...soon.map(
            (p) => _AlertTile(
              product: p,
              description: '${daysUntilExpiry(p.expiryDate)} days remaining',
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (low.isNotEmpty) ...[
          _GroupTitle('Low stock', low.length, AppColors.blue),
          const SizedBox(height: 12),
          ...low.map(
            (p) => _AlertTile(
              product: p,
              description: '${p.quantity} units left • min. ${p.minStock}',
            ),
          ),
        ],
      ],
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  const _GroupTitle(this.title, this.count, this.color);
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        height: 8,
        width: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      Text(
        '$count items',
        style: const TextStyle(color: AppColors.grey, fontSize: 11),
      ),
    ],
  );
}

class _AlertTile extends StatelessWidget {
  final Product product;
  final String description;
  const _AlertTile({required this.product, required this.description});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Panel(
      child: Row(
        children: [
          ToneIcon(
            icon: categoryIcon(product.category),
            color: categoryColor(product.category),
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: const TextStyle(color: AppColors.grey, fontSize: 11),
                ),
                const SizedBox(height: 7),
                StatusPill(product.status),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
