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

  static Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    _initialized = true;
  }

  static Future<void> scheduleDaily() async {
    await init();

    await _plugin.cancelAll();

    final now = tz.TZDateTime.now(tz.local);
    final random = Random();

    final hours = [8, 10, 12, 14, 16, 18, 20, 22];

    for (int i = 0; i < hours.length; i++) {
      final msg = _messages[random.nextInt(_messages.length)];
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hours[i]);

      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }

      final offset = Duration(minutes: random.nextInt(30));
      scheduled = scheduled.add(offset);

      final id = hours[i] * 100 + now.day;

      try {
        await _plugin.zonedSchedule(
          id: id,
          title: msg['title']!,
          body: msg['body']!,
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel',
              'High Importance Notifications',
              channelDescription: 'This channel is used for important notifications.',
              importance: Importance.max,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        debugPrint('Failed to schedule notification $id: $e');
      }
    }

    debugPrint('Scheduled ${hours.length} daily notifications');
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}
