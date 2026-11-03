import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestInspectionBookingScreen extends StatefulWidget {
  final String categoryName;
  final double inspectionFee;

  const TestInspectionBookingScreen({
    super.key,
    required this.categoryName,
    required this.inspectionFee,
  });

  @override
  State<TestInspectionBookingScreen> createState() =>
      _TestInspectionBookingScreenState();
}

class _TestInspectionBookingScreenState
    extends State<TestInspectionBookingScreen> {
  final TextEditingController _problemController = TextEditingController();
  int _selectedSlotIndex = 0;
  bool _hasPhotoUploaded = false;

  final List<String> _quickProblemTags = [
    'Sparking & Smell',
    'No Power Supply',
    'Water Leakage',
    'Strange Noise',
    'Tripping MCB',
    'General Fault',
  ];

  final List<String> _timeSlots = [
    'Today, 02:00 PM - 03:30 PM',
    'Today, 05:00 PM - 06:30 PM',
    'Tomorrow, 10:00 AM - 11:30 AM',
    'Tomorrow, 02:00 PM - 03:30 PM',
  ];

  @override
  void dispose() {
    _problemController.dispose();
    super.dispose();
  }

  void _confirmInspectionBooking(BuildContext context, String address) {
    final problemDesc = _problemController.text.trim().isNotEmpty
        ? _problemController.text.trim()
        : 'Diagnostic inspection for ${widget.categoryName} issue';

    final newBooking = TestBookingItem(
      id: '',
      serviceName: '${widget.categoryName} Inspection Visit',
      categoryName: widget.categoryName,
      imageUrl:
          'https://images.unsplash.com/photo-1581092335397-9583fe92d232?w=400&auto=format&fit=crop&q=80',
      bookingDate: DateTime.now(),
      timeSlot: _timeSlots[_selectedSlotIndex],
      address: address,
      price: widget.inspectionFee,
      status: 'Booking Confirmed',
      isInspectionBooking: true,
      assignedProfessional: null,
      quotation: TestQuotation(
        quotationId: 'QT-${(5000 + (DateTime.now().millisecondsSinceEpoch % 4000))}',
        bookingId: '',
        serviceName: '${widget.categoryName} Diagnostic & Repair',
        problemIdentified: problemDesc,
        items: [
          const TestQuotationItem(
              title: 'Copper Wiring & Switch Terminal Replacement',
              cost: 350.0,
              isMaterial: true),
          const TestQuotationItem(
              title: 'Heavy Duty 16A Breaker Module',
              cost: 250.0,
              isMaterial: true),
          const TestQuotationItem(
              title: 'Technician Labor & Safety Testing',
              cost: 299.0,
              isMaterial: false),
        ],
        materialCost: 600.0,
        labourCharges: 299.0,
        additionalCharges: 49.0,
        totalAmount: 948.0,
        expectedCompletionTime: '45 mins',
        status: 'Pending Approval',
      ),
    );

    final rawDetails = {
      'service_id': '00000000-0000-0000-0000-000000000000', // Mock service ID for inspection
      'preferred_date': DateTime.now().toIso8601String().split('T')[0],
      'description': problemDesc,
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
              'Inspection Visit Booked!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: Text(
          'Our technician ${newBooking.assignedProfessional?.name ?? "Ramesh Kumar"} has been assigned. You will receive an itemized quotation after inspection.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: TestColors.textMuted),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                Navigator.pop(context); // Return to category screen
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: TestColors.navy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('View Booking Status'),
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

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Book Technician Inspection',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category Header Card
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
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: TestColors.navy.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.build_rounded,
                        color: TestColors.navy, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Category: ${widget.categoryName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: TestColors.black,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Inspection Fee: ₹${widget.inspectionFee.toStringAsFixed(0)} (Deductible from bill)',
                          style: const TextStyle(
                            fontSize: 11,
                            color: TestColors.navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Describe the Problem
            const Text(
              'Describe the Problem',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: TestColors.black,
              ),
            ),
            const SizedBox(height: 8),

            // Quick Tag Chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _quickProblemTags.map((tag) {
                return ChoiceChip(
                  label: Text(tag),
                  selected: _problemController.text.contains(tag),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _problemController.text =
                            _problemController.text.isEmpty
                                ? tag
                                : '${_problemController.text}, $tag';
                      }
                    });
                  },
                  selectedColor: TestColors.navy,
                  backgroundColor: TestColors.white,
                  labelStyle: TextStyle(
                    color: _problemController.text.contains(tag)
                        ? Colors.white
                        : TestColors.black,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                  side: const BorderSide(color: TestColors.cardBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Problem Description Text Field
            TextField(
              controller: _problemController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText:
                    'Explain what issues you are facing in detail (e.g., sparkings, strange noise, water leak)...',
                hintStyle:
                    const TextStyle(color: TestColors.textMuted, fontSize: 13),
                filled: true,
                fillColor: TestColors.white,
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: TestColors.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: TestColors.cardBorder),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Optional Photo Upload
            const Text(
              'Upload Photo of Issue (Optional)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: TestColors.black,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () {
                setState(() {
                  _hasPhotoUploaded = !_hasPhotoUploaded;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(_hasPhotoUploaded
                        ? 'Sample photo attached successfully!'
                        : 'Photo attachment removed.'),
                    backgroundColor: TestColors.navy,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _hasPhotoUploaded
                        ? TestColors.navy
                        : TestColors.cardBorder,
                    width: _hasPhotoUploaded ? 1.5 : 1.0,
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
                        _hasPhotoUploaded
                            ? Icons.check_circle_rounded
                            : Icons.add_a_photo_rounded,
                        color: TestColors.navy,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hasPhotoUploaded
                                ? 'Fault_Photo_01.jpg Attached'
                                : 'Take a Photo or Upload Image',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: TestColors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Helps technician prepare exact spare tools before arrival',
                            style: TextStyle(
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
            ),
            const SizedBox(height: 20),

            // Service Location Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Service Location',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: TestColors.black,
                  ),
                ),
                TextButton(
                  onPressed: () => showLocationSelector(context),
                  style: TextButton.styleFrom(foregroundColor: TestColors.navy),
                  child: const Text(
                    'Change Address',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: TestColors.white,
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
            const SizedBox(height: 20),

            // Select Inspection Time Slot
            const Text(
              'Select Inspection Time Slot',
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
            const SizedBox(height: 24),

            // Fee Summary & Book Button
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: TestColors.cardBorder),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Inspection Visit Fee',
                        style: TextStyle(
                          fontSize: 11,
                          color: TestColors.textMuted,
                        ),
                      ),
                      Text(
                        '₹${widget.inspectionFee.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: TestColors.navy,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () =>
                        _confirmInspectionBooking(context, address),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TestColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Book Visit',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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
