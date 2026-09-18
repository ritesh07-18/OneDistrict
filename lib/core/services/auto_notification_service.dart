import 'dart:convert';
import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../language_provider.dart';
import '../../features/grocery/grocery_home_screen.dart';
import '../../features/events/screens/events_browse_screen.dart';
import '../utils/friendly_greeting.dart';
import 'fcm_service.dart';

/// A single notification template with English and Hindi copies. `{name}` is
/// replaced at scheduling time with the signed-in user's first name (or an
/// empty string when logged out).
class _AutoTemplate {
  final String titleEn, titleHi;
  final String bodyEn, bodyHi;

  /// Deep-link route stored in the notification payload:
  /// 'grocery' opens the grocery home, 'events' opens event/ticket booking.
  final String? route;

  const _AutoTemplate(this.titleEn, this.titleHi, this.bodyEn, this.bodyHi,
      [this.route]);
}

class AutoNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const String _channelId = 'high_importance_channel';
  static const String _channelName = 'High Importance Notifications';
  static const String _channelDesc = 'This channel is used for important notifications.';

  // ---------------------------------------------------------------------------
  // Time-of-day greeting pools — conversational, name-friendly.
  // ---------------------------------------------------------------------------

  static const List<_AutoTemplate> _morningGreetings = [
    _AutoTemplate(
      'Good morning, {name} ☀️',
      'सुप्रभात, {name} ☀️',
      'A fresh day in Balrampur — new services and businesses are waiting for you.',
      'बलरामपुर में आज नई सेवाएं और व्यवसाय आपका इंतज़ार कर रहे हैं।',
    ),
    _AutoTemplate(
      'Rise and shine, {name}! ☀️',
      'उठो और चमकें, {name}! ☀️',
      'Start your day right — check out today\'s top-rated listings near you.',
      'दिन की शुरुआत अच्छी करें — आज के टॉप-रेटेड व्यवसाय देखें।',
    ),
    _AutoTemplate(
      'Morning, {name}!',
      'सुप्रभात, {name}!',
      'Your district has updates — discover plumbers, caterers and more.',
      'आपके जिले में नई अपडेट्स हैं — प्लंबर, कैटरर और बहुत कुछ।',
    ),
    _AutoTemplate(
      'Good morning ☀️',
      'सुप्रभात ☀️',
      'New listings appear daily — see what\'s fresh in Balrampur today.',
      'हर दिन नई लिस्टिंग आती हैं — आज बलरामपुर में क्या नया है देखें।',
    ),
  ];

  static const List<_AutoTemplate> _afternoonGreetings = [
    _AutoTemplate(
      'Good afternoon, {name} 🌞',
      'नमस्ते, {name} 🌞',
      'Planning something? Find trusted services & businesses in Balrampur.',
      'कुछ योजना बना रहे हैं? बलरामपुर में भरोसेमंद सेवाएं खोजें।',
    ),
    _AutoTemplate(
      'Afternoon check-in, {name}!',
      'दोपहर का ससंदेश, {name}!',
      'Fresh listings and offers are up — take a quick browse while you can.',
      'नई लिस्टिंग और ऑफ़र आ गए हैं — फुर्सत में एक नज़र डालें।',
    ),
    _AutoTemplate(
      'Good afternoon 🌞',
      'नमस्ते 🌞',
      'Looking for a business, property or service? OneDistrict has it all.',
      'व्यवसाय, प्रॉपर्टी या सेवा चाहिए? OneDistrict में सब कुछ है।',
    ),
  ];

  static const List<_AutoTemplate> _eveningGreetings = [
    _AutoTemplate(
      'Good evening, {name} 🌇',
      'शुभ संध्या, {name} 🌇',
      'Wind down with a browse — today\'s fresh listings are live.',
      'आराम से देखिए — आज की नई लिस्टिंग्स लाइव हैं।',
    ),
    _AutoTemplate(
      'Evening, {name}!',
      'संध्या, {name}!',
      'Plan tomorrow — book what you need from trusted local businesses tonight.',
      'कल की योजना बनाएं — आज रात ही स्थानीय व्यवसायों से बुक करें।',
    ),
    _AutoTemplate(
      'Good evening 🌇',
      'शुभ संध्या 🌇',
      'Explore today\'s top-rated services and businesses in your district.',
      'अपने जिले के आज के सबसे अच्छे सेवा और व्यवसाय जानें।',
    ),
  ];

  static const List<_AutoTemplate> _nightGreetings = [
    _AutoTemplate(
      'Good night, {name} 🌙',
      'शुभ रात्रि, {name} 🌙',
      'Before you sleep — anything you need delivered from nearby stores tomorrow?',
      'सोने से पहले — कल पास की दुकानों से कुछ चाहिए?',
    ),
    _AutoTemplate(
      'Good night 🌙',
      'शुभ रात्रि 🌙',
      'Tomorrow\'s orders and bookings can be placed tonight — plan ahead.',
      'कल के ऑर्डर और बुकिंग आज रात ही रखें — पहले से तैयारी करें।',
    ),
  ];

  // ---------------------------------------------------------------------------
  // Action reminders — the "new options" the user can tap through to.
  // ---------------------------------------------------------------------------

  static const List<_AutoTemplate> _groceryAction = [
    _AutoTemplate(
      '{name}, craving something? 🛒',
      '{name}, कुछ खाने का मन है? 🛒',
      'Order groceries from your favourite Balrampur store in minutes.',
      'बलरामपुर की अपनी पसंदीदा दुकान से मिनटों में किराना ऑर्डर करें।',
      'grocery',
    ),
    _AutoTemplate(
      '{name}, running low on essentials? 🛒',
      '{name}, राशन खत्म हो रहा है? 🛒',
      'Stock up your kitchen — order groceries online from local shops.',
      'रसोई भर लें — स्थानीय दुकानों से ऑनलाइन किराना ऑर्डर करें।',
      'grocery',
    ),
    _AutoTemplate(
      'Shopping list ready, {name}? ✅',
      '{name}, शॉपिंग लिस्ट तैयार है? ✅',
      'Send your grocery list and get it delivered fast from local stores.',
      'अपनी किराना लिस्ट भेजें और स्थानीय दुकानों से तेज़ डिलीवरी पाएं।',
      'grocery',
    ),
  ];

  static const List<_AutoTemplate> _dandiyaAction = [
    _AutoTemplate(
      '{name}, Dandiya Night is coming! 🪩',
      '{name}, डांडिया नाइट आ रही है! 🪩',
      'Book your Dandiya Night tickets in Balrampur before they sell out.',
      'बलरामपुर में डांडिया नाइट के टिकट बुक करें — पहले ही खत्म हो सकते हैं।',
      'events',
    ),
    _AutoTemplate(
      '{name}, the Garba floor awaits! 💃',
      '{name}, गरबा फ्लोर आपका इंतज़ार कर रहा है! 💃',
      'Reserve your spot for Navratri Dandiya Night in Balrampur now.',
      'बलरामपुर में नवरात्रि डांडिया नाइट के लिए अपनी सीट अभी बुक करें।',
      'events',
    ),
    _AutoTemplate(
      'Book your Balrampur Dandiya passes! 🎟️',
      'बलरामपुर डांडिया पास बुक करें! 🎟️',
      'Garba Night & Dandiya Night tickets are live — grab yours today.',
      'गरबा नाइट और डांडिया नाइट के टिकट लाइव हैं — आज ही पाएं।',
      'events',
    ),
  ];

  // ---------------------------------------------------------------------------
  // Festival / occasion greetings, keyed by FriendlyGreeting.season code.
  // ---------------------------------------------------------------------------

  static const Map<String, List<_AutoTemplate>> _occasionTemplates = {
    FriendlyGreeting.seasonNavratri: [
      _AutoTemplate(
        'Happy Navratri, {name}! 🪩',
        'नवरात्रि की शुभकामनाएं, {name}! 🪩',
        'Dandiya Night tickets for Balrampur are live — book your passes now!',
        'बलरामपुर में डांडिया नाइट के टिकट लाइव हैं — पास अभी बुक करें!',
        'events',
      ),
      _AutoTemplate(
        'Navratri is here, {name} 🌟',
        'नवरात्रि आ गई, {name} 🌟',
        'Join the celebration — grab your Garba Night passes in Balrampur.',
        'ज़श्न का हिस्सा बनें — बलरामपुर में गरबा नाइट के पास लें।',
        'events',
      ),
    ],
    FriendlyGreeting.seasonDiwali: [
      _AutoTemplate(
        'Happy Diwali, {name}! 🪔',
        'दीपावली की शुभकामनाएं, {name}! 🪔',
        'Stock up for the festival — order groceries & sweets from local stores in one tap.',
        'त्योहार की तैयारी — एक टैप में स्थानीय दुकानों से किराना और मिठाई ऑर्डर करें।',
        'grocery',
      ),
      _AutoTemplate(
        'Diwali glow, {name} ✨',
        'दीवाली की रोशनी, {name} ✨',
        'Fresh festive listings are up — find decor, gifts and services near you.',
        'त्योहार की नई लिस्टिंग आ गईं — सजावट, उपहार और सेवाएं खोजें।',
      ),
    ],
    FriendlyGreeting.seasonHoli: [
      _AutoTemplate(
        'Happy Holi, {name}! 🎨',
        'होली की शुभकामनाएं, {name}! 🎨',
        'Festival vibes are in the air — book services & events in Balrampur.',
        'त्योहार की रंगत है — बलरामपुर में सेवाएं और इवेंट बुक करें।',
        'events',
      ),
    ],
    FriendlyGreeting.seasonNewYear: [
      _AutoTemplate(
        'Happy New Year, {name}! 🎆',
        'नव वर्ष की शुभकामनाएं, {name}! 🎆',
        'Here\'s to fresh starts — explore new listings in your district today.',
        'नई शुरुआत के लिए — आज अपने जिले की नई लिस्टिंग देखें।',
      ),
    ],
    FriendlyGreeting.seasonIndependence: [
      _AutoTemplate(
        'Happy Independence Day, {name}! 🇮🇳',
        'स्वतंत्रता दिवस की शुभकामनाएं, {name}! 🇮🇳',
        'Celebrate the pride of our district — discover homegrown businesses.',
        'अपने जिले के गौरव का ज़श्न मनाएं — स्थानीय व्यवसायों को जानें।',
      ),
    ],
    FriendlyGreeting.seasonChristmas: [
      _AutoTemplate(
        'Merry Christmas, {name}! 🎄',
        'बड़े दिन की शुभकामनाएं, {name}! 🎄',
        'Wrap up the year — find gifts, services & festive deals near you.',
        'साल का समापन करें — पास में उपहार, सेवाएं और ऑफ़र खोजें।',
      ),
    ],
  };

  static const List<_AutoTemplate> _extraInfo = [
    _AutoTemplate(
      'List your business, {name}!',
      'अपना व्यवसाय लिस्ट करें, {name}!',
      'Join OneDistrict and reach thousands of local customers.',
      'OneDistrict से जुड़ें और हज़ारों स्थानीय ग्राहकों तक पहुंचें।',
    ),
    _AutoTemplate(
      'Fresh listings today, {name}',
      'आज की नई लिस्टिंग, {name}',
      'New properties, vehicles and services are added daily — check them out!',
      'नई प्रॉपर्टी, वाहन और सेवाएं रोज़ जुड़ती हैं — देखें!',
    ),
  ];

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

  /// Schedules recurring personalized notifications every ~3 hours
  /// (07:00–22:00) for the next [dayCount] days. Each message greets the user
  /// by first name with a time-of-day greeting, occasionally nudges them to
  /// order groceries or book Dandiya Night tickets in Balrampur, and serves
  /// festival wishes on occasion — all with deep-link payloads so tapping a
  /// reminder jumps straight to the right screen.
  static Future<void> scheduleDaily({int dayCount = 4}) async {
    if (kIsWeb) return;
    await init();

    await _plugin.cancelAll();

    final firstName = await _userFirstName();
    final lang = LanguageProvider.lastLocaleCode == 'hi' ? 'hi' : 'en';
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
        final template = _pickTemplate(scheduled, firstName, lang, random);
        final id = nextId++;

        try {
          await _plugin.zonedSchedule(
            id: id,
            title: _localized(template, lang, 'title', firstName),
            body: _localized(template, lang, 'body', firstName),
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
            payload: template.route == null
                ? null
                : jsonEncode({'route': template.route}),
          );
          scheduledCount++;
        } catch (e) {
          debugPrint('Failed to schedule notification $id: $e');
        }
      }
    }

    debugPrint(
        'Scheduled $scheduledCount personalized notifications every ~3 hours for next $dayCount days');
  }

  static Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  static String _localized(
      _AutoTemplate template, String lang, String field, String? name) {
    final raw = field == 'title'
        ? (lang == 'hi' ? template.titleHi : template.titleEn)
        : (lang == 'hi' ? template.bodyHi : template.bodyEn);
    return raw.replaceAll('{name}', name ?? '');
  }

  /// Picks a message for a slot: mostly the time-of-day greeting, blended with
  /// action reminders (grocery / Dandiya tickets) and festival wishes.
  static _AutoTemplate _pickTemplate(
      DateTime scheduled, String? name, String lang, Random random) {
    final candidates = <_AutoTemplate>[];
    final season = FriendlyGreeting.season(scheduled);
    final hour = scheduled.hour;

    if (hour >= 5 && hour < 12) {
      candidates.addAll(_morningGreetings);
    } else if (hour >= 12 && hour < 17) {
      candidates.addAll(_afternoonGreetings);
    } else if (hour >= 17 && hour < 21) {
      candidates.addAll(_eveningGreetings);
    } else {
      candidates.addAll(_nightGreetings);
    }

    candidates.addAll(_groceryAction);
    candidates.addAll(_dandiyaAction);
    candidates.addAll(_extraInfo);

    if (season != null) {
      final occasion = _occasionTemplates[season];
      if (occasion != null) candidates.addAll(occasion);
    }

    return candidates[random.nextInt(candidates.length)];
  }

  /// First name of the signed-in user, or null when logged out / unknown.
  static Future<String?> _userFirstName() async {
    if (kIsWeb) return null;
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
              title: Text(LanguageProvider.lastLocaleCode == 'hi'
                  ? 'किराना'
                  : 'Grocery'),
            ),
            body: const GroceryHomeScreen(),
          ),
        ));
        break;
      case 'events':
        nav.push(MaterialPageRoute(
          builder: (_) => const EventsBrowseScreen(),
        ));
        break;
    }
  }
}