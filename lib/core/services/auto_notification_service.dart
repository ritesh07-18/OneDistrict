import 'dart:convert';
import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/grocery/screens/grocery_home_screen.dart';
// TICKETS-DISABLED: import kept out while the ticket feature is turned off.
// import 'package:onedistrict/features/events/screens/events_browse_screen.dart';
import 'package:onedistrict/core/utils/friendly_greeting.dart';
import 'package:onedistrict/core/services/fcm_service.dart';

/// The district this app serves. Used in Hinglish notification copy.
const String _district = 'Balrampur';

/// A single scheduled notification: Hinglish copy, already personalised with
/// the user's first name, plus an optional deep-link route.
class _Msg {
  final String title;
  final String body;

  /// Deep-link route: 'grocery' opens the grocery home, 'events' opens
  /// event/ticket booking. `null` means "no destination" — the notification is
  /// informational only.
  final String? route;

  const _Msg(this.title, this.body, [this.route]);
}

/// A reusable Hinglish message template. `{name}` is replaced with the user's
/// first name, `{n}` with a count from their context, `{extra}` with the piece
/// of context that made this line relevant (an event name, a festival wish).
class _Copy {
  final String title;
  final String body;
  final String? route;

  const _Copy(this.title, this.body, [this.route]);

  List<_Msg> expand(String name, {String? extra, int n = 0}) {
    String fill(String s) {
      if (name.isEmpty) {
        // Drop the vocative cleanly instead of leaving a dangling comma.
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

/// The facts pulled from the database that make a message personal instead of
/// generic. Every field is optional — a missing fact simply skips that message.
class _UserContext {
  /// Approved listings published in the district in the last 24 hours.
  int newListings = 0;

  /// Name + date of the next published event, when one is within a week.
  // TICKETS-DISABLED: event context fields unused while ticket feature is off.
  // String? eventName;
  // DateTime? eventDate;

  /// How many of the user's own listings expire within 3 days.
  int expiringListings = 0;

  /// How many grocery orders the user has left in a non-terminal state.
  int activeOrders = 0;
}

/// Local notifications: frequent, but never the same message twice.
///
/// The service fires a slot every [everyHours] hours between [startHour] and
/// [endHour] IST, for [dayCount] days. Every slot is composed from real
/// facts about the user — their name, their expiring listing, their open order,
/// the next event in the district, how many shops landed in the last 24 hours —
/// and a different variant is used for each slot so the same line never repeats
/// twice in a row. Copy is Hinglish (Roman script).
class AutoNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _channelDesc =
      'Personal reminders about your listings, orders and local events.';

  /// Every slot is anchored to Indian Standard Time regardless of the device's
  /// own timezone, so "8 in the morning" means 8 AM IST on every phone.
  static const String _timeZone = 'Asia/Kolkata';

  static tz.Location get _ist => tz.getLocation(_timeZone);

  // ---------------------------------------------------------------------------
  // Hinglish copy fragments
  // ---------------------------------------------------------------------------

  static const List<String> _hinglishDays = [
    'Somvaar',
    'Mangalvaar',
    'Budhvaar',
    'Guruvaar',
    'Shukravaar',
    'Shanivaar',
    'Ravivaar',
  ];

  static const Map<String, String> _hinglishWishes = {
    FriendlyGreeting.seasonNavratri: 'Navratri ki bahut shubhkamnaye',
    FriendlyGreeting.seasonDiwali: 'Diwali ki bahut bahut shubhkamnaye',
    FriendlyGreeting.seasonHoli: 'Holi ke rang aaj khush mazaa aayega',
    FriendlyGreeting.seasonNewYear: 'Naye saal ki shubhkamnaye',
    FriendlyGreeting.seasonIndependence: 'Swatantrata Diwas ki shubhkamnaye',
    FriendlyGreeting.seasonChristmas: 'Christmas ki shubhkamnaye',
  };

  static String _timeGreeting(int hour) {
    if (hour >= 5 && hour < 12) return 'Subh';
    if (hour >= 12 && hour < 17) return 'Namaste';
    if (hour >= 17 && hour < 21) return 'Shaam';
    return 'Raat';
  }

  static List<_Msg> _resolveAll(List<_Copy> pool, String name,
          {String? extra, int n = 0}) =>
      [for (final c in pool) ...c.expand(name, extra: extra, n: n)];

  // --- Urgent / personal -----------------------------------------------------

  static const List<_Copy> _expiringCopy = [
    _Copy('{name}, aapki listing khatam hone wali hai',
        'Kuch hi din bache hain — Profile se ek tap mein renew kar lijiye, listing wapas online ho jayegi.'),
    _Copy('{name}, listing expire hone mein kuch din',
        '30 din ki listing khatam ho rahi hai. Time pe renew kiye toh aapka number customers ko dikhta rahega.'),
    _Copy('{name}, aapki listing ka time khatam ho raha hai ☀️',
        'Abhi renew kar lijiye — nayi listing ko dobara approve hone mein waqt lagta hai.'),
  ];

  static const List<_Copy> _orderCopy = [
    _Copy('{name}, aapka order chal raha hai 🛒',
        'Order ki current status dekhne ke liye app kholiye — store jaldi update karta hai.',
        'grocery'),
    _Copy('{name}, aapke order ki update ready hai',
        'Delivery wala kahan tak pahuncha hai — ek tap mein dekh lijiye.',
        'grocery'),
  ];

  // TICKETS-DISABLED: event promo copy unused while the ticket feature is off.
  // static const List<_Copy> _eventCopy = [
  //   _Copy('{name}, "{extra}" aaj hai! 🎟️',
  //       'Tickets abhi book kar lo — jaldi khatam ho sakte hain.', 'events'),
  //   _Copy('{name}, "{extra}" ka din aa raha hai 🪩',
  //       'Apne logo ke saath enjoy karne ke liye entry pass abhi le lo.', 'events'),
  //   _Copy('{name}, "{extra}" ki taiyari ho gayi?',
  //       'Gate par QR dikhna padta hai — booking ke baad ticket app mein hi milega.',
  //       'events'),
  // ];

  // --- Discovery -------------------------------------------------------------

  static const List<_Copy> _newListingCopy = [
    _Copy('{name}, 24 ghante mein {n} nayi listings',
        'Naye dukan, service aur property dekh lijiye — $_district ke andar ki hi hain.'),
    _Copy('{name}, aaj {n} nayi listing live hui',
        'Sabse nayi cheezein dekhein — number pe seedha call kar sakte hain.'),
    _Copy('{name}, district mein {n} naye options',
        'Property, vehicle ya service — jo chahiye woh yahin milega.'),
  ];

  static const List<_Copy> _festivalCopy = [
    _Copy('{name}, {extra}! 🎉',
        'Aaj ka din mazedaar hai — $_district ke local dukan aur services dekhiye.'),
    _Copy('{name}, {extra} 🎊',
        'Tyohaar ka mazaa lijiye — ghar ki chahiye cheez yahin se mangwa lijiye.'),
  ];

  static const List<_Copy> _groceryCopy = [
    _Copy('{name}, kuch mangwana hai? 🛒',
        '$_district ki paas ki dukan se kiranana, 2 tap mein.', 'grocery'),
    _Copy('{name}, ghar ka kiranana khatam ho raha hai?',
        'Apni list photo karke bhej do, dukan wala ghar tak pahuncha dega.', 'grocery'),
    _Copy('{name}, shaam ka khaana plan hai? 🍛',
        'Asaas wale din ka khaana aj hi arrange kar lijiye — tez delivery.', 'grocery'),
  ];

  // --- Time-of-day -----------------------------------------------------------

  static const List<_Copy> _morningCopy = [
    _Copy('Subh good morning {name}! ☀️',
        'Aaj $_district mein kya naya aaya hai — ek nazar daal lijiye.'),
    _Copy('Subh {name}, chai ke saath app kholiye ☕',
        'Naye dukan, property aur service — sab ek hi jagah.'),
    _Copy('{name}, naye din mein kuch naya dhoondhiye ☀️',
        'Kal ke raat tak yahi listing aapke number pe dikhti rakhengi.'),
  ];

  static const List<List<_Copy>> _afternoonPools = [
    [
      _Copy('Namaste {name}! 🌞',
          'Dopahar ka mazaa lijiye — $_district mein kuch naya jaisa kuch hai.'),
      _Copy('{name}, dopahar mein kuch dekhna hai?',
          'Property se lekar electrician tak — sab kuch yahin.'),
      _Copy('{name}, kuch mangwana ho to abhi soch lijiye 🌞',
          'Samay shaam hone se pehle order rakh lijiye, delivery aasan rahegi.'),
    ],
    [
      _Copy('Namaste {name}, dopahar ka mazaa! 🌞',
          'Ghar ka kiranana ya koi service — sab kuch ek hi app mein.'),
      _Copy('{name}, kuch naya dikh raha hai',
          'Aaj ke naye listings dekhein, choose karke turant call kar lijiye.'),
    ],
  ];

  static const List<_Copy> _eveningCopy = [
    _Copy('Shaam ho gayi {name}! 🌇',
        'Aaj ka kaam yahan se shuru — dukan, service, property, sab kuch.'),
    _Copy('{name}, shaam ka plan ban gaya? 🌇',
        'Kal ke liye abhi book kar lijiye, raat ko time nahi milega.'),
    _Copy('{name}, aaj ka ek kaam kar lijiye ⚡',
        'Jis cheez ki zaroorat hai, usse aaj hi dekh lijiye.'),
  ];

  static const List<_Copy> _nightCopy = [
    _Copy('Raat ho gayi {name} 🌙',
        'Kal ka order aur booking aaj raat hi rakh lijiye — subah fataad hoti hai.'),
    _Copy('{name}, sone se pehle ek nazar 🌙',
        'Kal kya chahiye woh aaj decide kar lijiye.'),
    _Copy('{name}, good night 🌙',
        'Kal subah ki taiyari aaj raat hi kar lijiye.'),
  ];

  static List<_Copy> _poolForHour(int hour) {
    if (hour >= 5 && hour < 12) return _morningCopy;
    if (hour >= 12 && hour < 17) return _afternoonPools[hour % _afternoonPools.length];
    if (hour >= 17 && hour < 21) return _eveningCopy;
    return _nightCopy;
  }

  /// Rotating cursor so consecutive slots never land on the same line.
  static int _cursor = 0;

  // ---------------------------------------------------------------------------
  // Plugin setup
  // ---------------------------------------------------------------------------

  /// Initializes the local-notifications plugin, creates the required channel,
  /// requests the permissions that make scheduled notifications actually show,
  /// and wires up the tap handler that deep-links to the grocery / events tabs.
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

    // Android 13+: without this the OS silently drops every notification.
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('requestNotificationsPermission failed: $e');
    }

    // Android 12+: exact alarms make the hourly slots land on time instead of
    // being batched into the next maintenance window. Declared in the manifest;
    // if the user declines we fall back to inexact scheduling.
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

  // ---------------------------------------------------------------------------
  // Scheduling
  // ---------------------------------------------------------------------------

  /// Fills a slot every [everyHours] hours between [startHour] and [endHour]
  /// IST, for the next [dayCount] days.
  ///
  /// Everything previously scheduled is cancelled first, so switching cadence
  /// never leaves stale notifications behind.
  ///
  /// A signed-out user gets a plain, unnamed version of every message rather
  /// than nothing: there is nothing personal to say, but the district content
  /// (new shops, events, offers) is still worth a nudge.
  static Future<void> scheduleDaily({
    int dayCount = 4,
    int everyHours = 2,
    int startHour = 8,
    int endHour = 24,
  }) async {
    if (kIsWeb) return;
    if (everyHours < 1) everyHours = 1;
    if (endHour <= startHour) endHour = startHour + 1;

    await init();

    // Drop everything queued by any previous build before adding anything.
    await _plugin.cancelAll();

    final user = Supabase.instance.client.auth.currentUser;
    final name = (user == null ? null : await _userFirstName()) ?? '';
    final ctx =
        user == null ? _UserContext() : await _loadContext(user.id);

    final now = tz.TZDateTime.now(_ist);
    final random = Random();
    final useExact = await _canScheduleExact();
    var nextId = 10000;
    var scheduledCount = 0;

    for (int d = 0; d < dayCount; d++) {
      for (int hour = startHour; hour <= endHour; hour += everyHours) {
        final day = DateTime(now.year, now.month, now.day + d);
        final msg = _compose(ctx, name, day, hour);

        final scheduled = tz.TZDateTime(
          _ist,
          day.year,
          day.month,
          day.day,
          hour,
          // A few minutes of jitter so the slots don't all land on the hour.
          random.nextInt(12),
        );
        if (!scheduled.isAfter(now)) continue;

        final id = nextId++;
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: msg.title,
            body: msg.body,
            scheduledDate: scheduled,
            notificationDetails: _details,
            androidScheduleMode: useExact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            payload: msg.route == null ? null : jsonEncode({'route': msg.route}),
          );
          scheduledCount++;
        } catch (e) {
          debugPrint('Failed to schedule notification $id: $e');
        }
      }
    }

    debugPrint(
        'Scheduled $scheduledCount notification(s) — 1 per $everyHours h between '
        '$startHour:00 and $endHour:00 for $dayCount days');
  }

