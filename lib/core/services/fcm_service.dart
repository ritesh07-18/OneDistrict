import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/services/notification_dedupe.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/features/listings/screens/listing_details_screen.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (kDebugMode) {
    print("Handling a background message: ${message.messageId}");
  }
}

class FCMService {
  static final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// App-wide navigator key, assigned from main() so notification taps
  /// can open screens (e.g. a newly added listing) from anywhere.
  static GlobalKey<NavigatorState>? navigatorKey;

  /// The last known FCM token. Kept in memory so we can save it to Supabase
  /// as soon as the user signs in (the token is fetched at app start, possibly
  /// before the user is logged in).
  static String? _lastToken;

  static Future<void> initialize() async {
    // Firebase push + local notifications require a web Firebase config and a
    // service worker; skip entirely on the web build.
    if (kIsWeb) return;

    // 1. Request Permissions (especially for iOS and Android 13+)
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (kDebugMode) {
      print('User granted permission: ${settings.authorizationStatus}');
    }

    // 2. Initialize Local Notifications for Foreground Handling
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await _localNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Handle notification click when app is in foreground/background
        if (kDebugMode) {
          print("Notification clicked: ${response.payload}");
        }
        _openFromPayload(response.payload);
      },
    );

    // 3. Create Android Notification Channel (High Importance)
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'high_importance_channel', // id
      'High Importance Notifications', // title
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // 4. Set up Background Handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 5. Handle Foreground Messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (kDebugMode) {
        print('Got a message whilst in the foreground!');
        print('Message data: ${message.data}');
      }

      // Store / grocery pushes hover over whatever screen is open instead of
      // dropping into the system tray. Partner pushes are skipped (they belong
      // to the delivery-partner app — both apps share one auth user pool).
      if (_isStoreOrGroceryMessage(message)) {
        _showHoverToast(message);
        return;
      }

      if (message.notification != null) {
        if (kDebugMode) {
          print('Message also contained a notification: ${message.notification}');
        }
        _showLocalNotification(message, channel);
      }
    });

    // 6. Handle Background/Terminated Click
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      if (kDebugMode) {
        print('A new onMessageOpenedApp event was published!');
      }
      _openFromData(message.data);
    });

    // 6b. Handle tap on a locally-shown (foreground) notification.
    _localNotificationsPlugin.getNotificationAppLaunchDetails().then((details) {
      if (details?.didNotificationLaunchApp ?? false) {
        _openFromPayload(details?.notificationResponse?.payload);
      }
    });

    // 7. Get the token and save it to Supabase so the backend can target
    // this device. Keep it fresh if Firebase issues a new token.
    String? token = await _firebaseMessaging.getToken();
    if (token != null) {
      _lastToken = token;
      await storeToken(token);
    }
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      _lastToken = newToken;
      storeToken(newToken);
    });

    // The token is fetched at app start, which may be before the user signs
    // in. Persist the last known token as soon as an auth session appears.
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.session != null && data.session?.user != null && _lastToken != null) {
        storeToken(_lastToken!);
      }
    });
  }

  /// Persists this device's FCM token to the `device_tokens` table (one row
  /// per token, keyed to the logged-in user). Logged-out users are skipped.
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

  static void _showLocalNotification(
      RemoteMessage message, AndroidNotificationChannel channel) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null && !kIsWeb) {
      _localNotificationsPlugin.show(
        id: notification.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            icon: android.smallIcon,
          ),
        ),
        payload: message.data.toString(),
      );
    }
  }

  /// True for the store / grocery order pushes that must appear as a hover
  /// toast. Partner-directed pushes are deliberately excluded — they belong to
  /// the delivery-partner app.
  static bool _isStoreOrGroceryMessage(RemoteMessage message) {
    final data = message.data;
    if (data['recipient_role']?.toString() == 'partner') return false;
    final orderId = int.tryParse(data['order_id']?.toString() ?? '');
    if (orderId == null || orderId <= 0) return false;
    final type = (data['type'] ?? data['notification_type'] ?? '')
        .toString()
        .toUpperCase();
    return type.startsWith('ORDER_') ||
        type.startsWith('DELIVERY_') ||
        type.startsWith('GROCERY_') ||
        type.startsWith('STORE_');
  }

  /// Renders a store / grocery push as a hover toast floating above the
  /// current screen. Realtime already toasted the same event when the socket
  /// was connected, so de-duplicate against it and stay quiet when it did.
  static void _showHoverToast(RemoteMessage message) {
    final data = message.data;
    final orderId = int.tryParse(data['order_id']?.toString() ?? '');
    // Canonical token so the push collapses with the Realtime toast of the
    // same milestone (the two name it differently: ORDER_PACKED vs PACKED).
    final key = NotificationDedupe.forOrderEvent(
      orderId,
      data['type'] ?? data['notification_type'],
    );
    if (key != null && NotificationDedupe.hit(key)) return;

    final context = navigatorKey?.currentContext;
    final overlay = navigatorKey?.currentState?.overlay;
    if (context == null || overlay == null) return;

    final title =
        message.notification?.title ?? data['title']?.toString() ?? 'Order update';
    final body = message.notification?.body ?? data['body']?.toString() ?? '';
    HoverToast.show(
      context,
      overlay: overlay,
      title: title,
      body: body.isEmpty ? null : body,
      icon: Icons.shopping_bag_outlined,
      duration: const Duration(seconds: 8),
      onTap: () => _openFromData(data),
    );
  }

  /// FCM push data map — can carry a listing_id (open listing) or an
  /// order_id (open grocery order tracking).
  static void _openFromData(Map<String, dynamic> data) {
    final listingId = int.tryParse(data['listing_id']?.toString() ?? '');
    if (listingId != null && listingId > 0) {
      _openListingById(listingId);
      return;
    }
    final orderId = int.tryParse(data['order_id']?.toString() ?? '');
    if (orderId != null && orderId > 0) _openOrderById(orderId);
  }

  /// Local-notification payload is the data map formatted as a Dart string
  /// (e.g. "{listing_id: 5}" or "{order_id: 12}") — pull the id out of it.
  static void _openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final listingMatch = RegExp(r'listing_id[:,]?\s*(\d+)').firstMatch(payload);
    if (listingMatch != null) {
      _openListingById(int.parse(listingMatch.group(1)!));
      return;
    }
    final orderMatch = RegExp(r'order_id[:,]?\s*(\d+)').firstMatch(payload);
    if (orderMatch != null) {
      _openOrderById(int.parse(orderMatch.group(1)!));
      return;
    }
  }

  /// Opens the grocery order tracker — works for both the customer who placed
  /// the order and the store staff managing it.
  static void _openOrderById(int orderId) {
    final nav = navigatorKey?.currentState;
    if (nav == null) return;
    nav.push(
      MaterialPageRoute(
        builder: (_) => OrderTrackingScreen(orderId: orderId),
      ),
    );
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
