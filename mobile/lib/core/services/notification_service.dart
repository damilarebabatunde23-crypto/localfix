import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// WhatsApp-style Android System Tray Notification Service.
/// Delivers high-priority heads-up notifications with sound & vibration
/// when new messages, missed/incoming calls, bookings, or live gifts arrive.
class LocalNotificationService {
  static final LocalNotificationService _instance = LocalNotificationService._internal();
  factory LocalNotificationService() => _instance;
  LocalNotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  int _nextId = 100;

  Future<void> init() async {
    if (_initialized) return;
    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(initSettings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();

      const channel = AndroidNotificationChannel(
        'localfix_alerts',
        'LocalFix Messages, Calls & Alerts',
        description: 'High-priority notifications for LocalFix chats, missed calls, bookings, and live gifts.',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );
      await androidImpl?.createNotificationChannel(channel);
      _initialized = true;
    } catch (_) {
      // Safe fallback in headless test environments
    }
  }

  Future<void> show({
    required String title,
    required String body,
  }) async {
    if (!_initialized) await init();
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'localfix_alerts',
          'LocalFix Messages, Calls & Alerts',
          channelDescription: 'High-priority notifications for LocalFix chats, calls, bookings, and live gifts.',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          ticker: 'LocalFix',
        ),
      );
      await _plugin.show(_nextId++, title, body, details);
    } catch (_) {}
  }
}
