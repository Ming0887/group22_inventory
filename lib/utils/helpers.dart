import 'package:flutter/material.dart';
import '../models/product.dart';
import 'app_colors.dart';

int daysUntilExpiry(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final expiry = DateTime(date.year, date.month, date.day);
  return expiry.difference(today).inDays;
}

String productStatus(Product product) {
  final days = daysUntilExpiry(product.expiryDate);
  if (days < 0) return 'Expired';
  if (days <= 7) return 'Expiring Soon';
  if (product.quantity <= product.minStock) return 'Low Stock';
  return 'In Stock';
}

Color statusColor(String status) {
  switch (status) {
    case 'Expired':
      return AppColors.red;
    case 'Expiring Soon':
      return AppColors.orange;
    case 'Low Stock':
      return AppColors.blue;
    default:
      return AppColors.primary;
  }
}

String formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
}

void showInfo(BuildContext context, String message) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
