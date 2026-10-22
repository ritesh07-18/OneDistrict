import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/services/device_location_service.dart';
import 'package:onedistrict/features/location/services/mapbox_geocoding_service.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/core/services/razorpay_checkout.dart';
import 'package:onedistrict/features/events/services/razorpay_service.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

class CheckoutScreen extends StatefulWidget {
  final GroceryStore store;
  const CheckoutScreen({super.key, required this.store});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  final String _orderType = 'normal';
  String _payment = 'online';
  bool _processing = false;
  bool _success = false;
  bool _locating = false;
  String? _orderId;
  String? _orderNo;
  double _finalTotal = 0;
  double? _lat;
  double? _lng;
  Map<String, dynamic>? _deliveryCheck;
  double _lastCheckedSubtotal = -1;

  PromoValidation? _promo;
  bool _couponBusy = false;
  String _couponError = '';
  bool _specialDiscount = false;
  bool _codEnabled = true;

  String _lastOrderId = '';
  String _lastPaymentId = '';
  String _lastSignature = '';

  @override
  void initState() {
    super.initState();
    _prefill();
    _loadCheckoutConfig();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _autoDetectLocation();
      await _refreshDeliveryCheck();
    });
  }

  /// Reads the public checkout settings so the COD option can be hidden when
  /// the admin has disabled cash on delivery.
  Future<void> _loadCheckoutConfig() async {
    final cfg = await GroceryService.fetchCheckoutConfig();
    if (!mounted) return;
    final codEnabled = cfg['cod_enabled'] != false;
    setState(() {
      _codEnabled = codEnabled;
      if (!codEnabled && _payment == 'cod') _payment = 'online';
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _instructionsCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  /// Pre-fills the customer name and phone from the signed-in account (profile
  /// name first, then auth metadata / phone). The values land in the text
  /// controllers so they render in the fields immediately.
  Future<void> _prefill() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final meta = user.userMetadata ?? {};
    String name = meta['name']?.toString() ?? '';
    String phone = meta['phone']?.toString() ?? user.phone ?? '';
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('name, phone')
          .eq('id', user.id)
          .maybeSingle();
      final pName = data?['name']?.toString().trim() ?? '';
      if (pName.isNotEmpty) name = pName;
      final pPhone = data?['phone']?.toString().trim() ?? '';
      if (pPhone.isNotEmpty) phone = pPhone;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _nameCtrl.text = name;
      _phoneCtrl.text = phone;
    });
  }

  /// Auto-detects the delivery location so the customer doesn't have to open
  /// the map manually: prefers a location already chosen at the home top bar,
  /// otherwise falls back to the device's current GPS position. The address is
  /// reverse-geocoded and the delivery-area check re-runs.
  Future<void> _autoDetectLocation() async {
    if (_locationChosen) return;
    setState(() => _locating = true);

    double? lat;
    double? lng;
    String address = '';

    final existing = context.read<UserLocationProvider>().location;
    if (existing != null) {
      lat = existing.latitude;
      lng = existing.longitude;
      address = existing.address.trim();
    } else {
      final result = await DeviceLocationService.getCurrent();
      if (result.ok) {
        lat = result.position!.latitude;
        lng = result.position!.longitude;
      }
    }

    if (lat != null && lng != null && address.isEmpty) {
      final resolved = await MapboxGeocodingService.reverse(lat, lng);
      if (resolved != null && resolved.trim().isNotEmpty) {
        address = resolved.trim();
      }
    }

    if (!mounted) return;
    if (lat != null && lng != null) {
      setState(() {
        _locating = false;
        _lat = lat;
        _lng = lng;
        _addressCtrl.text = address.isNotEmpty
            ? address
            : '${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}';
      });
      await _refreshDeliveryCheck();
    } else {
      setState(() => _locating = false);
    }
  }

  double get _subtotal => context.read<GroceryCartProvider>().subtotal;

  /// Pre-discount cart value (printed MRP) — the number shown as "Item total".
  /// The minimum-order rule is checked against this, not the discounted value.
  double get _mrpSubtotal => context.read<GroceryCartProvider>().mrpTotal;

  double get _minOrder {
    final fromCheck = (_deliveryCheck?['min_order_value'] as num?)?.toDouble();
    if (fromCheck != null && fromCheck > 0) return fromCheck;
    return widget.store.minimumOrderValue;
  }

  bool get _belowMin => _minOrder > 0 && _mrpSubtotal < _minOrder;

  /// How much more (pre-discount) the customer must add to reach the minimum.
  double get _minShortfall {
    final gap = _minOrder - _mrpSubtotal;
    return gap < 0 ? 0 : gap;
  }

  bool get _outOfRange => _deliveryCheck?['serviceable'] == false;

  /// Delivery location is required and can only be chosen on the map.
  bool get _locationChosen => _lat != null && _lng != null;

  /// Distance (km) between the store and the chosen delivery point, when known.
  double? get _distanceKm =>
      (_deliveryCheck?['distance_km'] as num?)?.toDouble();

  /// Distance-based delivery fee from the backend, or null until a delivery
  /// location has been chosen on the map.
  double? get _deliveryFee {
    if (_deliveryCheck?['serviceable'] != true) return null;
    return (_deliveryCheck?['delivery_charge'] as num?)?.toDouble();
  }

  double get _delivery => _deliveryFee ?? 0;

  double get _productDiscount => _promo?.productDiscount ?? 0;

  double get _deliveryDiscount => _promo?.deliveryDiscount ?? 0;

  /// GST already included in the merchandise subtotal (prices are inclusive).
  double get _taxIncluded => context
      .read<GroceryCartProvider>()
      .items
      .fold<double>(0, (sum, item) => sum + item.taxAmount);

  double get _total {
    final t = _subtotal - _productDiscount + (_delivery - _deliveryDiscount);
    return t < 0 ? 0 : t;
  }

  /// Total using the printed (MRP) prices — what the customer sees before
  /// applying the OneDistrict discount.
  double get _realTotal {
    final t = _mrpSubtotal - _productDiscount + (_delivery - _deliveryDiscount);
    return t < 0 ? 0 : t;
  }

  /// Whether the OneDistrict discount is currently surfaced. By default the
  /// customer sees real (MRP) prices; the discounted figures only appear once
  /// the coupon is applied.
  bool get _discountApplied =>
      _specialDiscount && context.read<GroceryCartProvider>().oneDistrictDiscount > 0;

  /// The total to show in the summary and on the Place Order button.
  double get _displayTotal => _discountApplied ? _total : _realTotal;

  /// Ask the backend whether the store delivers to the chosen point and, if
  /// so, what it charges (promo delivery rules layered on the store base).
  /// Mirrors the enforcement inside `grocery_place_order`.
  Future<void> _refreshDeliveryCheck() async {
    // The fee depends on the delivery point, so only compute it once the
    // customer has picked a location on the map.
    if (!_locationChosen) {
      if (mounted) setState(() => _deliveryCheck = null);
      return;
    }
    final subtotal = _subtotal;
    _lastCheckedSubtotal = subtotal;
    final itemCount = context.read<GroceryCartProvider>().items.length;
    try {
      final res = await PromoService.computeDelivery(
        storeId: widget.store.id,
        latitude: _lat,
        longitude: _lng,
        subtotal: subtotal,
        itemCount: itemCount,
      );
      if (!mounted) return;
      setState(() => _deliveryCheck = res);
    } catch (_) {
      // Non-fatal: checkout still re-validates server-side on place order.
    }
    if (_couponCtrl.text.trim().isNotEmpty || _promo != null) {
      await _applyCoupon(silent: true);
    }
  }

  /// Validate the coupon server-side. `silent` re-runs it after the cart or
  /// delivery changed without spamming the field with messages.
  Future<void> _applyCoupon({bool silent = false}) async {
    final code = _couponCtrl.text.trim();
    if (code.isEmpty) {
      setState(() {
        _promo = null;
        _couponError = '';
      });
      return;
    }
    final cart = context.read<GroceryCartProvider>();
    if (cart.items.isEmpty) {
      setState(() => _couponError = 'Cart is empty');
      return;
    }
    setState(() {
      _couponBusy = true;
      if (!silent) _couponError = '';
    });
    try {
      final res = await PromoService.validateCoupon(
        storeId: widget.store.id,
        latitude: _lat,
        longitude: _lng,
        items: cart.items.map((e) => e.toRpc()).toList(),
        couponCode: code,
      );
      if (!mounted) return;
      setState(() {
        _couponBusy = false;
        if (res.valid) {
          _promo = res;
          _couponError = '';
        } else {
          _promo = null;
          _couponError = res.reason.isEmpty ? 'COUPON_INVALID' : res.reason;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _couponBusy = false;
        _promo = null;
        if (!silent) _couponError = userErrorMessage(e);
      });
    }
  }

  void _removeCoupon() {
    _couponCtrl.clear();
    setState(() {
      _promo = null;
      _couponError = '';
    });
  }

  Future<void> _placeOrder() async {
    if (!_formKey.currentState!.validate()) return;
    final cart = context.read<GroceryCartProvider>();
    if (cart.items.isEmpty) {
      _showError('Cart is empty');
      return;
    }
    if (!_locationChosen) {
      final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
      _showError(tr('od_location_required'));
      return;
    }
    if (_belowMin) {
      final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
      _showError('${tr('od_add_more_items')} '
          '${tr('od_add_more_to_min').replaceAll('{amount}', '\u20B9${_minShortfall.toStringAsFixed(0)}')}');
      return;
    }
    setState(() => _processing = true);
    try {
      // Pre-flight the delivery area so an out-of-range address fails with a
      // clear message before anything is charged. The server re-checks.
      final check = await GroceryService.checkDelivery(
        storeId: widget.store.id,
        latitude: _lat,
        longitude: _lng,
        subtotal: cart.subtotal,
        itemCount: cart.items.length,
      );
      if (!mounted) return;
      _deliveryCheck = check;
      if (check['serviceable'] == false) {
        throw GroceryException(
            check['reason']?.toString() ?? 'OUTSIDE_SERVICE_AREA');
      }
      final checkMin = (check['min_order_value'] as num?)?.toDouble() ?? 0;
      if (checkMin > 0 && cart.mrpTotal < checkMin) {
        throw GroceryException('MINIMUM_ORDER_NOT_MET');
      }
      final res = await GroceryService.placeOrder(
        storeId: widget.store.id,
        orderType: _orderType,
        customerName: _nameCtrl.text.trim(),
        customerPhone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        lat: _lat,
        lng: _lng,
        instructions: _instructionsCtrl.text.trim(),
        paymentMethod: _payment,
        items: cart.items,
        couponCode: _promo?.code ?? '',
        specialDiscount: _discountApplied,
      );
      if (!mounted) return;
      _orderId = res['order_id']?.toString() ?? '';
      _orderNo = res['order_no']?.toString() ?? '';
      _finalTotal = (res['total'] is num ? (res['total'] as num).toDouble() : _total);

      if (_payment == 'online') {
        await _startRazorpay();
        return;
      }

      cart.clear();
      setState(() => _processing = false);
      _goToTracking();
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showGroceryError(e);
    }
  }

  Future<void> _pickDeliveryLocation() async {
    final picked = await Navigator.push<PickedLocation>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialCenter:
              (_lat != null && _lng != null) ? LatLng(_lat!, _lng!) : null,
          initialAddress: _addressCtrl.text.trim(),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final addr = picked.address.trim().isNotEmpty
        ? picked.address.trim()
        : '${picked.latitude.toStringAsFixed(5)}, ${picked.longitude.toStringAsFixed(5)}';
    setState(() {
      _lat = picked.latitude;
      _lng = picked.longitude;
      _addressCtrl.text = addr;
    });
    _refreshDeliveryCheck();
  }

  Future<void> _startRazorpay() async {
    if (_orderId == null || _orderId!.isEmpty || !RazorpayService.isConfigured) {
      if (mounted) setState(() => _processing = false);
      _showError('Payment could not start. Order placed — you can pay from My Orders.');
      return;
    }
    try {
      final data = await RazorpayService.createGroceryOrder(orderId: _orderId!);
      final options = RazorpayService.checkoutOptions(
        orderId: data['order_id'].toString(),
        amountPaise: (data['amount_paise'] as num).toInt(),
        currency: data['currency']?.toString() ?? 'INR',
        eventName: widget.store.name,
        bookingNo: _orderNo ?? '',
        contact: _phoneCtrl.text.trim(),
      );
      // Returns as soon as the payment sheet/modal is open — the success and
      // error callbacks below decide what happens next. Every path resets
      // `_processing`, so the button can never spin forever.
      await RazorpayCheckout.open(
        options: options,
        onSuccess: _handlePaymentSuccess,
        onError: _handlePaymentError,
      );
      if (mounted) setState(() => _processing = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showError('Payment could not start. Order placed (ID: ${_orderNo ?? ""}). You can pay later from My Orders.');
    }
  }

  Future<void> _handlePaymentSuccess(
      String orderId, String paymentId, String signature) async {
    if (!mounted) return;
    _lastOrderId = orderId;
    _lastPaymentId = paymentId;
    _lastSignature = signature;
    try {
      await RazorpayService.verifyGroceryAndConfirm(
        orderId: _lastOrderId,
        paymentId: _lastPaymentId,
        signature: _lastSignature,
      );
      if (!mounted) return;
      context.read<GroceryCartProvider>().clear();
      setState(() => _processing = false);
      _goToTracking();
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: const Text('Payment received but confirmation pending. Tap to verify again.'),
          action: SnackBarAction(label: 'VERIFY', onPressed: _verifyLast),
        ),
      );
    }
  }

  void _handlePaymentError(int? code, String message) {
    if (!mounted) return;
    setState(() => _processing = false);
    _showError(
      code == 2
          ? 'Payment cancelled. Order placed — you can pay later from My Orders.'
          : 'Payment failed. Order placed — you can pay later from My Orders.',
    );
  }

  Future<void> _verifyLast() async {
    if (_lastOrderId.isEmpty) return;
    setState(() => _processing = true);
    try {
      await RazorpayService.verifyGroceryAndConfirm(
        orderId: _lastOrderId,
        paymentId: _lastPaymentId,
        signature: _lastSignature,
      );
      if (!mounted) return;
      context.read<GroceryCartProvider>().clear();
      setState(() => _processing = false);
      _goToTracking();
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(duration: const Duration(seconds: 3), 
          content: const Text('Verification pending. Check My Orders later.'),
          action: SnackBarAction(label: 'RETRY', onPressed: _verifyLast),
        ),
      );
    }
  }

  /// Once the order is confirmed, send the customer straight to the live
  /// tracking page instead of parking them on a static success screen. Falls
  /// back to the success screen only when the order id is unusable.
  void _goToTracking() {
    final orderId = int.tryParse(_orderId ?? '') ?? 0;
    if (orderId <= 0) {
      setState(() {
        _processing = false;
        _success = true;
      });
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        settings: RouteSettings(name: OdRoutes.orderDetail(_orderId!)),
        builder: (_) => OrderTrackingScreen(orderId: orderId),
      ),
      (route) => route.isFirst,
    );
  }

  void _showGroceryError(Object e) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    String msg = tr('error_generic');
    if (e is GroceryException) {
      final key = GroceryService.errorKeyFor(e.code);
      if (key != null) msg = tr(key);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(msg, style: const TextStyle(color: Colors.white)), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(msg, style: const TextStyle(color: Colors.white)), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(_success ? tr('order_placed') : tr('checkout')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: !_success,
      ),
      body: _success ? _buildSuccess(context) : _buildForm(context, tr),
    );
  }

  Widget _buildForm(BuildContext context, String Function(String) tr) {
    final subtotal = context.watch<GroceryCartProvider>().subtotal;
    if (subtotal != _lastCheckedSubtotal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshDeliveryCheck();
      });
    }
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(tr('cart_items'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  ..._buildCartItems(context, tr),
                  if (_deliveryCheck != null) ...[
                    const SizedBox(height: 14),
                    _DeliveryAreaBanner(
                      tr: tr,
                      outOfRange: _outOfRange,
                      distanceKm: _distanceKm,
                      deliveryCharge: _delivery,
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(tr('delivery_details'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  _DeliveryNote(text: tr('od_delivery_note')),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: _inputDecoration(tr('full_name'), Icons.person),
                    validator: (v) => (v == null || v.trim().isEmpty) ? tr('od_field_required') : null,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _phoneCtrl,
                    decoration: _inputDecoration(tr('contact_phone'), Icons.phone),
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      final p = v?.trim() ?? '';
                      if (p.isEmpty) return tr('od_field_required');
                      if (p.replaceAll(RegExp(r'[^0-9]'), '').length < 10) return tr('od_invalid_phone');
                      return null;
                    },
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _addressCtrl,
                    readOnly: true,
                    onTap: _pickDeliveryLocation,
                    decoration: _inputDecoration(tr('delivery_address'), Icons.location_on)
                        .copyWith(
                      hintText: tr('od_pick_location_hint'),
                      helperText: _locating ? tr('getting_address') : tr('od_location_map_only'),
                      helperStyle: const TextStyle(fontSize: 11.5),
                      suffixIcon: _locating
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : const Icon(Icons.edit_location_alt_outlined,
                              size: 20, color: Color(0xFF2563EB)),
                    ),
                    maxLines: 2,
                    validator: (v) => (v == null || v.trim().isEmpty) ? tr('od_location_required') : null,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _pickDeliveryLocation,
                      icon: const Icon(Icons.pin_drop_outlined, size: 18),
                      label: Text(
                        _lat == null ? tr('pick_on_map') : tr('change_location_on_map'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(color: Color(0xFF2563EB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  if (_lat != null && _lng != null) ...[
                    const SizedBox(height: 10),
                    LocationMapPreview(
                      latitude: _lat!,
                      longitude: _lng!,
                      height: 140,
                      onTap: _pickDeliveryLocation,
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _landmarkCtrl,
                    decoration: _inputDecoration(tr('od_landmark'), Icons.place_outlined),
                    validator: (v) => (v == null || v.trim().isEmpty) ? tr('od_field_required') : null,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _instructionsCtrl,
                    decoration: _inputDecoration(tr('od_delivery_instructions'), Icons.notes),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  _buildOrderSummary(tr),
                  const SizedBox(height: 20),
                  Text(tr('payment_method'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  _PaymentOption(
                    title: 'UPI',
                    subtitle: 'Google Pay / PhonePe / Paytm \u00b7 Cards',
                    icon: Icons.qr_code,
                    selected: _payment == 'online',
                    onTap: () => setState(() => _payment = 'online'),
                  ),
                  if (_codEnabled) ...[
                    const SizedBox(height: 10),
                    _PaymentOption(
                      title: tr('cash_on_delivery'),
                      subtitle: tr('od_cod_subtitle'),
                      icon: Icons.payments_outlined,
                      selected: _payment == 'cod',
                      onTap: () => setState(() => _payment = 'cod'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    _payment == 'cod'
                        ? tr('od_cod_note')
                        : tr('od_online_payment_note'),
                    style: TextStyle(fontSize: 12, color: Colors.amber.shade800),
                  ),
                ],
              ),
            ),
          ),
        ),
        _buildTotalBar(context, tr),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF2563EB), size: 20),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  List<Widget> _buildCartItems(BuildContext context, String Function(String) tr) {
    final cart = context.watch<GroceryCartProvider>();
    if (cart.items.isEmpty) {
      return [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.shopping_cart_outlined, color: Colors.grey),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('cart_empty'), style: const TextStyle(color: Colors.grey))),
            ],
          ),
        ),
      ];
    }
    return [
      for (final item in cart.items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _CartItemTile(item: item, showDiscount: _discountApplied),
        ),
      if (!cart.isEmpty)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => cart.clear(),
            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
            label: Text(tr('od_clear_cart')),
          ),
        ),
    ];
  }

  Widget _buildSpecialDiscountCard(String Function(String) tr, double odDiscount) {
    if (odDiscount <= 0) return const SizedBox.shrink();
    final applied = _specialDiscount;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A).withValues(alpha: applied ? 0.12 : 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: applied ? 0.6 : 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_offer, size: 18, color: Color(0xFF16A34A)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('od_special_discount'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF16A34A))),
                const SizedBox(height: 2),
                Text(
                  applied ? tr('promo_coupon_applied') : '\u20B9${odDiscount.toStringAsFixed(0)} ${tr('od_off')}',
                  style: TextStyle(fontSize: 12, color: Colors.green.shade800),
                ),
              ],
            ),
          ),
          applied
              ? TextButton(
                  onPressed: () => setState(() => _specialDiscount = false),
                  child: Text(tr('promo_remove')),
                )
              : SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () => setState(() => _specialDiscount = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(tr('promo_apply')),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildCouponSection(String Function(String) tr) {
    final applied = _promo;
    if (applied != null) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF16A34A).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.local_offer, size: 18, color: Color(0xFF16A34A)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${applied.code} · ${tr('promo_coupon_applied')}',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF16A34A)),
              ),
            ),
            TextButton(
              onPressed: _couponBusy ? null : _removeCoupon,
              child: Text(tr('promo_remove')),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponCtrl,
                  textCapitalization: TextCapitalization.characters,
                  enabled: !_couponBusy,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: tr('promo_coupon_hint'),
                    prefixIcon: const Icon(Icons.local_offer_outlined, size: 18),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                  ),
                  onSubmitted: (_) => _applyCoupon(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: _couponBusy ? null : _applyCoupon,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _couponBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : Text(tr('promo_apply')),
                ),
              ),
            ],
          ),
          if (_couponError.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              PromoService.errorKeyFor(_couponError) == null
                  ? _couponError
                  : tr(PromoService.errorKeyFor(_couponError)!),
              style: const TextStyle(fontSize: 12, color: Color(0xFFEF4444)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderSummary(String Function(String) tr) {
    final cart = context.watch<GroceryCartProvider>();
    final mrpTotal = cart.mrpTotal;
    final subtotal = cart.subtotal;
    final odDiscount = cart.oneDistrictDiscount;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('order_summary'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _buildSpecialDiscountCard(tr, odDiscount),
          _buildCouponSection(tr),
          if (_belowMin) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade700.withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: Colors.amber.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${tr('od_add_more_items')}\n'
                      '${tr('od_add_more_to_min').replaceAll('{amount}', '\u20B9${_minShortfall.toStringAsFixed(0)}')}',
                      style: TextStyle(fontSize: 12.5, color: Colors.amber.shade900),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('od_item_total'), style: const TextStyle(fontSize: 14)),
              Text('\u20B9${(_discountApplied ? subtotal : mrpTotal).toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
          if (_discountApplied) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tr('od_special_discount'), style: const TextStyle(fontSize: 14, color: Color(0xFF16A34A))),
                Text('-\u20B9${odDiscount.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF16A34A))),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _distanceKm != null
                      ? tr('od_delivery_km').replaceAll('{km}', _distanceKm!.toStringAsFixed(1))
                      : tr('delivery'),
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              Text(
                _deliveryFee != null
                    ? '\u20B9${_delivery.toStringAsFixed(0)}'
                    : (_outOfRange ? '\u2014' : tr('od_select_location_fee')),
                style: TextStyle(
                  fontSize: _deliveryFee != null ? 14 : 12,
                  fontWeight: FontWeight.w600,
                  color: _deliveryFee != null ? null : Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              tr('od_delivery_fee_by_distance'),
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ),
          if (_productDiscount > 0) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tr('promo_product_discount'), style: const TextStyle(fontSize: 14, color: Color(0xFF16A34A))),
                Text('-\u20B9${_productDiscount.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF16A34A))),
              ],
            ),
          ],
          if (_deliveryDiscount > 0) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tr('promo_delivery_discount'), style: const TextStyle(fontSize: 14, color: Color(0xFF16A34A))),
                Text('-\u20B9${_deliveryDiscount.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF16A34A))),
              ],
            ),
          ],
          if (_taxIncluded > 0) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(tr('od_incl_gst'), style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
                Text('\u20B9${_taxIncluded.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
              ],
            ),
          ],
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('total'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Text('\u20B9${_displayTotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTotalBar(BuildContext context, String Function(String) tr) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black12, offset: Offset(0, -2))],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: (_processing || _belowMin || !_locationChosen || _outOfRange)
              ? null
              : _placeOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: _processing
              ? const OneDistrictThreeDotLoader(
                  color: Colors.white, dotSize: 6, spacing: 4)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                      '${tr('place_order')} \u00b7 \u20B9${_displayTotal.toStringAsFixed(0)}',
                      maxLines: 1,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
        ),
      ),
    );
  }

  Widget _buildSuccess(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final orderId = _orderId ?? '';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
              child: const Icon(Icons.check, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 24),
            Text(tr('order_placed'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(widget.store.name, style: const TextStyle(color: Colors.grey, fontSize: 15)),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('order_id'), style: const TextStyle(fontSize: 13)),
                      Text(_orderNo?.isNotEmpty == true ? _orderNo! : '#$orderId',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('total'), style: const TextStyle(fontSize: 13)),
                      Text('\u20B9${_finalTotal.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(tr('od_order_received_note'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      settings: RouteSettings(name: OdRoutes.orderDetail(orderId)),
                      builder: (_) => OrderTrackingScreen(orderId: int.tryParse(orderId) ?? 0),
                    ),
                    (route) => route.isFirst,
                  );
                },
                icon: const Icon(Icons.route),
                label: Text(tr('od_track_order')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF2563EB),
                  side: const BorderSide(color: Color(0xFF2563EB)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(tr('continue_shopping'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryAreaBanner extends StatelessWidget {
  final String Function(String) tr;
  final bool outOfRange;
  final num? distanceKm;
  final double deliveryCharge;
  const _DeliveryAreaBanner({
    required this.tr,
    required this.outOfRange,
    required this.distanceKm,
    required this.deliveryCharge,
  });

  @override
  Widget build(BuildContext context) {
    final color = outOfRange ? const Color(0xFFEF4444) : const Color(0xFF16A34A);
    final icon = outOfRange ? Icons.location_off : Icons.check_circle;
    final message = outOfRange
        ? tr('od_outside_service_area')
        : distanceKm != null
            ? tr('od_delivery_available_km_fee')
                .replaceAll('{km}', distanceKm!.toStringAsFixed(1))
                .replaceAll('{fee}', deliveryCharge.toStringAsFixed(0))
            : tr('od_delivery_available_here');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryNote extends StatelessWidget {
  final String text;
  const _DeliveryNote({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.delivery_dining, size: 20, color: Color(0xFF2563EB)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _PaymentOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF2563EB) : Colors.grey.shade200,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [BoxShadow(blurRadius: 8, color: const Color(0xFF2563EB).withValues(alpha: 0.2), offset: const Offset(0, 2))]
              : const [BoxShadow(blurRadius: 4, color: Colors.black12, offset: Offset(0, 1))],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF2563EB).withValues(alpha: 0.1) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: selected ? const Color(0xFF2563EB) : Colors.grey, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? const Color(0xFF2563EB) : Colors.grey,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  final CartItem item;
  final bool showDiscount;
  const _CartItemTile({required this.item, required this.showDiscount});

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    final cart = context.watch<GroceryCartProvider>();
    final product = item.product;
    final imageUrl = product.imageUrl;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black12, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 56,
              height: 56,
              child: imageUrl.isNotEmpty
                  ? ListingNetworkImage(
                      imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                      reqWidth: 120,
                      reqHeight: 120,
                      placeholderIcon: productFallbackIcon(product.name),
                      errorIcon: productFallbackIcon(product.name),
                      iconSize: 24,
                      fit: BoxFit.cover,
                    )
                  : _thumbFallback(product.name),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ExpandableProductName(name: product.name),
                const SizedBox(height: 3),
                GroceryPrice(
                  price: showDiscount ? product.price : item.mrpUnit,
                  mrp: showDiscount ? product.mrp : 0,
                  unit: product.unit,
                  priceSize: 12.5,
                  priceWeight: FontWeight.w600,
                  showUnit: true,
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _QtyButton(
                      icon: Icons.remove,
                      onTap: () => cart.decrement(product),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('${item.qty}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    ),
                    _QtyButton(
                      icon: Icons.add,
                      onTap: () => cart.add(product),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '= \u20B9${(showDiscount ? item.lineTotal : item.mrpLineTotal).toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: () {
              cart.remove(product);
            },
            icon: Icon(
              Icons.delete_outline,
              size: 20,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.redAccent
                  : const Color(0xFFEF4444),
            ),
            tooltip: tr('od_remove'),
          ),
        ],
      ),
    );
  }

  Widget _thumbFallback(String productName) {
    return Container(
      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
      child: Icon(
        productFallbackIcon(productName),
        color: const Color(0xFF2563EB),
        size: 26,
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _QtyButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF2563EB)),
      ),
    );
  }
}

class _ExpandableProductName extends StatelessWidget {
  final String name;
  const _ExpandableProductName({required this.name});

  bool _isTruncated(BuildContext context, double maxWidth) {
    final style = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: Theme.of(context).colorScheme.onSurface,
    );
    final tp = TextPainter(
      text: TextSpan(text: name, style: style),
      maxLines: 2,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    return tp.didExceedMaxLines;
  }

  void _showFullName(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 12, 20),
        content: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.4),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close),
              tooltip: 'Close',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final truncated = _isTruncated(context, constraints.maxWidth);
        return InkWell(
          onTap: truncated ? () => _showFullName(context) : null,
          borderRadius: BorderRadius.circular(6),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              if (truncated) ...[
                const SizedBox(width: 4),
                const Icon(Icons.unfold_more, size: 16, color: Color(0xFF2563EB)),
              ],
            ],
          ),
        );
      },
    );
  }
}