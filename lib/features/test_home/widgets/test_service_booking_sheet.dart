import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestServiceBookingSheet extends StatefulWidget {
  final String serviceName;
  final String categoryName;
  final double startingPrice;

  const TestServiceBookingSheet({
    super.key,
    required this.serviceName,
    required this.categoryName,
    required this.startingPrice,
  });

  static Future<void> show(
    BuildContext context, {
    required String serviceName,
    required String categoryName,
    required double startingPrice,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TestServiceBookingSheet(
        serviceName: serviceName,
        categoryName: categoryName,
        startingPrice: startingPrice,
      ),
    );
  }

  @override
  State<TestServiceBookingSheet> createState() =>
      _TestServiceBookingSheetState();
}

class _TestServiceBookingSheetState extends State<TestServiceBookingSheet> {
  int _selectedSlotIndex = 0;
  int _quantity = 1;
  bool _isBookingConfirmed = false;

  final List<String> _slots = [
    'Today, 02:00 PM - 03:30 PM',
    'Today, 05:00 PM - 06:30 PM',
    'Tomorrow, 10:00 AM - 11:30 AM',
    'Tomorrow, 02:00 PM - 03:30 PM',
  ];

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<UserLocationProvider>(context);
    final address = locationProvider.hasLocation
        ? locationProvider.label
        : 'Civil Lines, Central District';

    final itemTotal = widget.startingPrice * _quantity;
    const taxes = 49.0;
    final grandTotal = itemTotal + taxes;

    return Container(
      decoration: const BoxDecoration(
        color: TestColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _isBookingConfirmed
            ? _buildSuccessView(context)
            : _buildBookingForm(context, address, itemTotal, taxes, grandTotal),
      ),
    );
  }

  Widget _buildBookingForm(
    BuildContext context,
    String address,
    double itemTotal,
    double taxes,
    double grandTotal,
  ) {
    return Column(
      key: const ValueKey('booking_form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header bar
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: TestColors.navy.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.home_repair_service_rounded,
                  color: TestColors.navy, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.serviceName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: TestColors.black,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Category: ${widget.categoryName}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: TestColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: TestColors.black),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(height: 1, color: TestColors.divider),
        const SizedBox(height: 16),

        // Service Address
        const Text(
          'Service Location',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: TestColors.black,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: TestColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TestColors.cardBorder),
          ),
          child: Row(
            children: [
              const Icon(Icons.location_on_rounded,
                  color: TestColors.navy, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  address,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: TestColors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Time Slot Picker
        const Text(
          'Select Time Slot',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: TestColors.black,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(_slots.length, (index) {
            final isSelected = _selectedSlotIndex == index;
            return ChoiceChip(
              label: Text(_slots[index]),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedSlotIndex = index;
                  });
                }
              },
              selectedColor: TestColors.navy,
              backgroundColor: TestColors.background,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : TestColors.black,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: isSelected ? TestColors.navy : TestColors.cardBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            );
          }),
        ),
        const SizedBox(height: 16),

        // Quantity Selector & Price Breakdown
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Quantity / Scope',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: TestColors.black,
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: TestColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove, size: 16),
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                  ),
                  Text(
                    '$_quantity',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: TestColors.black,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, size: 16),
                    onPressed: () => setState(() => _quantity++),
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: TestColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Service Fee (${_quantity}x)',
                      style: const TextStyle(
                          fontSize: 12, color: TestColors.textMuted)),
                  Text('₹${itemTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 12,
                          color: TestColors.black,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 6),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Taxes & Safety Fee',
                      style: TextStyle(
                          fontSize: 12, color: TestColors.textMuted)),
                  Text('₹49',
                      style: TextStyle(
                          fontSize: 12,
                          color: TestColors.black,
                          fontWeight: FontWeight.w600)),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1, color: TestColors.cardBorder),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Amount',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: TestColors.black)),
                  Text('₹${grandTotal.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: TestColors.navy)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Confirm Button
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: () {
              setState(() {
                _isBookingConfirmed = true;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: TestColors.navy,
              foregroundColor: TestColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text(
              'Confirm & Book Service',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessView(BuildContext context) {
    return Column(
      key: const ValueKey('success_view'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 20),
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(
            color: TestColors.navy,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
        ),
        const SizedBox(height: 16),
        const Text(
          'Booking Confirmed!',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: TestColors.black,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Your request for ${widget.serviceName} has been received.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: TestColors.textMuted),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: TestColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: TestColors.cardBorder),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Booking ID',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                  Text('BK-${(1000 + (DateTime.now().millisecondsSinceEpoch % 8999))}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: TestColors.navy)),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Scheduled Slot',
                      style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                  Text(_slots[_selectedSlotIndex],
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TestColors.black)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: TestColors.navy,
              foregroundColor: TestColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Back to Home', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
