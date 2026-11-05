import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AnalyticsEvent {
  final String id;
  final String sessionId;
  final String eventName;
  final String screenName;
  final String? categoryId;
  final String? categoryName;
  final String? serviceId;
  final String? serviceName;
  final String? elementId;
  final double? xRatio;
  final double? yRatio;
  final double? scrollDepthPct;
  final double? value;
  final DateTime timestamp;

  AnalyticsEvent({
    required this.id,
    required this.sessionId,
    required this.eventName,
    required this.screenName,
    this.categoryId,
    this.categoryName,
    this.serviceId,
    this.serviceName,
    this.elementId,
    this.xRatio,
    this.yRatio,
    this.scrollDepthPct,
    this.value,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'session_id': sessionId,
        'event_name': eventName,
        'screen_name': screenName,
        'category_id': categoryId,
        'category_name': categoryName,
        'service_id': serviceId,
        'service_name': serviceName,
        'element_id': elementId,
        'x_ratio': xRatio,
        'y_ratio': yRatio,
        'scroll_depth_pct': scrollDepthPct,
        'value': value,
        'timestamp': timestamp.toIso8601String(),
      };
}

class AnalyticsTracker extends ChangeNotifier {
  static final AnalyticsTracker instance = AnalyticsTracker._();

  AnalyticsTracker._() {
    _initSession();
  }

  String _sessionId = 'SES-${DateTime.now().millisecondsSinceEpoch}';
  final List<AnalyticsEvent> _events = [];
  final _supabase = Supabase.instance.client;

  String get sessionId => _sessionId;
  List<AnalyticsEvent> get events => List.unmodifiable(_events);

  Future<void> _initSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var storedId = prefs.getString('analytics_session_id');
      if (storedId == null) {
        storedId = 'SES-${DateTime.now().millisecondsSinceEpoch}';
        await prefs.setString('analytics_session_id', storedId);
      }
      _sessionId = storedId;
    } catch (_) {}
  }

  void logEvent(AnalyticsEvent event) {
    _events.insert(0, event);
    notifyListeners();

    // Async log to Supabase analytics table
    _syncEventToDatabase(event);
  }

  Future<void> _syncEventToDatabase(AnalyticsEvent event) async {
    try {
      await _supabase.from('user_analytics_events').insert(event.toJson());
    } catch (e) {
      debugPrint('Analytics sync debug notice: $e');
    }
  }

  // --- Specialized Tracking Helpers ---

  void logScreenView(String screenName) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'screen_view',
      screenName: screenName,
    ));
  }

  void logCategoryView(String categoryName) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'category_view',
      screenName: 'CategoryScreen',
      categoryName: categoryName,
    ));
  }

  void logServiceView(String categoryName, String serviceName, String serviceId) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'service_view',
      screenName: 'ServiceDetails',
      categoryName: categoryName,
      serviceName: serviceName,
      serviceId: serviceId,
    ));
  }

  void logServiceClick(String categoryName, String serviceName, String serviceId) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'service_click',
      screenName: 'CategoryDetailScreen',
      categoryName: categoryName,
      serviceName: serviceName,
      serviceId: serviceId,
    ));
  }

  void logButtonClick(String buttonName, String screenName, {double? xRatio, double? yRatio}) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'button_click',
      screenName: screenName,
      elementId: buttonName,
      xRatio: xRatio,
      yRatio: yRatio,
    ));
  }

  void logBookingFormStart(String categoryName, String serviceName) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'booking_form_start',
      screenName: 'DynamicBookingScreen',
      categoryName: categoryName,
      serviceName: serviceName,
    ));
  }

  void logBookingFormSubmit(String categoryName, String serviceName, double amount) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'booking_form_submit',
      screenName: 'DynamicBookingScreen',
      categoryName: categoryName,
      serviceName: serviceName,
      value: amount,
    ));
  }

  void logCheckoutOpen(String categoryName, String serviceName, double amount) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'checkout_open',
      screenName: 'CheckoutSheet',
      categoryName: categoryName,
      serviceName: serviceName,
      value: amount,
    ));
  }

  void logPaymentStatus(String bookingId, String status, double amount) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: status == 'verified' ? 'payment_success' : 'payment_failed',
      screenName: 'PaymentGateway',
      elementId: bookingId,
      value: amount,
    ));
  }

  void logScrollDepth(String screenName, double scrollPct) {
    logEvent(AnalyticsEvent(
      id: 'EVT-${DateTime.now().microsecondsSinceEpoch}',
      sessionId: _sessionId,
      eventName: 'scroll_depth',
      screenName: screenName,
      scrollDepthPct: scrollPct,
    ));
  }
}
