import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class FCMService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static GlobalKey<NavigatorState>? navigatorKey;
  static String? _lastToken;

  static Future<void> initialize() async {
    if (kIsWeb) return;

    try {
      await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      const AndroidInitializationSettings initializationSettingsAndroid =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const InitializationSettings initializationSettings =
          InitializationSettings(android: initializationSettingsAndroid);

      await _localNotificationsPlugin.initialize(
        settings: initializationSettings,
      );

      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'high_importance_channel',
        'High Importance Notifications',
        description: 'This channel is used for important notifications.',
        importance: Importance.max,
      );

      final androidPlugin = _localNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(channel);
      }

      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      FirebaseMessaging.onMessage.listen((message) {
        _showHoverToast(message);
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _openFromData(message.data);
      });

      String? token = await _firebaseMessaging.getToken();
      if (token != null) {
        _lastToken = token;
        await storeToken(token);
      }
      _firebaseMessaging.onTokenRefresh.listen((newToken) {
        _lastToken = newToken;
        storeToken(newToken);
      });

      Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        if (data.session != null && data.session?.user != null && _lastToken != null) {
          storeToken(_lastToken!);
        }
      });
    } catch (e) {
      debugPrint('FCM init error: $e');
    }
  }

  static Future<void> storeToken(String token) async {
    if (kIsWeb) return;
    _lastToken = token;
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null) return;
      await Supabase.instance.client.from('device_tokens').upsert({
        'user_id': user.id,
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : defaultTargetPlatform == TargetPlatform.android
                ? 'android'
                : 'other',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'token');
    } catch (e) {
      debugPrint('Failed to store FCM token: $e');
    }
  }

  static void _showHoverToast(RemoteMessage message) {
    final data = message.data;
    final context = navigatorKey?.currentContext;
    final overlay = navigatorKey?.currentState?.overlay;
    if (context == null || overlay == null) return;

    final title =
        message.notification?.title ?? data['title']?.toString() ?? 'Notification';
    final body = message.notification?.body ?? data['body']?.toString() ?? '';
    HoverToast.show(
      context,
      overlay: overlay,
      title: title,
      body: body.isEmpty ? null : body,
      icon: Icons.notifications_active_outlined,
      duration: const Duration(seconds: 8),
      onTap: () => _openFromData(data),
    );
  }

  static void _openFromData(Map<String, dynamic> data) {
    final listingId = int.tryParse(data['listing_id']?.toString() ?? '');
    if (listingId != null && listingId > 0) {
      _openListingById(listingId);
    }
  }

  static Future<void> _openListingById(int listingId) async {
    final nav = navigatorKey?.currentState;
    if (nav == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('listings')
          .select()
          .eq('id', listingId)
          .limit(1);
      if (rows.isEmpty) return;
      nav.push(
        MaterialPageRoute(
          builder: (_) => ListingDetailsScreen(
            listing: Map<String, dynamic>.from(rows.first),
          ),
        ),
      );
    } catch (e) {
      debugPrint('OPEN LISTING FROM FCM ERROR: $e');
    }
  }
}
