import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/location/models/picked_location.dart';
import 'package:onedistrict/features/location/screens/location_picker_screen.dart';
import 'package:onedistrict/features/location/widgets/location_map_preview.dart';
import 'package:onedistrict/features/grocery/services/grocery_service.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/utils/error_message.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/events/services/razorpay_service.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/widgets/grocery_price_text.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/grocery/screens/order_tracking_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';
import 'package:onedistrict/features/promotions/services/promo_service.dart';

/// OneDistrict checkout palette — matches the approved reference design.
const Color _kPrimary = Color(0xFF0866F5);
const Color _kHeading = Color(0xFF0B1B33);
const Color _kSub = Color(0xFF6B7280);
const Color _kBorder = Color(0xFFE7EAEF);
const Color _kGreen = Color(0xFF16A34A);
const Color _kRed = Color(0xFFEF4444);
const Color _kInfoBg = Color(0xFFEFF5FF);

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
  final _houseCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  final String _orderType = 'normal';
  String _payment = 'online';
  bool _processing = false;
  bool _success = false;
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

  Razorpay? _razorpay;
  String _lastOrderId = '';
  String _lastPaymentId = '';
  String _lastSignature = '';

  @override
  void initState() {
    super.initState();
    if (RazorpayService.isConfigured) {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    }
    for (final c in [_nameCtrl, _phoneCtrl, _houseCtrl, _streetCtrl]) {
      c.addListener(_onFieldChanged);
    }
    _prefill();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshDeliveryCheck());
  }

  @override
  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _houseCtrl.dispose();
    _streetCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _prefill() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final meta = user.userMetadata ?? {};
    String name = meta['name']?.toString() ?? '';
    String phone = meta['phone']?.toString() ?? user.phone ?? '';
    try {
      final data = await Supabase.instance.client
          .from('profiles')
          .select('name')
          .eq('id', user.id)
          .maybeSingle();
      final pName = data?['name']?.toString().trim() ?? '';
      if (pName.isNotEmpty) name = pName;
    } catch (_) {}
    if (mounted) {
      setState(() {
        if (name.isNotEmpty) _nameCtrl.text = name;
        if (phone.isNotEmpty) _phoneCtrl.text = phone;
      });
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

  /// Total coupon-driven discount (product + delivery) actually subtracted.
  double get _couponDiscount => _productDiscount + _deliveryDiscount;

  /// GST already included in the merchandise subtotal (prices are inclusive).
  double get _taxIncluded => context
      .read<GroceryCartProvider>()
      .items
      .fold<double>(0, (sum, item) => sum + item.taxAmount);

  double get _total {
    final t = _subtotal - _productDiscount + (_delivery - _deliveryDiscount);
    return t < 0 ? 0 : t;
  }

  /// All required address fields are filled (map pin + the typed fields).
  bool get _addressComplete =>
      _nameCtrl.text.trim().isNotEmpty &&
      _phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '').length >= 10 &&
      _houseCtrl.text.trim().isNotEmpty &&
      _streetCtrl.text.trim().isNotEmpty;

  /// The delivery fee has been resolved by the backend for the chosen point.
  bool get _deliveryReady =>
      _locationChosen && !_outOfRange && _deliveryFee != null;

  /// The selected payment method can be started.
  bool get _paymentReady => _payment == 'cod' || RazorpayService.isConfigured;

  bool get _canPlaceOrder =>
      !_processing &&
      !_belowMin &&
      _addressComplete &&
      _deliveryReady &&
      _paymentReady;

  /// Full delivery address handed to the backend: house + street + map address.
  String get _fullAddress => [
        _houseCtrl.text.trim(),
        _streetCtrl.text.trim(),
        _addressCtrl.text.trim(),
      ].where((e) => e.isNotEmpty).join(', ');

  /// Ask the backend whether the store delivers to the chosen point and, if
  /// so, what it charges (promo delivery rules layered on the store base).
  /// Mirrors the enforcement inside `grocery_place_order`.
  Future<void> _refreshDeliveryCheck() async {
    // The fee depends on the delivery point, so only compute it once the
    // customer has picked a location on the map.
    final subtotal = _subtotal;
    _lastCheckedSubtotal = subtotal;
    if (!_locationChosen) {
      if (_deliveryCheck != null && mounted) {
        setState(() => _deliveryCheck = null);
      }
      return;
    }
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
    if (_processing) return;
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
        address: _fullAddress,
        landmark: _landmarkCtrl.text.trim(),
        lat: _lat,
        lng: _lng,
        instructions: '',
        paymentMethod: _payment,
        items: cart.items,
        couponCode: _promo?.code ?? '',
      );
      if (!mounted) return;
      _orderId = res['order_id']?.toString() ?? '';
      _orderNo = res['order_no']?.toString() ?? '';
      _finalTotal =
          (res['total'] is num ? (res['total'] as num).toDouble() : _total);

      if (_payment == 'online') {
        await _startRazorpay();
        return;
      }

      cart.clear();
      setState(() {
        _processing = false;
        _success = true;
      });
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
    if (_razorpay == null || _orderId == null || _orderId!.isEmpty) {
      setState(() => _processing = false);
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
      _razorpay!.open(options);
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      _showError('Payment could not start. Order placed (ID: ${_orderNo ?? ""}). You can pay later from My Orders.');
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse? response) async {
    if (!mounted || response == null) return;
    _lastOrderId = response.orderId ?? '';
    _lastPaymentId = response.paymentId ?? '';
    _lastSignature = response.signature ?? '';
    try {
      await RazorpayService.verifyGroceryAndConfirm(
        orderId: _lastOrderId,
        paymentId: _lastPaymentId,
        signature: _lastSignature,
      );
      if (!mounted) return;
      context.read<GroceryCartProvider>().clear();
      setState(() {
        _processing = false;
        _success = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: const Text('Payment received but confirmation pending. Tap to verify again.'),
          action: SnackBarAction(label: 'VERIFY', onPressed: _verifyLast),
        ),
      );
    }
  }

  Future<void> _handlePaymentError(PaymentFailureResponse? response) async {
    if (!mounted) return;
    setState(() => _processing = false);
    final code = response?.code;
    _showError(
      code == 2
          ? 'Payment cancelled. Order placed — you can pay later from My Orders.'
          : 'Payment failed. Order placed — you can pay later from My Orders.',
    );
  }

  void _handleExternalWallet(ExternalWalletResponse? response) {}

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
      setState(() {
        _processing = false;
        _success = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: const Text('Verification pending. Check My Orders later.'),
          action: SnackBarAction(label: 'RETRY', onPressed: _verifyLast),
        ),
      );
    }
  }

  void _showGroceryError(Object e) {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    String msg = tr('error_generic');
    if (e is GroceryException) {
      final key = GroceryService.errorKeyFor(e.code);
      if (key != null) msg = tr(key);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: _kRed,
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: _kRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.white,
      body: _success
          ? SafeArea(child: _buildSuccess(context))
          : Column(
              children: [
                _buildHeader(context, tr),
                Expanded(child: _buildForm(context, tr)),
              ],
            ),
      bottomNavigationBar:
          (!_success && !context.watch<GroceryCartProvider>().isEmpty)
              ? _buildStickyBar(context, tr)
              : null,
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, String Function(String) tr) {
    final addressDone = _locationChosen && _addressComplete;
    return Container(
      color: _kPrimary,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        tooltip: 'Back',
                      ),
                      Text(
                        tr('checkout'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _StepBadge(
                          number: 1,
                          label: tr('delivery'),
                          state:
                              addressDone ? _StepState.done : _StepState.active,
                        ),
                        Expanded(
                          child: Container(
                            height: 2,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            color: Colors.white.withValues(
                                alpha: addressDone ? 0.9 : 0.35),
                          ),
                        ),
                        _StepBadge(
                          number: 2,
                          label: tr('od_payment'),
                          state: addressDone
                              ? _StepState.active
                              : _StepState.idle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Form body ──────────────────────────────────────────────────────────
  Widget _buildForm(BuildContext context, String Function(String) tr) {
    final cart = context.watch<GroceryCartProvider>();
    final subtotal = cart.subtotal;
    if (subtotal != _lastCheckedSubtotal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshDeliveryCheck();
      });
    }
    if (cart.items.isEmpty) {
      return _buildEmptyCart(context, tr);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOrderSummary(context, tr, cart),
                const SizedBox(height: 16),
                _buildAddressSection(context, tr),
                const SizedBox(height: 16),
                _buildPaymentSection(context, tr),
                const SizedBox(height: 16),
                _buildCouponSection(context, tr),
                const SizedBox(height: 16),
                _buildPriceDetails(context, tr, cart),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCart(BuildContext context, String Function(String) tr) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _kInfoBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shopping_cart_outlined,
                  color: _kPrimary, size: 40),
            ),
            const SizedBox(height: 18),
            Text(tr('cart_empty'),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: _kHeading)),
            const SizedBox(height: 6),
            Text(tr('od_no_orders_note'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _kSub)),
            const SizedBox(height: 18),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: _kPrimary,
                side: const BorderSide(color: _kPrimary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(tr('continue_shopping')),
            ),
          ],
        ),
      ),
    );
  }

  // ── Order summary ──────────────────────────────────────────────────────
  Widget _buildOrderSummary(
      BuildContext context, String Function(String) tr, GroceryCartProvider cart) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tr('od_order_summary'),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _kHeading)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kInfoBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${cart.totalQty} ${tr('cart_items')}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _kPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Divider(height: 20, color: _kBorder),
          for (int i = 0; i < cart.items.length; i++) ...[
            _CartItemTile(item: cart.items[i]),
            if (i != cart.items.length - 1)
              const Divider(height: 18, color: _kBorder),
          ],
        ],
      ),
    );
  }

  // ── Delivery address ───────────────────────────────────────────────────
  Widget _buildAddressSection(BuildContext context, String Function(String) tr) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('od_delivery_address'),
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _kHeading)),
              ),
              TextButton.icon(
                onPressed: _pickDeliveryLocation,
                icon: const Icon(Icons.pin_drop_outlined, size: 18),
                label: Text(tr('choose_on_map')),
                style: TextButton.styleFrom(
                  foregroundColor: _kPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
          if (_locationChosen && _addressCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _kInfoBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on, size: 18, color: _kPrimary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_addressCtrl.text.trim(),
                        style: const TextStyle(fontSize: 12.5, color: _kHeading)),
                  ),
                ],
              ),
            ),
            if (_lat != null && _lng != null) ...[
              const SizedBox(height: 10),
              LocationMapPreview(
                latitude: _lat!,
                longitude: _lng!,
                height: 130,
                onTap: _pickDeliveryLocation,
              ),
            ],
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameCtrl,
            decoration: _inputDecoration(tr('full_name'), Icons.person_outline),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? tr('od_field_required')
                : null,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phoneCtrl,
            decoration: _inputDecoration(tr('contact_phone'), Icons.phone_outlined),
            keyboardType: TextInputType.phone,
            validator: (v) {
              final p = v?.trim() ?? '';
              if (p.isEmpty) return tr('od_field_required');
              if (p.replaceAll(RegExp(r'[^0-9]'), '').length < 10) {
                return tr('od_invalid_phone');
              }
              return null;
            },
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _houseCtrl,
            decoration:
                _inputDecoration(tr('od_house_flat'), Icons.home_outlined),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? tr('od_field_required')
                : null,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _streetCtrl,
            decoration:
                _inputDecoration(tr('od_street_area'), Icons.map_outlined),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? tr('od_field_required')
                : null,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _landmarkCtrl,
            decoration: _inputDecoration(tr('od_landmark'), Icons.place_outlined),
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 12),
          _InfoCard(
            icon: Icons.schedule,
            text: tr('od_delivery_note'),
          ),
          if (_deliveryCheck != null && _locationChosen) ...[
            const SizedBox(height: 10),
            _DeliveryAreaBanner(
              tr: tr,
              outOfRange: _outOfRange,
              distanceKm: _distanceKm,
              deliveryCharge: _delivery,
            ),
          ],
        ],
      ),
    );
  }

  // ── Payment method ─────────────────────────────────────────────────────
  Widget _buildPaymentSection(BuildContext context, String Function(String) tr) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('payment_method'),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: _kHeading)),
          const SizedBox(height: 12),
          _PaymentCard(
            title: tr('cash_on_delivery'),
            subtitle: tr('pay_when_delivered'),
            icon: Icons.payments_outlined,
            selected: _payment == 'cod',
            onTap: () => setState(() => _payment = 'cod'),
          ),
          const SizedBox(height: 10),
          _PaymentCard(
            title: 'UPI',
            subtitle: tr('od_upi_subtitle'),
            icon: Icons.qr_code_2,
            selected: _payment == 'online',
            onTap: () => setState(() => _payment = 'online'),
          ),
          if (_payment == 'online') ...[
            const SizedBox(height: 10),
            _InfoCard(
              icon: Icons.lock_outline,
              text: tr('od_online_payment_note'),
            ),
          ],
        ],
      ),
    );
  }

  // ── Offers & coupons ───────────────────────────────────────────────────
  Widget _buildCouponSection(BuildContext context, String Function(String) tr) {
    final applied = _promo;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_offer_outlined, size: 18, color: _kPrimary),
              const SizedBox(width: 8),
              Text(tr('od_offers_coupons'),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _kHeading)),
            ],
          ),
          const SizedBox(height: 12),
          if (applied != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _kGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kGreen.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, size: 18, color: _kGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${applied.code} · ${tr('promo_coupon_applied')}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _kGreen),
                    ),
                  ),
                  TextButton(
                    onPressed: _couponBusy ? null : _removeCoupon,
                    style: TextButton.styleFrom(foregroundColor: _kRed),
                    child: Text(tr('promo_remove')),
                  ),
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _couponCtrl,
                        textCapitalization: TextCapitalization.characters,
                        enabled: !_couponBusy,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: tr('promo_coupon_hint'),
                          hintStyle: const TextStyle(color: _kSub, fontSize: 14),
                          prefixIcon:
                              const Icon(Icons.local_offer_outlined, size: 18, color: _kSub),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _kBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _kPrimary),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: _kBorder),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 14),
                        ),
                        onSubmitted: (_) => _applyCoupon(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _couponBusy ? null : _applyCoupon,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kPrimary,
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
                            : Text(tr('promo_apply'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
                if (_couponError.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.error_outline, size: 15, color: _kRed),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          PromoService.errorKeyFor(_couponError) == null
                              ? _couponError
                              : tr(PromoService.errorKeyFor(_couponError)!),
                          style: const TextStyle(fontSize: 12, color: _kRed),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  // ── Price details ──────────────────────────────────────────────────────
  Widget _buildPriceDetails(
      BuildContext context, String Function(String) tr, GroceryCartProvider cart) {
    final mrpTotal = cart.mrpTotal;
    final odDiscount = cart.oneDistrictDiscount;
    final feePending = _deliveryFee == null;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('od_price_details'),
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: _kHeading)),
          const SizedBox(height: 14),
          _PriceRow(
            label: tr('od_item_total'),
            value: '\u20B9${mrpTotal.toStringAsFixed(0)}',
          ),
          if (odDiscount > 0) ...[
            const SizedBox(height: 10),
            _PriceRow(
              label: tr('od_onedistrict_discount'),
              value: '-\u20B9${odDiscount.toStringAsFixed(0)}',
              valueColor: _kGreen,
            ),
          ],
          if (_couponDiscount > 0) ...[
            const SizedBox(height: 10),
            _PriceRow(
              label: tr('od_coupon_discount'),
              value: '-\u20B9${_couponDiscount.toStringAsFixed(0)}',
              valueColor: _kGreen,
            ),
          ],
          const SizedBox(height: 10),
          _PriceRow(
            label: _distanceKm != null
                ? tr('od_delivery_km')
                    .replaceAll('{km}', _distanceKm!.toStringAsFixed(1))
                : tr('delivery'),
            value: _deliveryFee != null
                ? '\u20B9${_delivery.toStringAsFixed(0)}'
                : (_outOfRange ? '\u2014' : tr('od_select_location_fee')),
            valueColor: _deliveryFee != null ? null : _kSub,
            sub: _deliveryFee != null ? tr('od_delivery_fee_by_distance') : null,
            subColor: _outOfRange ? _kRed : null,
          ),
          if (_belowMin) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF0C36D)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      size: 18, color: Color(0xFFB45309)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${tr('od_add_more_items')} · '
                      '${tr('od_add_more_to_min').replaceAll('{amount}', '\u20B9${_minShortfall.toStringAsFixed(0)}')}',
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 26, color: _kBorder),
          Row(
            children: [
              Text(tr('total'),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _kHeading)),
              const Spacer(),
              Text('\u20B9${_total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _kHeading)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.info_outline, size: 14, color: _kSub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  feePending
                      ? tr('od_total_updates_note')
                      : '${tr('od_incl_gst')} \u00B7 \u20B9${_taxIncluded.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 11.5, color: _kSub),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Sticky bottom bar ──────────────────────────────────────────────────
  Widget _buildStickyBar(BuildContext context, String Function(String) tr) {
    final feePending = _deliveryFee == null;
    final canPlace = _canPlaceOrder;
    String? hint;
    if (!_addressComplete) {
      hint = tr('od_add_address_to_continue');
    } else if (!_deliveryReady) {
      hint = _outOfRange ? tr('od_outside_service_area') : tr('od_select_location_fee');
    } else if (_belowMin) {
      hint = tr('od_add_more_items');
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _kBorder)),
        boxShadow: [
          BoxShadow(blurRadius: 12, color: Color(0x14000000), offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        feePending ? tr('od_plus_delivery_fee') : tr('total'),
                        style: const TextStyle(fontSize: 12, color: _kSub),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        textBaseline: TextBaseline.alphabetic,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        children: [
                          Text('\u20B9${_total.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: _kHeading)),
                          if (feePending)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Text('+',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: _kSub)),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hint != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(hint,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                    fontSize: 11, color: _kSub)),
                          ),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: canPlace ? _placeOrder : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _kPrimary,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: const Color(0xFFB8CDF5),
                              disabledForegroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: _processing
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: OneDistrictThreeDotLoader(
                                        color: Colors.white))
                                : Text(tr('place_order'),
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _kSub, fontSize: 14),
      prefixIcon: Icon(icon, color: _kSub, size: 20),
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kPrimary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _kRed, width: 1.4),
      ),
      errorStyle: const TextStyle(fontSize: 11.5, color: _kRed),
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
              decoration: const BoxDecoration(
                  color: _kGreen, shape: BoxShape.circle),
              child: const Icon(Icons.check, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 24),
            Text(tr('order_placed'),
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold, color: _kHeading)),
            const SizedBox(height: 8),
            Text(widget.store.name,
                style: const TextStyle(color: _kSub, fontSize: 15)),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _kInfoBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('order_id'), style: const TextStyle(fontSize: 13)),
                      Text(_orderNo?.isNotEmpty == true ? _orderNo! : '#$orderId',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(tr('total'), style: const TextStyle(fontSize: 13)),
                      Text('\u20B9${_finalTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _kPrimary)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(tr('od_order_received_note'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: _kSub)),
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
                      builder: (_) =>
                          OrderTrackingScreen(orderId: int.tryParse(orderId) ?? 0),
                    ),
                    (route) => route.isFirst,
                  );
                },
                icon: const Icon(Icons.route),
                label: Text(tr('od_track_order')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kPrimary,
                  side: const BorderSide(color: _kPrimary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(tr('continue_shopping'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reusable pieces ────────────────────────────────────────────────────────

enum _StepState { done, active, idle }

class _StepBadge extends StatelessWidget {
  final int number;
  final String label;
  final _StepState state;
  const _StepBadge({required this.number, required this.label, required this.state});

  @override
  Widget build(BuildContext context) {
    final active = state == _StepState.active;
    final done = state == _StepState.done;
    final circleColor =
        (active || done) ? Colors.white : Colors.white.withValues(alpha: 0.35);
    final innerColor = (active || done) ? _kPrimary : Colors.white.withValues(alpha: 0.7);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(color: circleColor, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: done
              ? Icon(Icons.check, size: 13, color: innerColor)
              : Text('$number',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: innerColor)),
        ),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active || done ? FontWeight.w700 : FontWeight.w500,
            color: Colors.white.withValues(alpha: active || done ? 1 : 0.7),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kBorder),
      ),
      child: child,
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoCard({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _kInfoBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _kPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                  fontSize: 12.5, color: _kHeading, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final String? sub;
  final Color? subColor;
  const _PriceRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.sub,
    this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontSize: 14, color: _kSub)),
            ),
            const SizedBox(width: 12),
            Text(value,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? _kHeading)),
          ],
        ),
        if (sub != null) ...[
          const SizedBox(height: 2),
          Text(sub!,
              style: TextStyle(fontSize: 11, color: subColor ?? _kSub)),
        ],
      ],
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
    final color = outOfRange ? _kRed : _kGreen;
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

