import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestServiceDetailScreen extends StatefulWidget {
  final TestSubService subService;

  const TestServiceDetailScreen({super.key, required this.subService});

  @override
  State<TestServiceDetailScreen> createState() =>
      _TestServiceDetailScreenState();
}

class _TestServiceDetailScreenState extends State<TestServiceDetailScreen> {
  int _quantity = 1;
  int _selectedSlotIndex = 0;

  final List<String> _timeSlots = [
    'Today, 02:00 PM - 03:30 PM',
    'Today, 05:00 PM - 06:30 PM',
    'Tomorrow, 10:00 AM - 11:30 AM',
    'Tomorrow, 02:00 PM - 03:30 PM',
  ];

  void _confirmDirectBooking(BuildContext context, String address, double totalAmount) {
    final newBooking = TestBookingItem(
      id: 'BK-${(1000 + (DateTime.now().millisecondsSinceEpoch % 8999))}',
      serviceName: widget.subService.name,
      categoryName: widget.subService.categoryName,
      imageUrl: widget.subService.imageUrl,
      bookingDate: DateTime.now(),
      timeSlot: _timeSlots[_selectedSlotIndex],
      address: address,
      price: totalAmount,
      status: 'Booking Confirmed',
      isInspectionBooking: false,
      assignedProfessional: TestHomeStore.instance.professionals.first,
    );

    TestHomeMockData.initialBookings.insert(0, newBooking);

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
              'Booking Confirmed!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: Text(
          'Your service for ${widget.subService.name} is confirmed for ${_timeSlots[_selectedSlotIndex]}.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: TestColors.textMuted),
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
              child: const Text('View Bookings Tracker'),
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

    final itemTotal = widget.subService.startingPrice * _quantity;
    const taxes = 49.0;
    final grandTotal = itemTotal + taxes;

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.subService.name,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service Hero Image
            SizedBox(
              height: 180,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.subService.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, _) => Container(
                      color: TestColors.navy,
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          TestColors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 16,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.subService.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Category: ${widget.subService.categoryName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Description Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Service Overview',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: TestColors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.subService.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: TestColors.black,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // What's Included & What's Excluded
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Included Box
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TestColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TestColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.check_circle_rounded,
                                  color: TestColors.navy, size: 18),
                              SizedBox(width: 6),
                              Text(
                                "What's Included",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: TestColors.black,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...widget.subService.whatsIncluded.map(
                            (inc) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '• $inc',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TestColors.black,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Excluded Box
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TestColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TestColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.cancel_rounded,
                                  color: TestColors.textMuted, size: 18),
                              SizedBox(width: 6),
                              Text(
                                "What's Excluded",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: TestColors.black,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...widget.subService.whatsExcluded.map(
                            (exc) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                '• $exc',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TestColors.textMuted,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quantity & Time Slot Section
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Select Quantity',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: TestColors.black,
                            ),
                          ),
                          Text(
                            widget.subService.unitLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              color: TestColors.textMuted,
                            ),
                          ),
                        ],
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
                              constraints: const BoxConstraints(
                                  minWidth: 36, minHeight: 36),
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
                              constraints: const BoxConstraints(
                                  minWidth: 36, minHeight: 36),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: TestColors.divider),
                  const SizedBox(height: 16),
                  const Text(
                    'Select Time Slot',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: TestColors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(_timeSlots.length, (index) {
                      final isSelected = _selectedSlotIndex == index;
                      return ChoiceChip(
                        label: Text(_timeSlots[index]),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedSlotIndex = index;
                            });
                          }
                        },
                        selectedColor: TestColors.navy,
                        backgroundColor: TestColors.white,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : TestColors.black,
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? TestColors.navy
                              : TestColors.cardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Location Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: TestColors.navy, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Service Address',
                          style: TextStyle(
                            fontSize: 11,
                            color: TestColors.textMuted,
                          ),
                        ),
                        Text(
                          address,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: TestColors.black,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => showLocationSelector(context),
                    style:
                        TextButton.styleFrom(foregroundColor: TestColors.navy),
                    child: const Text('Change',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Payment Summary & Action Button
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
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
                  const Divider(height: 20, color: TestColors.divider),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Grand Total',
                              style: TextStyle(
                                  fontSize: 11, color: TestColors.textMuted)),
                          Text(
                            '₹${grandTotal.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: TestColors.navy,
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () =>
                            _confirmDirectBooking(context, address, grandTotal),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TestColors.navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Confirm Booking',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
    );
  }
}