  /// Fires one notification immediately, bypassing the schedule. Used to prove
  /// notifications work on a device without waiting for the next slot.
  ///
  /// [title] / [body] override the composed message (used by the admin screen
  /// to preview an exact broadcast). Returns false on web or when the OS has no
  /// notification permission.
  static Future<bool> showNow({String? title, String? body}) async {
    if (kIsWeb) return false;
    await init();

    final user = Supabase.instance.client.auth.currentUser;
    final name = (user == null ? null : await _userFirstName()) ?? '';
    final ctx = user == null ? _UserContext() : await _loadContext(user.id);

    final msg = _compose(ctx, name, DateTime.now(), DateTime.now().hour);
    try {
      await _plugin.show(
        id: _nowId,
        title: (title != null && title.trim().isNotEmpty)
            ? title.trim()
            : msg.title,
        body: (body != null && body.trim().isNotEmpty) ? body.trim() : msg.body,
        notificationDetails: _details,
        payload: msg.route == null ? null : jsonEncode({'route': msg.route}),
      );
      return true;
    } catch (e) {
      debugPrint('showNow failed: $e');
      return false;
    }
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  /// Stable id for the immediate-push notification so repeated taps replace it
  /// instead of stacking up.
  static const int _nowId = 999999;

  // ---------------------------------------------------------------------------
  // Composition — most specific, most useful message first
  // ---------------------------------------------------------------------------

  /// Builds the message for one slot. Candidates are ordered most-specific
  /// first, then picked from with a rotating cursor so two slots in a row never
  /// show the same line.
  static _Msg _compose(_UserContext ctx, String name, DateTime day, int hour) {
    final dayName = _hinglishDays[day.weekday - 1];
    final wish = _hinglishWishes[FriendlyGreeting.season(day)];
    final candidates = <_Msg>[];

    // 1. The user's own listing is about to die — the single most useful thing
    //    we could ever tell them.
    if (ctx.expiringListings > 0) {
      candidates.addAll(_resolveAll(_expiringCopy, name));
    }

    // 2. An order they placed is still moving.
    if (ctx.activeOrders > 0) {
      candidates.addAll(_resolveAll(_orderCopy, name));
    }

    // 3. An event in the district within the next week.
    // TICKETS-DISABLED: event/ticket promo notifications are turned off while
    // the ticket feature is off.
    // if (ctx.eventName != null && ctx.eventDate != null) {
    //   final extra =
    //       '${_whenText(ctx.eventDate!.difference(day).inDays)} ${ctx.eventName}';
    //   candidates.addAll(_resolveAll(_eventCopy, name, extra: extra));
    // }

    // 4. Something new actually landed in the district.
    if (ctx.newListings > 0) {
      candidates.addAll(_resolveAll(_newListingCopy, name, n: ctx.newListings));
    }

    // 5. Festival / occasion.
    if (wish != null) {
      candidates.addAll(_resolveAll(_festivalCopy, name, extra: wish));
    }

    // 6. Everyday district content.
    candidates.addAll(_resolveAll(_groceryCopy, name));

    // 7. Time-of-day line.
    candidates.addAll(_resolveAll(_poolForHour(hour), name));

    if (candidates.isEmpty) {
      return _Msg(
        '${_timeGreeting(hour)} $_district se!',
        '$dayName ko nayi cheezein dhoondhne ke liye app kholiye.',
      );
    }

    final picked = candidates[_cursor % candidates.length];
    _cursor++;
    return picked;
  }

  // TICKETS-DISABLED: helper unused while the ticket feature is off.
  // static String _whenText(int daysAway) {
  //   if (daysAway <= 0) return 'Aaj';
  //   if (daysAway == 1) return 'Kal';
  //   if (daysAway == 2) return 'Parso';
  //   if (daysAway <= 7) return '$daysAway din baad';
  //   return 'Jaldi hi';
  // }

  // ---------------------------------------------------------------------------
  // Data
  // ---------------------------------------------------------------------------

  /// First name of the signed-in user, or null when unknown.
  static Future<String?> _userFirstName() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return null;

    var name = user.userMetadata?['name']?.toString().trim() ?? '';
    if (name.isEmpty) {
      try {
        final data = await Supabase.instance.client
            .from('profiles')
            .select('name')
            .eq('id', user.id)
            .maybeSingle();
        name = data?['name']?.toString().trim() ?? '';
      } catch (_) {}
    }
    if (name.isEmpty) return null;
    final first = name.split(' ').first;
    return first.isEmpty ? null : first;
  }

