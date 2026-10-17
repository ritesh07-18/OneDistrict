// Razorpay checkout facade.
//
// Mirrors the conditional-import pattern used by `core/services/web_notification.dart`
// so neither platform leaks into the wrong build:
//  * mobile/desktop -> the native Razorpay sheet (`razorpay_flutter` plugin)
//  * web            -> Razorpay Standard Checkout (checkout.js) in the browser
//
// Why this exists: `razorpay_flutter` only implements Android/iOS platform
// channels. On the web its `open()` never reaches a browser — the failure
// happens inside an `async void` where the caller's `try/catch` cannot see it —
// so the Place Order button just spun forever instead of opening payment.
export 'package:onedistrict/core/services/razorpay_checkout_io.dart'
    if (dart.library.js_interop)
        'package:onedistrict/core/services/razorpay_checkout_web.dart'
    show RazorpayCheckout;
