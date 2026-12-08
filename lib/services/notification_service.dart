import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/product.dart';

/// Asynchronous on-device alerts; no product information is sent to a server.
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    _ready = true;
  }

  Future<void> showInventoryAlert(List<Product> products) async {
    if (!_ready) return;
    final attention = products
        .where((item) => item.status != 'In Stock')
        .toList();
    if (attention.isEmpty) {
      // Do not leave an obsolete warning in the notification shade after the
      // user fixes the last attention item.
      await _plugin.cancel(1001);
      return;
    }
    final expired = attention.where((item) => item.status == 'Expired').length;
    final body = expired > 0
        ? '$expired expired and ${attention.length - expired} other item(s) need attention.'
        : '${attention.length} item(s) need attention: low stock or expiring soon.';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'inventory_alerts',
        'Inventory alerts',
        channelDescription: 'Expiry and low-stock notifications',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(1001, 'SmartStock inventory alert', body, details);
  }
}