  /// Best-effort read of the few facts that make a message personal. Every
  /// query is independent and failure-tolerant: a dead network just means we
  /// fall back to the quiet-day message.
  static Future<_UserContext> _loadContext(String userId) async {
    final ctx = _UserContext();
    final db = Supabase.instance.client;

    // The user's own listings that are about to expire.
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

    // Orders still in a non-terminal state.
    try {
      final data = await db
          .from('grocery_orders')
          .select('id')
          .eq('user_id', userId)
          .inFilter('status', const [
            'AWAITING_PAYMENT',
            'PENDING_STORE_APPROVAL',
            'WAITING_FOR_CUSTOMER_CONFIRMATION',
            'STORE_ACCEPTED',
            'DELIVERY_CONFIRMED',
            'PREPARING',
            'PACKED',
            'OUT_FOR_DELIVERY',
          ]);
      ctx.activeOrders = (data as List).length;
    } catch (_) {}

    // New public listings in the last 24 hours.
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

    // Next published event within the week.
    // TICKETS-DISABLED: event lookup unused while the ticket feature is off.
    // try {
    //   final data = await db
    //       .from('events')
    //       .select('event_name, event_date')
    //       .eq('status', 'active')
    //       .gte('event_date', DateTime.now().toIso8601String().substring(0, 10))
    //       .order('event_date', ascending: true)
    //       .limit(1);
    //   final row = (data as List).isEmpty ? null : data.first;
    //   final rawName = row?['event_name']?.toString().trim() ?? '';
    //   final rawDate = row?['event_date']?.toString();
    //   if (rawName.isNotEmpty && rawDate != null && rawDate.isNotEmpty) {
    //     ctx.eventName = rawName;
    //     ctx.eventDate = DateTime.tryParse(rawDate);
    //   }
    // } catch (_) {}

    return ctx;
  }

  // ---------------------------------------------------------------------------
  // Tap handling
  // ---------------------------------------------------------------------------

  /// Tap handler: decodes the payload route and opens the matching screen.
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
    final nav = FCMService.navigatorKey?.currentState;
    if (nav == null || route == null || route.isEmpty) return;
    switch (route) {
      case 'grocery':
        nav.push(MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: const Text('Kiranana'),
            ),
            body: const GroceryHomeScreen(),
          ),
        ));
        break;
      case 'events':
        // TICKETS-DISABLED: event deep-link from notifications is turned off
        // while the ticket feature is off.
        // nav.push(MaterialPageRoute(
        //   builder: (_) => const EventsBrowseScreen(),
        // ));
        break;
    }
  }
}