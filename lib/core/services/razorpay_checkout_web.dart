// Compiled ONLY for web builds via the conditional export in
// razorpay_checkout.dart, so dart:js_interop never leaks into mobile binaries.

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Razorpay Standard Checkout for the browser.
///
/// `razorpay_flutter` only implements Android/iOS platform channels, so on the
/// web its `open()` never reaches a browser: the failure happens inside an
/// `async void` where the caller's `try/catch` cannot see it, and the checkout
/// button spins forever. This implementation loads
/// `https://checkout.razorpay.com/v1/checkout.js` on demand and guarantees that
/// one of the caller's callbacks always runs.
class RazorpayCheckout {
  RazorpayCheckout._();

  static const String _scriptUrl =
      'https://checkout.razorpay.com/v1/checkout.js';

  static Future<void>? _scriptLoad;
  static void Function(String orderId, String paymentId, String signature)?
      _onSuccess;
  static void Function(int? code, String message)? _onError;
  static bool _succeeded = false;
  static bool _failed = false;

  /// Opens Razorpay's checkout modal for [options].
  ///
  /// Returns once the modal is open. [onSuccess] fires with the callback
  /// triple, [onError] with code `2` when the customer dismisses the modal
  /// without paying, and with a null code when the payment itself fails.
  static Future<void> open({
    required Map<String, dynamic> options,
    required void Function(String orderId, String paymentId, String signature)
        onSuccess,
    required void Function(int? code, String message) onError,
  }) async {
    _onSuccess = onSuccess;
    _onError = onError;
    _succeeded = false;
    _failed = false;

    try {
      await _ensureScript();

      final constructor = globalContext['Razorpay'];
      if (constructor == null || !constructor.isA<JSFunction>()) {
        throw StateError('RAZORPAY_GLOBAL_MISSING');
      }

      final checkoutOptions = options.jsify();
      if (checkoutOptions == null || !checkoutOptions.isA<JSObject>()) {
        throw StateError('CHECKOUT_OPTIONS_INVALID');
      }
      final config = checkoutOptions as JSObject;

      // `handler` fires once the payment succeeds; the modal's `ondismiss`
      // fires when the customer closes the checkout without paying.
      config['handler'] = _handleSuccess.toJS;
      final modal = _asObject(config['modal']) ?? JSObject();
      config['modal'] = modal;
      modal['ondismiss'] = _handleDismiss.toJS;

      final checkout =
          (constructor as JSFunction).callAsConstructor<JSObject>(config);

      // A failed attempt surfaces here. The customer may still retry inside
      // the same modal, so a failure must not block a later success.
      try {
        checkout.callMethod<JSAny?>(
          'on'.toJS,
          'payment.failed'.toJS,
          _handleFailure.toJS,
        );
      } catch (_) {
        // Older checkout builds without the event still work — a dismissed
        // modal reports the failure through `ondismiss`.
      }

      checkout.callMethod<JSAny?>('open'.toJS);
    } catch (_) {
      _fireError(null, 'CHECKOUT_OPEN_FAILED');
    }
  }

  static Future<void> _ensureScript() async {
    if (globalContext.has('Razorpay')) return;
    final pending = _scriptLoad;
    if (pending != null) return pending;

    final load = _injectScript();
    _scriptLoad = load;
    try {
      await load;
    } catch (_) {
      // Let the next attempt retry a failed download instead of caching it.
      if (identical(_scriptLoad, load)) _scriptLoad = null;
      rethrow;
    }
  }

  static Future<void> _injectScript() async {
    final document = _asObject(globalContext['document']);
    if (document == null) throw StateError('NO_DOCUMENT');
    final parent = _asObject(document['body']) ??
        _asObject(document['documentElement']);
    if (parent == null) throw StateError('NO_DOM_PARENT');

    final completer = Completer<void>();
    final script = document.callMethod<JSObject>(
      'createElement'.toJS,
      'script'.toJS,
    );
    script['src'] = _scriptUrl.toJS;
    script['async'] = true.toJS;
    script['onload'] = ((JSAny? _) => completer.complete()).toJS;
    script['onerror'] = ((JSAny? _) =>
            completer.completeError(StateError('RAZORPAY_SCRIPT_LOAD_FAILED')))
        .toJS;
    parent.callMethod<JSAny?>('appendChild'.toJS, script);

    await completer.future;
  }

  static void _handleSuccess(JSAny? response) {
    if (_succeeded) return;
    final source = _asObject(response);
    final orderId = _readString(source, 'razorpay_order_id');
    final paymentId = _readString(source, 'razorpay_payment_id');
    final signature = _readString(source, 'razorpay_signature');
    if (orderId.isEmpty || paymentId.isEmpty || signature.isEmpty) {
      _fireError(null, 'PAYMENT_RESPONSE_INCOMPLETE');
      return;
    }
    _succeeded = true;
    _onSuccess?.call(orderId, paymentId, signature);
  }

  static void _handleFailure(JSAny? _) {
    if (_succeeded || _failed) return;
    _failed = true;
    _fireError(null, 'PAYMENT_FAILED');
  }

  static void _handleDismiss(JSAny? _) {
    // A completed payment also closes the modal — never report that as a
    // cancellation, and never report twice.
    if (_succeeded || _failed) return;
    _failed = true;
    _fireError(2, 'PAYMENT_CANCELLED');
  }

  static void _fireError(int? code, String message) {
    _onError?.call(code, message);
  }

  static JSObject? _asObject(JSAny? value) {
    if (value == null || !value.isA<JSObject>()) return null;
    return value as JSObject;
  }

  static String _readString(JSObject? source, String property) {
    if (source == null) return '';
    final value = source[property]?.dartify();
    return value?.toString() ?? '';
  }
}
