import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/theme/app_colors.dart';
import 'package:onedistrict/config/supabase_config.dart';

/// Razorpay client wrapper.
///
/// Public key lives in `.env` (`RAZORPAY_KEY_ID`) — safe to ship. The secret
/// lives ONLY inside the Supabase Edge Functions, which create the order and
/// verify+confirm the payment server-side.
class RazorpayService {
  /// Merchant name shown on the Razorpay payment sheet.
  static const String merchantName = 'Ritesh Maurya';

  static bool get isConfigured => razorpayKeyId.isNotEmpty;

  /// Creates a real Razorpay Order for an existing pending booking.
  /// Returns the `order_id` (and paise amount) needed to open checkout.
  static Future<Map<String, dynamic>> createOrder({
    required String bookingId,
  }) async {
    final res = await _invoke('razorpay-create-order', {
      'booking_id': bookingId,
    });
    final data = _asMap(res);
    final orderId = data['order_id']?.toString() ?? '';
    if (orderId.isEmpty) {
      throw RazorpayException('ORDER_CREATE_FAILED');
    }
    return data;
  }

  /// Verifies the Razorpay callback signature server-side and confirms the
  /// booking. Idempotent — safe to call again on retry.
  static Future<void> verifyAndConfirm({
    required String bookingId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    await _invoke('razorpay-verify', {
      'booking_id': bookingId,
      'razorpay_order_id': orderId,
      'razorpay_payment_id': paymentId,
      'razorpay_signature': signature,
    });
  }

  /// Creates a Razorpay Order for a pending grocery order (payment_method
  /// 'online'). Returns the `order_id` (and paise amount) for checkout.
  static Future<Map<String, dynamic>> createGroceryOrder({
    required String orderId,
  }) async {
    final res = await _invoke('grocery-create-order', {
      'order_id': orderId,
    });
    final data = _asMap(res);
    if ((data['order_id']?.toString() ?? '').isEmpty) {
      throw RazorpayException('ORDER_CREATE_FAILED');
    }
    return data;
  }

  /// Verifies the Razorpay signature and marks the grocery order as paid.
  static Future<void> verifyGroceryAndConfirm({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    await _invoke('grocery-verify', {
      'razorpay_order_id': orderId,
      'razorpay_payment_id': paymentId,
      'razorpay_signature': signature,
    });
  }

  /// Initiates a server-side Razorpay refund for the amount overpaid on a
  /// grocery order (e.g. after the store rejected out-of-stock items).
  /// Idempotent on the server — safe to call again on retry.
  static Future<Map<String, dynamic>> refundGroceryOrder({
    required String orderId,
  }) async {
    final res = await _invoke('grocery-refund', {'order_id': orderId});
    return _asMap(res);
  }

  /// Builds the Razorpay checkout options object.
  static Map<String, Object> checkoutOptions({
    required String orderId,
    required int amountPaise,
    required String eventName,
    required String currency,
    String? contact,
    String? email,
    String? bookingNo,
  }) {
    return {
      'key': razorpayKeyId,
      'amount': amountPaise,
      'currency': currency,
      'order_id': orderId,
      'name': merchantName,
      'description': '$eventName · $bookingNo',
      'theme': {'color': _primaryHex},
      'prefill': {
        if (contact != null && contact.isNotEmpty) 'contact': contact,
        if (email != null && email.isNotEmpty) 'email': email,
      },
      'modal': {'confirm_close': false, 'escape': true},
    }.cast<String, Object>();
  }

  static Future<dynamic> _invoke(String fn, Map<String, dynamic> body) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        fn,
        body: body,
      );
      return res.data;
    } on FunctionException catch (e) {
      // Carries our JSON error body in `details`.
      String code = 'PAYMENT_SERVICE_ERROR';
      final details = e.details;
      if (details is Map) {
        final err = details['error'];
        if (err != null) code = err.toString();
      } else if (details is String && details.isNotEmpty) {
        try {
          final decoded = jsonDecode(details);
          if (decoded is Map && decoded['error'] != null) {
            code = decoded['error'].toString();
          }
        } catch (_) {}
      }
      // Edge functions return "CODE:detail" for some checks — keep the CODE.
      throw RazorpayException(code.split(':').first);
    } catch (_) {
      throw RazorpayException('NETWORK_ERROR');
    }
  }

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    return const {};
  }

  static String get _primaryHex {
    final c = AppColors.primary;
    return '#${c.toARGB32().toRadixString(16).substring(2)}';
  }
}

/// Typed Razorpay flow exception. [code] maps to a friendly message.
class RazorpayException implements Exception {
  final String code;
  const RazorpayException(this.code);

  @override
  String toString() => 'RazorpayException($code)';

  /// Human friendly message for direct SnackBar use.
  String get message {
    switch (code) {
      case 'GATEWAY_NOT_ENABLED':
        return 'Online payment is not enabled for this event yet.';
      case 'INVALID_PAYMENT_METHOD':
      case 'INVALID_PAYMENT_STATUS':
      case 'ALREADY_PROCESSED':
        return 'This payment has already been processed.';
      case 'SIGNATURE_MISMATCH':
        return 'Payment could not be verified. Contact the organizer.';
      case 'ORDER_MISMATCH':
        return 'Payment could not be linked to your booking.';
      case 'RAZORPAY_ORDER_FAILED':
        return 'Could not start Razorpay payment right now. Please try again.';
      case 'RAZORPAY_REFUND_FAILED':
        return 'Refund could not be initiated right now. It will be retried.';
      case 'NOTHING_TO_REFUND':
        return 'There is nothing to refund on this order.';
      case 'PAYMENT_NOT_CAPTURED':
        return 'This order was not paid online, so no refund is needed.';
      case 'RAZORPAY_CREDENTIALS_NOT_CONFIGURED':
        return 'Razorpay payment is not configured yet.';
      default:
        return 'Payment could not be processed. Please try again.';
    }
  }
}