import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/product.dart';

/// Asynchronous on-device alerts; no product information is sent to a server.
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  /// The old code used a fixed 1001 for both the summary and (eventually) the
  /// per-product reminders, so one alert silently replaced another. Per-product
  /// reminders now get their own id and the summary keeps a reserved one.
  static const int _summaryNotificationId = 0;
  static const String _channelId = 'inventory_alerts';
  static const String _channelName = 'Inventory alerts';
  static const String _channelDescription =
      'Expiry and low-stock notifications';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _timeZonesReady = false;

  /// Injected by the shell (e.g. to open the Alerts page for a product). The
  /// service itself never imports a router, so it stays testable.
  void Function(String? payload)? onNotificationTap;

  Future<void> initialize() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    _ready = true;
    await _reportLaunchNotification();
  }

  /// Taps received while the app runs.
  void _handleNotificationResponse(NotificationResponse response) {
    debugPrint('SmartStock: notification tapped (${response.payload}).');
    onNotificationTap?.call(response.payload);
  }

  /// A tap that cold-started the app is delivered here instead of through the
  /// callback above, so the payload would otherwise be lost.
  Future<void> _reportLaunchNotification() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp != true) return;
      _handleNotificationResponse(
        NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: details?.notificationResponse?.payload,
        ),
      );
    } catch (e) {
      debugPrint('SmartStock: launch notification unavailable ($e).');
    }
  }

  Future<void> _ensureTimeZones() async {
    if (_timeZonesReady) return;
    tz_data.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (e) {
      // Keep the default location rather than dropping every reminder.
      debugPrint('SmartStock: falling back to default time zone ($e).');
    }
    _timeZonesReady = true;
  }

  /// Immediate summary of everything that currently needs attention. Reuses one
  /// reserved id so the shade never accumulates duplicate summaries.
  Future<void> showInventoryAlert(List<Product> products) async {
    if (!_ready) return;
    final attention = products
        .where((item) => item.status != 'In Stock')
        .toList();
    if (attention.isEmpty) {
      // Do not leave an obsolete warning in the notification shade after the
      // user fixes the last attention item.
      await _plugin.cancel(_summaryNotificationId);
      return;
    }
    final expired = attention.where((item) => item.status == 'Expired').length;
    final body = expired > 0
        ? '$expired expired and ${attention.length - expired} other item(s) need attention.'
        : '${attention.length} item(s) need attention: low stock or expiring soon.';
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _plugin.show(
      _summaryNotificationId,
      'SmartStock inventory alert',
      body,
      details,
    );
  }

  /// Schedules one reminder per expiring/expired product. Unlike
  /// [showInventoryAlert] this fires later, even if the app is closed, so it is
  /// the only reminder path that survives the user not opening SmartStock.
  Future<void> scheduleExpiryAlerts(List<Product> products) async {
    if (!_ready) return;
    final targets = products
        .where(
          (item) =>
              item.id != null &&
              (item.status == 'Expiring Soon' || item.status == 'Expired'),
        )
        .toList();
    if (targets.isEmpty) return;
    await _ensureTimeZones();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final now = tz.TZDateTime.now(tz.local);
    for (final product in targets) {
      final scheduled = _reminderTime(product, now);
      final expired = product.status == 'Expired';
      final title = expired
          ? 'Expired: ${product.name}'
          : 'Expiring soon: ${product.name}';
      final body =
          '${product.quantity} in stock (min ${product.minStock}) - '
          'expires ${_shortDate(product.expiryDate)}';
      try {
        await _plugin.zonedSchedule(
          // Unique per product; masked to the positive 31-bit range Android
          // requires for notification ids.
          product.id!.hashCode & 0x7fffffff,
          title,
          body,
          scheduled,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'product:${product.id}',
        );
      } catch (e) {
        // One unschedulable product must not stop the remaining reminders.
        debugPrint('SmartStock: could not schedule alert for ${product.name} ($e).');
      }
    }
  }

  tz.TZDateTime _reminderTime(Product product, tz.TZDateTime now) {
    final expiry = product.expiryDate;
    final morning = tz.TZDateTime(
      tz.local,
      expiry.year,
      expiry.month,
      expiry.day,
      9,
    );
    // Reminders for already-late products cannot be scheduled in the past, so
    // send them shortly after the next sync instead.
    if (!morning.isAfter(now)) {
      return now.add(const Duration(minutes: 1));
    }
    return morning;
  }

  String _shortDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
