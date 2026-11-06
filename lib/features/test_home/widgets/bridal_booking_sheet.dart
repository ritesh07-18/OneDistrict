import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class BridalBookingSheet extends StatefulWidget {
  final TestSubService subService;

  const BridalBookingSheet({super.key, required this.subService});

  static void show(BuildContext context, TestSubService subService) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BridalBookingSheet(subService: subService),
    );
  }

  @override
  State<BridalBookingSheet> createState() => _BridalBookingSheetState();
}

class _BridalBookingSheetState extends State<BridalBookingSheet> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 14));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  String _selectedPackage = 'HD Luxury Bridal Package';
  String _eventType = 'Wedding Ceremony';
  final TextEditingController _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _referencePhotos = [];
  bool _isSubmitting = false;

  final List<String> _packages = [
    'HD Luxury Bridal Package (₹7,999)',
    'Airbrush Premium Bridal Package (₹10,999)',
    'Traditional Matte Bridal Package (₹5,999)',
  ];

  final List<String> _eventTypes = [
    'Wedding Ceremony',
    'Sagan / Engagement',
    'Sangeet / Mehendi',
    'Reception Night',
  ];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _select12MonthDate(BuildContext context) async {
    final now = DateTime.now();
    final maxDate = now.add(const Duration(days: 365)); // 12 Months in advance

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now,
      lastDate: maxDate,
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: TestColors.navy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: TestColors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _selectEventTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final img = await _picker.pickImage(source: source, imageQuality: 80);
      if (img != null) {
        setState(() => _referencePhotos.add(img));
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _submitBridalRequest(BuildContext context, String address) {
    setState(() => _isSubmitting = true);

    final formattedDate =
        '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}';
    final formattedTime = _selectedTime.format(context);

    final newBooking = TestBookingItem(
      id: '',
      serviceName: '${widget.subService.name} ($_eventType)',
      categoryName: 'Makeup Services',
      subcategoryName: 'Bridal Makeup',
      imageUrl: widget.subService.imageUrl,
      bookingDate: _selectedDate,
      timeSlot: '$formattedDate at $formattedTime',
      address: address,
      price: widget.subService.startingPrice,
      status: 'awaiting_approval',
      isInspectionBooking: false,
      answers: {
        'Package': _selectedPackage,
        'Event Type': _eventType,
        'Event Date': formattedDate,
        'Event Time': formattedTime,
        'Notes': _notesController.text.trim(),
      },
      customerPhotos: _referencePhotos.map((f) => f.path).toList(),
      paymentStatus: 'pending',
    );

    final loc = Provider.of<UserLocationProvider>(context, listen: false).location;
    final rawDetails = {
      'service_id': widget.subService.id,
      'preferred_date': _selectedDate.toIso8601String().split('T')[0],
      'description':
          'Bridal 12-Month Request: $_selectedPackage, Event: $_eventType on $formattedDate ($formattedTime)',
      if (loc != null) ...{
        'latitude': loc.latitude,
        'longitude': loc.longitude,
      },
    };

    TestHomeStore.instance.addBooking(newBooking, rawDetails);

    setState(() => _isSubmitting = false);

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
              child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 36),
            ),
            const SizedBox(height: 12),
            const Text(
              'Bridal Request Submitted!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: TestColors.black,
              ),
            ),
          ],
        ),
        content: Text(
          'Your bridal reservation request for $formattedDate has been received. Admin will check makeup artist availability for your event date and issue advance payment details shortly.',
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
    final locationProvider = Provider.of<UserLocationProvider>(context);
    final address = locationProvider.hasLocation
        ? locationProvider.label
        : 'Civil Lines, Central District, Block A';

    final formattedDate =
        '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}';
    final formattedTime = _selectedTime.format(context);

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
              const Expanded(
                child: Text(
                  'Bridal Makeup Booking (12-Month Calendar)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: TestColors.black,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(height: 16),

          // Body Form
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 12-Month Notice Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.calendar_month_rounded, color: TestColors.navy, size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Book any wedding date up to 12 months in advance. OneDistrict admin will check senior artist availability and confirm your date.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: TestColors.navy,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Select Event Date (12 Month Range)
                  const Text('Select Event Date (Next 12 Months)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _select12MonthDate(context),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TestColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TestColors.navy, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.event_available_rounded, color: TestColors.navy),
                          const SizedBox(width: 10),
                          Text(
                            formattedDate,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: TestColors.navy),
                          ),
                          const Spacer(),
                          const Text('Change Date', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.navy)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Select Event Time
                  const Text('Select Event Start Time',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _selectEventTime(context),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: TestColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TestColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time_rounded, color: TestColors.navy),
                          const SizedBox(width: 10),
                          Text(
                            formattedTime,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: TestColors.black),
                          ),
                          const Spacer(),
                          const Text('Change Time', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: TestColors.navy)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Event Type
                  const Text('Event Type', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _eventTypes.map((type) {
                      final isSelected = _eventType == type;
                      return ChoiceChip(
                        label: Text(type),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) setState(() => _eventType = type);
                        },
                        selectedColor: TestColors.navy,
                        backgroundColor: TestColors.white,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : TestColors.black,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                        ),
                        side: BorderSide(color: isSelected ? TestColors.navy : TestColors.cardBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Package Selection
                  const Text('Select Bridal Package', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  ..._packages.map((pkg) {
                    final isSelected = _selectedPackage == pkg;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: TestColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isSelected ? TestColors.navy : TestColors.cardBorder, width: isSelected ? 1.5 : 1.0),
                      ),
                      child: RadioListTile<String>(
                        title: Text(pkg, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                        value: pkg,
                        groupValue: _selectedPackage,
                        activeColor: TestColors.navy,
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedPackage = val);
                        },
                      ),
                    );
                  }),
                  const SizedBox(height: 16),

                  // Reference Photos
                  const Text('Upload Reference Look / Dress Photos (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
                  const SizedBox(height: 8),
                  if (_referencePhotos.isNotEmpty) ...[
                    SizedBox(
                      height: 70,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _referencePhotos.length,
                        itemBuilder: (ctx, i) => Container(
                          margin: const EdgeInsets.only(right: 8),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: 70,
                                  height: 70,
                                  color: TestColors.navy.withValues(alpha: 0.1),
                                  child: const Icon(Icons.image, color: TestColors.navy),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => setState(() => _referencePhotos.removeAt(i)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                    child: const Icon(Icons.close, color: Colors.white, size: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_rounded, size: 16),
                        label: const Text('Camera', style: TextStyle(fontSize: 11)),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_rounded, size: 16),
                        label: const Text('Gallery', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Venue Address
                  const Text('Venue / Event Address', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TestColors.black)),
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
                        Expanded(child: Text(address, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                        TextButton(
                          onPressed: () => showLocationSelector(context),
                          child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Submit Request Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : () => _submitBridalRequest(context, address),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TestColors.navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text('Submit Bridal Reservation Request', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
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
  }
}
