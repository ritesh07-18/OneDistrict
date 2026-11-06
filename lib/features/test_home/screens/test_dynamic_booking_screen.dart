import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/core/services/analytics_tracker.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/bridal_booking_sheet.dart';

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
  String _procurementChoice = 'electrician_provided';

  @override
  void initState() {
    super.initState();
    AnalyticsTracker.instance.logBookingFormStart(widget.subService.categoryName, widget.subService.name);

    final questions = TestServiceCatalog.getQuestions(widget.subService.categoryName);
    for (final q in questions) {
      if (q.options.isNotEmpty) {
        _answers[q.id] = q.options.first;
      }
    }

    if (widget.subService.id == 'mu_1' || widget.subService.name.toLowerCase().contains('bridal')) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          BridalBookingSheet.show(context, widget.subService);
        }
      });
    }
  }

  void _submitBooking(BuildContext context, String address, double totalAmount) {
    AnalyticsTracker.instance.logBookingFormSubmit(widget.subService.categoryName, widget.subService.name, totalAmount);

    final timeSlots = TestHomeStore.instance.timeSlots;
    final slotName = timeSlots.isNotEmpty && _selectedSlotIndex < timeSlots.length
        ? timeSlots[_selectedSlotIndex].slotName
        : '10:00 AM - 12:00 PM';

    final newBooking = TestBookingItem(
      id: '',
      serviceName: widget.subService.name,
      categoryName: widget.subService.categoryName,
      subcategoryName: widget.subService.subcategoryName,
      imageUrl: widget.subService.imageUrl,
      bookingDate: DateTime.now(),
      timeSlot: slotName,
      address: address,
      price: totalAmount,
      status: 'awaiting_approval',
      isInspectionBooking: false,
      answers: _answers,
      procurementChoice: _procurementChoice,
      assignedProfessional: null,
    );

    final loc = Provider.of<UserLocationProvider>(context, listen: false).location;
    final rawDetails = {
      'service_id': widget.subService.id,
      'preferred_date': DateTime.now().toIso8601String().split('T')[0],
      'description': _answers.toString(),
      if (loc != null) ...{
        'latitude': loc.latitude,
        'longitude': loc.longitude,
      },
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
              'Booking Submitted!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: Text(
          'Your booking for ${widget.subService.name} has been submitted for admin approval. OneDistrict will assign a verified partner shortly.',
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

    final timeSlots = TestHomeStore.instance.timeSlots;
    final catLower = widget.subService.categoryName.toLowerCase();
    final isCctv = catLower.contains('cctv');
    final isPainting = catLower.contains('painting');
    final isGrooming = catLower.contains('grooming') || catLower.contains('massage') || catLower.contains('beauty') || catLower.contains('salon');

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${widget.subService.categoryName} Service Booking',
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
                      errorBuilder: (_, __, _) => Container(
                        width: 56,
                        height: 56,
                        color: TestColors.navy.withValues(alpha: 0.1),
                        child: const Icon(Icons.home_repair_service, color: TestColors.navy),
                      ),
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
                          'Labour Charge: ₹${widget.subService.startingPrice.toStringAsFixed(0)} ${widget.subService.unitLabel}',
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
            const SizedBox(height: 16),

            // Material / Service Notices
            if (isCctv) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(Icons.verified_user_rounded, color: TestColors.navy, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'OneDistrict CCTV vendor brings all required equipment & materials (Cameras, DVR/NVR, Cables, Connectors, Power Supply). You do not need to buy or source materials.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TestColors.navy,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ] else if (isPainting) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(Icons.format_paint_rounded, color: TestColors.navy, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'OneDistrict painting vendor brings all required paint, primer, putty, rollers & masking materials. You do not need to buy materials. Site inspection & quote provided before work starts.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TestColors.navy,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ] else if (isGrooming) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(Icons.verified_user_rounded, color: Color(0xFF15803D), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '100% At-Home Service by background-verified professionals with single-use hygienic tools and disinfected equipment.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF166534),
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ] else ...[
              // Mandatory Labour vs Material Charges Notice
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Labour charges and material charges are separate. The final material cost depends on the components required. Any additional materials or charges will be communicated to you and require your approval before purchase or installation.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF92400E),
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Dynamic Questions
            if (questions.isNotEmpty) ...[
              const Text(
                'Service Specific Questions',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: TestColors.black,
                ),
              ),
              const SizedBox(height: 10),
              ...questions.map((q) => Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: TestColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: TestColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          q.questionText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: TestColors.black,
                          ),
                        ),
                        const SizedBox(height: 8),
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
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: isSelected ? TestColors.navy : TestColors.cardBorder,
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
            ],

            // Material Procurement Options
            if (!isCctv && !isPainting && !isGrooming) ...[
              const Text(
                'Material Procurement Preference',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: TestColors.black,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: TestColors.cardBorder),
                ),
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: const Text('Partner / OneDistrict should arrange materials', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text('The partner will inspect and submit an itemized estimate for your approval before buying.', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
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
                      title: const Text('I will provide the required materials', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      subtitle: const Text('You will supply spare parts or fittings. Partner will only charge for labour.', style: TextStyle(fontSize: 11, color: TestColors.textMuted)),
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
              const SizedBox(height: 20),
            ],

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
                    children: List.generate(timeSlots.length, (index) {
                      final isSelected = _selectedSlotIndex == index;
                      return ChoiceChip(
                        label: Text(timeSlots[index].slotName),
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

            // Address Row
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
                    child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Price Breakdown & Submit Button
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
                      Text('Labour Subtotal (${_quantity}x)',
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
                      Text('Safety & Service Fee',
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
                          const Text('Estimated Labour Total',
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
                        child: const Text('Confirm Booking',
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
