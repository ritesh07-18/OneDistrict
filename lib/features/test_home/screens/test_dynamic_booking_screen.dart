import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestDynamicBookingScreen extends StatefulWidget {
  final TestSubService subService;

  const TestDynamicBookingScreen({super.key, required this.subService});

  @override
  State<TestDynamicBookingScreen> createState() =>
      _TestDynamicBookingScreenState();
}

class _TestDynamicBookingScreenState extends State<TestDynamicBookingScreen> {
  final Map<String, dynamic> _answers = {};
  int _quantity = 1;
  int _selectedSlotIndex = 0;
  bool _photoUploaded = false;

  final List<String> _timeSlots = [
    'Today, 02:00 PM - 03:30 PM',
    'Today, 05:00 PM - 06:30 PM',
    'Tomorrow, 10:00 AM - 11:30 AM',
    'Tomorrow, 02:00 PM - 03:30 PM',
  ];

  @override
  void initState() {
    super.initState();
    final questions = TestServiceCatalog.getQuestions(widget.subService.categoryName);
    for (final q in questions) {
      if (q.options.isNotEmpty) {
        _answers[q.id] = q.options.first;
      }
    }
  }

  void _submitBooking(BuildContext context, String address, double totalAmount) {
    final newBooking = TestBookingItem(
      id: '',
      serviceName: widget.subService.name,
      categoryName: widget.subService.categoryName,
      subcategoryName: widget.subService.subcategoryName,
      imageUrl: widget.subService.imageUrl,
      bookingDate: DateTime.now(),
      timeSlot: _timeSlots[_selectedSlotIndex],
      address: address,
      price: totalAmount,
      status: 'Booking Requested',
      isInspectionBooking: false,
      answers: _answers,
      assignedProfessional: null,
    );

    final rawDetails = {
      'service_id': widget.subService.id,
      'preferred_date': DateTime.now().toIso8601String().split('T')[0],
      'description': _answers.toString(),
    };

    TestHomeStore.instance.addBooking(newBooking, rawDetails);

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
              'Booking Requested!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: Text(
          'Your customized request for ${widget.subService.name} is received. OneDistrict will assign a verified professional.',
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
              child: const Text('View Booking Tracker'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final questions = TestServiceCatalog.getQuestions(widget.subService.categoryName);
    final locationProvider = Provider.of<UserLocationProvider>(context);
    final address = locationProvider.hasLocation
        ? locationProvider.label
        : 'Civil Lines, Central District, Block A';

    final subtotal = widget.subService.startingPrice * _quantity;
    const taxes = 49.0;
    final grandTotal = subtotal + taxes;

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${widget.subService.categoryName} Booking Wizard',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service Header Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
                boxShadow: TestDecorations.cardShadow,
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      widget.subService.imageUrl,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.subService.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: TestColors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Category: ${widget.subService.categoryName}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: TestColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Dynamic Category Questions Section Header
            const Text(
              'Category Specific Preferences',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: TestColors.black,
              ),
            ),
            const SizedBox(height: 12),

            // Questions List
            ...questions.map((q) => Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: TestColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: TestColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.questionText,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: TestColors.black,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: q.options.map((opt) {
                          final isSelected = _answers[q.id] == opt;
                          return ChoiceChip(
                            label: Text(opt),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _answers[q.id] = opt;
                                });
                              }
                            },
                            selectedColor: TestColors.navy,
                            backgroundColor: TestColors.background,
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
                        }).toList(),
                      ),
                    ],
                  ),
                )),

            // Quantity Counter
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Scope / Quantity',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: TestColors.black,
                        ),
                      ),
                      Text(
                        widget.subService.unitLabel,
                        style: const TextStyle(
                            fontSize: 11, color: TestColors.textMuted),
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
            ),
            const SizedBox(height: 16),

            // Photo Attachment Box
            GestureDetector(
              onTap: () {
                setState(() {
                  _photoUploaded = !_photoUploaded;
                });
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _photoUploaded ? TestColors.navy : TestColors.cardBorder,
                    width: _photoUploaded ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: TestColors.navy.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        _photoUploaded ? Icons.check_circle_rounded : Icons.add_a_photo_rounded,
                        color: TestColors.navy,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _photoUploaded ? 'Photo Attached' : 'Attach Reference Photo (Optional)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: TestColors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Helps professional understand layout & materials',
                            style: TextStyle(fontSize: 11, color: TestColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Time Slot Picker
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Preferred Schedule',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: TestColors.black,
                    ),
                  ),
                  const SizedBox(height: 10),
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
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Address Selector
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: TestColors.navy, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Service Address',
                            style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                        Text(address,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: TestColors.black),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => showLocationSelector(context),
                    style: TextButton.styleFrom(foregroundColor: TestColors.navy),
                    child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Total Summary & Submit Button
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
                      Text('Subtotal (${_quantity}x)',
                          style: const TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      Text('₹${subtotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontSize: 12, color: TestColors.black, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Taxes & Safety Fee',
                          style: TextStyle(fontSize: 12, color: TestColors.textMuted)),
                      Text('₹49',
                          style: TextStyle(
                              fontSize: 12, color: TestColors.black, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const Divider(height: 18, color: TestColors.divider),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total Payable',
                              style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
                          Text('₹${grandTotal.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: TestColors.navy)),
                        ],
                      ),
                      ElevatedButton(
                        onPressed: () => _submitBooking(context, address, grandTotal),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: TestColors.navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Proceed to Book',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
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
