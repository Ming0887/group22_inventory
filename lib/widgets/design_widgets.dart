import 'dart:io';
import 'package:flutter/material.dart';
import '../models/product.dart';
import '../utils/app_colors.dart';
import '../utils/helpers.dart';

class Eyebrow extends StatelessWidget {
  final String text;
  final Color? color;
  const Eyebrow(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: 2.0,
      color: color ?? Theme.of(context).colorScheme.primary,
    ),
  );
}

class PageIntro extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  const PageIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Eyebrow(eyebrow),
      const SizedBox(height: 8),
      Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 30,
          fontWeight: FontWeight.w900,
          letterSpacing: -1.2,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        subtitle,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
          height: 1.4,
        ),
      ),
    ],
  );
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  const SectionHeading({
    super.key,
    required this.title,
    this.detail,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ),
      if (detail != null)
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
            child: Text(
              detail!,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
    ],
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white10
            : const Color(0xFFEAF0EB),
      ),
    ),
    child: child,
  );
}

class ToneIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const ToneIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 46,
  });
  @override
  Widget build(BuildContext context) => Container(
    height: size,
    width: size,
    decoration: BoxDecoration(
      color: color.withOpacity(.12),
      borderRadius: BorderRadius.circular(size * .30),
    ),
    child: Icon(icon, color: color, size: size * .48),
  );
}

IconData categoryIcon(String name) {
  switch (name) {
    case 'Food':
      return Icons.bakery_dining_rounded;
    case 'Dairy':
      return Icons.icecream_rounded;
    case 'Drinks':
      return Icons.local_drink_rounded;
    default:
      return Icons.shopping_basket_rounded;
  }
}

Color categoryColor(String name) {
  switch (name) {
    case 'Food':
      return const Color(0xFFE5A15E);
    case 'Dairy':
      return const Color(0xFF6397B9);
    case 'Drinks':
      return const Color(0xFF6D9DB2);
    default:
      return const Color(0xFF9A81BA);
  }
}

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 6,
            width: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            status,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  const ProductTile({
    super.key,
    required this.product,
    this.onTap,
    this.onEdit,
    this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    final tone = categoryColor(product.category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Row(
            children: [
              Container(
                height: 55,
                width: 55,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: tone.withOpacity(.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: product.imagePath.isEmpty
                    ? Icon(
                        categoryIcon(product.category),
                        color: tone,
                        size: 27,
                      )
                    : product.hasRemoteImage
                    ? Image.network(
                        product.imagePath,
                        fit: BoxFit.cover,
                        errorBuilder: (_, error, stack) => Icon(
                          categoryIcon(product.category),
                          color: tone,
                          size: 27,
                        ),
                      )
                    : Image.file(
                        File(product.imagePath),
                        fit: BoxFit.cover,
                        errorBuilder: (_, error, stack) => Icon(
                          categoryIcon(product.category),
                          color: tone,
                          size: 27,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${product.category}  •  ${product.quantity} units',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StatusPill(product.status),
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.grey,
                    size: 20,
                  ),
                  onSelected: (action) {
                    if (action == 'edit') onEdit?.call();
                    if (action == 'delete') onDelete?.call();
                  },
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit product'),
                      ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete product'),
                      ),
                  ],
                )
              else
                const Icon(Icons.chevron_right_rounded, color: AppColors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const MiniMetric({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ToneIcon(icon: icon, color: color, size: 38),
            Icon(
              Icons.north_east_rounded,
              size: 15,
              color: color.withOpacity(.6),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 28,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class DecorativeCircles extends StatelessWidget {
  const DecorativeCircles({super.key});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      children: [
        Positioned(
          right: -60,
          top: -80,
          child: Container(
            height: 230,
            width: 230,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(.10),
                width: 34,
              ),
            ),
          ),
        ),
        Positioned(
          right: 32,
          bottom: -68,
          child: Container(
            height: 130,
            width: 130,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(.08),
                width: 23,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