class _PaymentCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _PaymentCard({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? _kInfoBg : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _kPrimary : _kBorder,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: selected
                    ? _kPrimary.withValues(alpha: 0.12)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  color: selected ? _kPrimary : _kSub, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _kHeading)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(fontSize: 12, color: _kSub)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? _kPrimary : const Color(0xFFC4C9D2),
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
  const _CartItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<GroceryCartProvider>();
    final product = item.product;
    final imageUrl = product.imageUrl;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              border: Border.all(color: _kBorder),
              borderRadius: BorderRadius.circular(10),
            ),
            child: imageUrl.isNotEmpty
                ? ListingNetworkImage(
                    imageUrl: firstImageUrl(imageUrl) ?? imageUrl,
                    reqWidth: 140,
                    reqHeight: 140,
                    placeholderIcon: productFallbackIcon(product.name),
                    errorIcon: productFallbackIcon(product.name),
                    iconSize: 26,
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _ExpandableProductName(name: product.name)),
                  InkWell(
                    onTap: () => cart.remove(product),
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.delete_outline, size: 20, color: _kRed),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              if (product.unit.isNotEmpty)
                Text(product.unit,
                    style: const TextStyle(fontSize: 12, color: _kSub)),
              const SizedBox(height: 6),
              GroceryPrice(
                price: product.price,
                mrp: product.mrp,
                unit: product.unit,
                priceSize: 15,
                priceWeight: FontWeight.w700,
                priceColor: _kHeading,
                showUnit: false,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _QtyStepper(
                    qty: item.qty,
                    onDecrement: () => cart.decrement(product),
                    onIncrement: () => cart.add(product),
                  ),
                  const Spacer(),
                  Text('\u20B9${item.lineTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kHeading)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _thumbFallback(String productName) {
    return Center(
      child: Icon(
        productFallbackIcon(productName),
        color: _kPrimary,
        size: 26,
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  const _QtyStepper({
    required this.qty,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kPrimary.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          _btn(Icons.remove, onDecrement),
          SizedBox(
            width: 30,
            child: Text('$qty',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _kHeading)),
          ),
          _btn(Icons.add, onIncrement),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: 30,
        height: 30,
        child: Icon(icon, size: 16, color: _kPrimary),
      ),
    );
  }
}

class _ExpandableProductName extends StatelessWidget {
  final String name;
  const _ExpandableProductName({required this.name});

  bool _isTruncated(BuildContext context, double maxWidth) {
    final style = const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: _kHeading,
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
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600, height: 1.4),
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
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _kHeading,
                      height: 1.25),
                ),
              ),
              if (truncated) ...[
                const SizedBox(width: 4),
                const Icon(Icons.unfold_more, size: 15, color: _kPrimary),
              ],
            ],
          ),
        );
      },
    );
  }
}
