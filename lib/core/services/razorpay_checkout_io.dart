import 'package:razorpay_flutter/razorpay_flutter.dart';

/// Native Razorpay checkout (Android/iOS) behind the `razorpay_flutter` plugin.
///
/// The plugin instance and its listeners are shared for the lifetime of the
/// app so opening checkout from any screen keeps working after another screen
/// was disposed.
class RazorpayCheckout {
  RazorpayCheckout._();

  static Razorpay? _razorpay;
  static bool _bound = false;
  static void Function(String orderId, String paymentId, String signature)?
      _onSuccess;
  static void Function(int? code, String message)? _onError;

  /// Opens the Razorpay payment sheet for [options].
  ///
  /// Returns as soon as the sheet is open. Exactly one of [onSuccess] /
  /// [onError] is invoked when the sheet finishes; an [onError] with code `2`
  /// means the customer dismissed the sheet without paying.
  static Future<void> open({
    required Map<String, dynamic> options,
    required void Function(String orderId, String paymentId, String signature)
        onSuccess,
    required void Function(int? code, String message) onError,
  }) async {
    _onSuccess = onSuccess;
    _onError = onError;
    final razorpay = _razorpay ??= Razorpay();
    if (!_bound) {
      razorpay
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleSuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _handleError);
      _bound = true;
    }
    razorpay.open(options);
  }

  static void _handleSuccess(PaymentSuccessResponse? response) {
    if (response == null) return;
    _onSuccess?.call(
      response.orderId ?? '',
      response.paymentId ?? '',
      response.signature ?? '',
    );
  }

  static void _handleError(PaymentFailureResponse? response) {
    _onError?.call(response?.code, response?.message ?? '');
  }
}
