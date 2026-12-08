import 'package:flutter/material.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';
import '../widgets/design_widgets.dart';

class DashboardScreen extends StatelessWidget {
  final List<Product> products;
  final VoidCallback? onInventory;
  final VoidCallback? onAlerts;
  final VoidCallback? onNearby;
  const DashboardScreen({
    super.key,
    required this.products,
    this.onInventory,
    this.onAlerts,
    this.onNearby,
  });

  @override
  Widget build(BuildContext context) {
    final expiring = products.where((p) {
      final d = daysUntilExpiry(p.expiryDate);
      return d >= 0 && d <= 7;
    }).length;
    final expired = products
        .where((p) => daysUntilExpiry(p.expiryDate) < 0)
        .length;
    final low = products.where((p) => p.quantity <= p.minStock).length;
    final healthy = products.where((p) => p.status == 'In Stock').length;
    final percent = products.isEmpty
        ? 100
        : (healthy * 100 / products.length).round();
    final priorities = products
        .where((p) => p.status != 'In Stock')
        .take(3)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Eyebrow('YOUR STORE AT A GLANCE'),
                  SizedBox(height: 6),
                  Text(
                    'Overview',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.4,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    'A clearer picture of your inventory.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: AppColors.primary,
                size: 24,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          height: 190,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF103D2E), Color(0xFF237D59)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(27),
            boxShadow: [
              BoxShadow(
                color: AppColors.deep.withOpacity(.14),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned.fill(child: DecorativeCircles()),
              Padding(
                padding: const EdgeInsets.all(23),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Eyebrow(
                            'INVENTORY HEALTH',
                            color: Color(0xFFBBE6D0),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '$percent%',
                            style: const TextStyle(
                              fontSize: 47,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -2,
                            ),
                          ),
                          const Text(
                            'of products are in good shape',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFFE0F3E8),
                            ),
                          ),
                          const Spacer(),
                          InkWell(
                            onTap: onInventory,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Explore inventory',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      height: 104,
                      width: 104,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            height: 104,
                            width: 104,
                            child: CircularProgressIndicator(
                              value: percent / 100,
                              strokeWidth: 10,
                              strokeCap: StrokeCap.round,
                              color: const Color(0xFFAAE9C4),
                              backgroundColor: Colors.white.withOpacity(.2),
                            ),
                          ),
                          const Icon(
                            Icons.eco_rounded,
                            size: 35,
                            color: Color(0xFFB9EDCE),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        InkWell(
          onTap: onNearby,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const ToneIcon(
                  icon: Icons.map_rounded,
                  color: AppColors.primary,
                  size: 50,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Find nearby restock stores',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.ink,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Use GPS to explore locations on a real map',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'Quick statistics'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MiniMetric(
                label: 'Total products',
                value: '${products.length}',
                icon: Icons.inventory_2_rounded,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MiniMetric(
                label: 'Expiring soon',
                value: '$expiring',
                icon: Icons.hourglass_bottom_rounded,
                color: AppColors.orange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MiniMetric(
                label: 'Expired items',
                value: '$expired',
                icon: Icons.event_busy_rounded,
                color: AppColors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MiniMetric(
                label: 'Low stock',
                value: '$low',
                icon: Icons.trending_down_rounded,
                color: AppColors.blue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        SectionHeading(
          title: 'Needs your attention',
          detail: 'View alerts  →',
          onTap: onAlerts,
        ),
        const SizedBox(height: 12),
        if (priorities.isEmpty)
          const Panel(
            child: Row(
              children: [
                ToneIcon(
                  icon: Icons.check_circle_rounded,
                  color: AppColors.primary,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Everything looks good! No urgent products.'),
                ),
              ],
            ),
          ),
        ...priorities.map((p) => ProductTile(product: p, onTap: onAlerts)),
        const SizedBox(height: 22),
        SectionHeading(
          title: 'Your products',
          detail: 'See all  →',
          onTap: onInventory,
        ),
        const SizedBox(height: 12),
        ...products
            .where((p) => p.status == 'In Stock')
            .take(2)
            .map((p) => ProductTile(product: p, onTap: onInventory)),
      ],
    );
  }
}
