import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/config/supabase_config.dart';
import 'package:onedistrict/core/services/razorpay_checkout.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class CartReviewSheet extends StatefulWidget {
  const CartReviewSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CartReviewSheet(),
    );
  }

  @override
  State<CartReviewSheet> createState() => _CartReviewSheetState();
}

class _CartReviewSheetState extends State<CartReviewSheet> {
  final _store = TestHomeStore.instance;
  int _selectedSlotIndex = 0;
  bool _isProcessing = false;
  String _procurementChoice = 'electrician_provided';

  void _submitCartOrder(BuildContext context, String address) {
    if (_store.cartItems.isEmpty) return;

    final primaryCategory = _store.cartItems.first.service.categoryName;
    final timeSlots = _store.timeSlots;
    final slotName = timeSlots.isNotEmpty && _selectedSlotIndex < timeSlots.length
        ? timeSlots[_selectedSlotIndex].slotName
        : '10:00 AM - 12:00 PM';

    final totalPayable = _store.cartSubtotal + 49.0;

    setState(() => _isProcessing = true);

    // If Razorpay Key is configured, trigger Razorpay checkout
    if (razorpayKeyId.isNotEmpty) {
      final amountPaise = (totalPayable * 100).toInt();
      final options = {
        'key': razorpayKeyId,
        'amount': amountPaise,
        'name': 'OneDistrict',
        'description': '$primaryCategory Service Booking',
        'prefill': {
          'contact': '9876543210',
          'email': 'customer@onedistrict.app',
        }
      };

      RazorpayCheckout.open(
        options: options,
        onSuccess: (orderId, paymentId, signature) {
          _confirmAndSave(context, address, primaryCategory, slotName, totalPayable, paymentVerified: true, paymentId: paymentId);
        },
        onError: (code, message) {
          setState(() => _isProcessing = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Payment cancelled or failed: $message')),
          );
        },
      );
    } else {
      _confirmAndSave(context, address, primaryCategory, slotName, totalPayable, paymentVerified: true);
    }
  }

