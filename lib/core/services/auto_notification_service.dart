import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter/foundation.dart';

class AutoNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const List<Map<String, String>> _messages = [
    {'title': 'New listings today!', 'body': 'Check out the latest services and businesses added to OneDistrict.'},
    {'title': 'Explore nearby services', 'body': 'Find plumbers, electricians, caterers and more in your area.'},
    {'title': 'Looking for something?', 'body': 'Search properties, vehicles, and businesses on OneDistrict.'},
    {'title': 'New deals available', 'body': 'Discover featured listings with special offers near you.'},
    {'title': 'Don\'t miss out!', 'body': 'Browse today\'s top-rated businesses and services.'},
    {'title': 'Student Zone coming soon', 'body': 'Exciting resources and opportunities for students are on the way!'},
    {'title': 'List your business', 'body': 'Join OneDistrict and reach thousands of local customers.'},
    {'title': 'Fresh listings every day', 'body': 'New properties, vehicles and services are added daily. Check them out!'},
    {'title': 'Need a service?', 'body': 'From caterers to carpenters — find trusted professionals in your city.'},
    {'title': 'Your city, your listings', 'body': 'OneDistrict brings all local services and businesses to your fingertips.'},
  ];

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _channelDesc = 'This channel is used for important notifications.';

  /// Initializes the local-notifications plugin, creates the required channel,
  /// and requests the permissions that make scheduled notifications actually
  /// show on Android 13+ and Android 12+ (exact alarms).
  static Future<void> init() async {
    if (kIsWeb) return;
    if (_initialized) return;
    tz.initializeTimeZones();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings: settings);

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.max,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Android 13+: without this the OS silently drops every notification.
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('requestNotificationsPermission failed: $e');
    }

    // Android 12+: lets us use exact alarms so notifications fire on time.
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('requestExactAlarmsPermission failed: $e');
    }

    _initialized = true;
  }

  static Future<bool> _canScheduleExact() async {
    try {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      return await impl?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Schedules recurring notifications every ~3 hours (07:00–22:00) for the
  /// next [dayCount] days, so users keep receiving them even if they do not
  /// reopen the app every day. Also fired at every app start to refresh the
  /// window after the previous notifications have run out.
  static Future<void> scheduleDaily({int dayCount = 4}) async {
    if (kIsWeb) return;
    await init();

    await _plugin.cancelAll();

    final now = tz.TZDateTime.now(tz.local);
    final random = Random();
    final useExact = await _canScheduleExact();
    var nextId = 10000;
    int scheduledCount = 0;

    for (int d = 0; d < dayCount; d++) {
      for (int hour = 7; hour <= 22; hour += 3) {
        var scheduled =
            tz.TZDateTime(tz.local, now.year, now.month, now.day + d, hour);

        if (d == 0 && !scheduled.isAfter(now)) continue;

        scheduled = scheduled.add(Duration(minutes: random.nextInt(30)));
        final msg = _messages[random.nextInt(_messages.length)];
        final id = nextId++;

        try {
          await _plugin.zonedSchedule(
            id: id,
            title: msg['title']!,
            body: msg['body']!,
            scheduledDate: scheduled,
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                _channelId,
                _channelName,
                channelDescription: _channelDesc,
                importance: Importance.max,
                priority: Priority.high,
              ),
            ),
            androidScheduleMode: useExact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
          );
          scheduledCount++;
        } catch (e) {
          debugPrint('Failed to schedule notification $id: $e');
        }
      }
    }

    debugPrint(
        'Scheduled $scheduledCount notifications every ~3 hours for next $dayCount days');
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}