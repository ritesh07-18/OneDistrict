import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/services/fcm_service.dart';

const String _district = 'Balrampur';

class _Msg {
  final String title;
  final String body;
  final String? route;

  const _Msg(this.title, this.body, [this.route]);
}

class NotificationCopy {
  final String title;
  final String body;
  final String? route;

  const NotificationCopy(this.title, this.body, [this.route]);

  List<_Msg> expand(String name, {String? extra, int n = 0}) {
    String fill(String s) {
      if (name.isEmpty) {
        s = s
            .replaceAll('{name}, ', '')
            .replaceAll('{name}! ', '')
            .replaceAll('{name}', '');
      } else {
        s = s.replaceAll('{name}', name);
      }
      return s.replaceAll('{n}', '$n').replaceAll('{extra}', extra ?? '');
    }

    return [_Msg(fill(title), fill(body), route)];
  }
}

class _UserContext {
  int newListings = 0;
  int expiringListings = 0;
}

class AutoNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _channelDesc =
      'Personal reminders about your listings and local updates.';

  static const String _timeZone = 'Asia/Kolkata';

  static List<_Msg> _resolveAll(List<NotificationCopy> pool, String name,
          {String? extra, int n = 0}) =>
      [for (final c in pool) ...c.expand(name, extra: extra, n: n)];

  static const List<NotificationCopy> _expiringCopy = [
    NotificationCopy('{name}, aapki listing khatam hone wali hai',
        'Kuch hi din bache hain — Profile se ek tap mein renew kar lijiye.'),
    NotificationCopy('{name}, listing expire hone mein kuch din',
        '30 din ki listing khatam ho rahi hai. Time pe renew kiye toh aapka number customers ko dikhta rahega.'),
    NotificationCopy('{name}, aapki listing ka time khatam ho raha hai ☀️',
        'Abhi renew kar lijiye — nayi listing ko dobara approve hone mein waqt lagta hai.'),
  ];

  static const List<NotificationCopy> _newListingCopy = [
    NotificationCopy('{name}, 24 ghante mein {n} nayi listings',
        'Naye dukan, service aur property dekh lijiye — $_district ke andar ki hi hain.'),
    NotificationCopy('{name}, aaj {n} nayi listing live hui',
        'Sabse nayi cheezein dekhein — number pe seedha call kar sakte hain.'),
    NotificationCopy('{name}, district mein {n} naye options',
        'Property, vehicle ya service — jo chahiye woh yahin milega.'),
  ];

  static const List<NotificationCopy> _festivalCopy = [
    NotificationCopy('{name}, {extra}! 🎉',
        'Aaj ka din mazedaar hai — $_district ke local dukan aur services dekhiye.'),
    NotificationCopy('{name}, {extra} 🎊',
        'Tyohaar ka mazaa lijiye — $_district ke local options dekhiye.'),
  ];

  static const List<NotificationCopy> _morningCopy = [
    NotificationCopy('Subh good morning {name}! ☀️',
        'Aaj $_district mein kya naya aaya hai — ek nazar daal lijiye.'),
    NotificationCopy('Subh {name}, chai ke saath app kholiye ☕',
        'Naye dukan, property aur service — sab ek hi jagah.'),
    NotificationCopy('{name}, naye din mein kuch naya dhoondhiye ☀️',
        'Kal ke raat tak yahi listing aapke number pe dikhti rakhengi.'),
  ];

  static const List<List<NotificationCopy>> _afternoonPools = [
    [
      NotificationCopy('Namaste {name}! 🌞',
          'Dopahar ka mazaa lijiye — $_district mein kuch naya jaisa kuch hai.'),
      NotificationCopy('{name}, dopahar mein kuch dekhna hai?',
          'Property se lekar electrician tak — sab kuch yahin.'),
    ],
    [
      NotificationCopy('Namaste {name}, dopahar ka mazaa! 🌞',
          'Koi service ya dukan — sab kuch ek hi app mein.'),
      NotificationCopy('{name}, kuch naya dikh raha hai',
          'Aaj ke naye listings dekhein, choose karke turant call kar lijiye.'),
    ],
  ];

  static const List<NotificationCopy> _eveningCopy = [
    NotificationCopy('Shaam ho gayi {name}! 🌇',
        'Aaj ka kaam yahan se shuru — dukan, service, property, sab kuch.'),
    NotificationCopy('{name}, shaam ka plan ban gaya? 🌇',
        'Kal ke liye abhi dekh lijiye.'),
    NotificationCopy('{name}, aaj ka ek kaam kar lijiye ⚡',
        'Jis cheez ki zaroorat hai, usse aaj hi dekh lijiye.'),
  ];

  static const List<NotificationCopy> _nightCopy = [
    NotificationCopy('Raat ho gayi {name} 🌙',
        'Kal subah ki taiyari aaj raat hi kar lijiye.'),
    NotificationCopy('{name}, sone se pehle ek nazar 🌙',
        'Kal kya chahiye woh aaj decide kar lijiye.'),
    NotificationCopy('{name}, good night 🌙',
        'Kal subah ki taiyari aaj raat hi kar lijiye.'),
  ];

  static List<NotificationCopy> _poolForHour(int hour) {
    if (hour >= 5 && hour < 12) return _morningCopy;
    if (hour >= 12 && hour < 17) return _afternoonPools[hour % _afternoonPools.length];
    if (hour >= 17 && hour < 21) return _eveningCopy;
    return _nightCopy;
  }

  static Future<void> init() async {
    if (kIsWeb) return;
    if (_initialized) return;
    tz.initializeTimeZones();

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.defaultImportance,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}

    _initialized = true;
  }

  static Future<void> scheduleDaily() async {
    await init();
  }

  static Future<bool> showNow() async {
    await init();
    return true;
  }

  static Future<_UserContext> _loadContext(String userId) async {
    final ctx = _UserContext();
    final db = Supabase.instance.client;

    try {
      final data = await db
          .from('listings')
          .select('id')
          .eq('user_id', userId)
          .eq('status', 'approved')
          .gte('expires_at', DateTime.now().toUtc().toIso8601String())
          .lte('expires_at',
              DateTime.now().add(const Duration(days: 3)).toUtc().toIso8601String());
      ctx.expiringListings = (data as List).length;
    } catch (_) {}

    try {
      final data = await db
          .from('listings')
          .select('id')
          .eq('status', 'approved')
          .gte(
              'created_at',
              DateTime.now().subtract(const Duration(hours: 24)).toUtc().toIso8601String());
      ctx.newListings = (data as List).length;
    } catch (_) {}

    return ctx;
  }

  static void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      _openRoute(data['route']?.toString());
    } catch (e) {
      debugPrint('Auto notification payload decode failed: $e');
    }
  }

  static void _openRoute(String? route) {
    if (route == null || route.isEmpty) return;
  }
}