  void _confirmAndSave(
    BuildContext context,
    String address,
    String categoryName,
    String slotName,
    double totalAmount, {
    required bool paymentVerified,
    String? paymentId,
  }) {
    for (final item in _store.cartItems) {
      final newBooking = TestBookingItem(
        id: '',
        serviceName: item.service.name,
        categoryName: categoryName,
        imageUrl: item.service.imageUrl,
        bookingDate: DateTime.now(),
        timeSlot: slotName,
        address: address,
        price: item.service.startingPrice * item.quantity,
        status: 'awaiting_approval',
        isInspectionBooking: false,
        procurementChoice: _procurementChoice,
        paymentStatus: paymentVerified ? 'verified' : 'pending',
      );

      final loc = Provider.of<UserLocationProvider>(context, listen: false).location;
      final rawDetails = {
        'service_id': item.service.id,
        'preferred_date': DateTime.now().toIso8601String().split('T')[0],
        'description': 'Multi-item Cart Order (${item.quantity}x)',
        if (loc != null) ...{
          'latitude': loc.latitude,
          'longitude': loc.longitude,
        },
      };

      _store.addBooking(newBooking, rawDetails);
    }

    _store.clearCart();
    setState(() => _isProcessing = false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.white,
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: TestColors.navy,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
            ),
            const SizedBox(height: 12),
            const Text(
              'Booking Placed Successfully!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: const Text(
          'Your service booking has been submitted for admin approval. OneDistrict will assign a verified partner shortly.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: TestColors.textMuted),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: TestColors.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('View Booking Tracker'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<UserLocationProvider>(context);
    final address = locationProvider.hasLocation
        ? locationProvider.label
        : 'Civil Lines, Central District, Block A';

    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final items = _store.cartItems;
        final subtotal = _store.cartSubtotal;
        const taxes = 49.0;
        final grandTotal = subtotal + taxes;
        final timeSlots = _store.timeSlots;

        return Container(
          height: MediaQuery.of(context).size.height * 0.90,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Review Cart & Checkout',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TestColors.black),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 16),

              if (items.isEmpty)
                const Expanded(
                  child: Center(
                    child: Text('Your cart is empty', style: TextStyle(color: TestColors.textMuted)),
                  ),
                )
              else
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Selected Services List
                        const Text('Selected Services', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 10),
                        ...items.map((item) => Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: TestColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: TestColors.cardBorder),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  item.service.imageUrl,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, _) => Container(width: 44, height: 44, color: TestColors.navy.withValues(alpha: 0.1)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.service.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TestColors.black)),
                                    Text('₹${item.service.startingPrice.toStringAsFixed(0)} ${item.service.unitLabel}', style: const TextStyle(fontSize: 11, color: TestColors.navy, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ),

                              // Quantity Controls
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, size: 20, color: TestColors.navy),
                                    onPressed: () => _store.updateCartQuantity(item.service.id, item.quantity - 1),
                                  ),
                                  Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline, size: 20, color: TestColors.navy),
                                    onPressed: () => _store.addToCart(item.service),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )),
                        const SizedBox(height: 16),

                        // Mandatory Labour vs Material Notice
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFCD34D)),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.info_outline, color: Color(0xFFD97706), size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Labour charges & materials are separate. Materials require your approval before purchase.',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Material Procurement Preference
                        const Text('Material Procurement Preference', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: TestColors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: TestColors.cardBorder),
                          ),
                          child: Column(
                            children: [
                              RadioListTile<String>(
                                title: const Text('Partner / OneDistrict should arrange materials', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                value: 'electrician_provided',
                                groupValue: _procurementChoice,
                                activeColor: TestColors.navy,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) {
                                  if (val != null) setState(() => _procurementChoice = val);
                                },
                              ),
                              const Divider(height: 1),
                              RadioListTile<String>(
                                title: const Text('I will provide the required materials', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                value: 'customer_provided',
                                groupValue: _procurementChoice,
                                activeColor: TestColors.navy,
                                contentPadding: EdgeInsets.zero,
                                onChanged: (val) {
                                  if (val != null) setState(() => _procurementChoice = val);
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Time Slot Selector
                        const Text('Select Preferred Appointment Slot', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: List.generate(timeSlots.length, (idx) {
                            final active = idx == _selectedSlotIndex;
                            return ChoiceChip(
                              label: Text(timeSlots[idx].slotName),
                              selected: active,
                              onSelected: (val) {
                                if (val) setState(() => _selectedSlotIndex = idx);
                              },
                              selectedColor: TestColors.navy,
                              backgroundColor: TestColors.white,
                              labelStyle: TextStyle(
                                color: active ? Colors.white : TestColors.black,
                                fontSize: 11.5,
                                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              ),
                              side: BorderSide(color: active ? TestColors.navy : TestColors.cardBorder),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            );
                          }),
                        ),
                        const SizedBox(height: 16),

                        // Service Address
                        const Text('Service Location', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black)),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: TestColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: TestColors.cardBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_rounded, color: TestColors.navy, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(address, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              ),
                              TextButton(
                                onPressed: () => showLocationSelector(context),
                                style: TextButton.styleFrom(foregroundColor: TestColors.navy),
                                child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Total Breakdown & Checkout Button
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: TestColors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: TestColors.cardBorder),
                            boxShadow: TestDecorations.cardShadow,
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Subtotal', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                                  Text('₹${subtotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Taxes & Safety Fee', style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                                  Text('₹49', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                ],
                              ),
                              const Divider(height: 18, color: TestColors.divider),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Grand Total', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                                      Text('₹${grandTotal.toStringAsFixed(0)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: TestColors.navy)),
                                    ],
                                  ),
                                  ElevatedButton(
                                    onPressed: _isProcessing ? null : () => _submitCartOrder(context, address),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TestColors.navy,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                    child: _isProcessing
                                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                        : const Text('Place Booking Order', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
