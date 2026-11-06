import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/config/supabase_config.dart';
import 'package:onedistrict/core/services/razorpay_checkout.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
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
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedImages = [];
  int _selectedSlotIndex = 0;
  bool _isProcessingPayment = false;

  late final List<String> _quickProblemTags;

  @override
  void initState() {
    super.initState();
    final cat = widget.categoryName.toLowerCase();
    if (cat == 'plumbing') {
      _quickProblemTags = [
        'Water Leakage',
        'Drain Blockage',
        'Low Water Pressure',
        'Pipe Burst / Leak',
        'Flush Tank Problem',
        'General Plumbing Issue',
      ];
    } else if (cat == 'carpentry') {
      _quickProblemTags = [
        'Door Jammed / Misaligned',
        'Broken Chair / Furniture Leg',
        'Cabinet Hinge Loose',
        'Lock Latch Faulty',
        'Drawer Slide Jammed',
        'Bed Frame Creaking',
      ];
    } else {
      _quickProblemTags = [
        'Sparking & Smell',
        'No Power Supply',
        'Water Leakage',
        'Strange Noise',
        'Tripping MCB',
        'General Fault',
      ];
    }
  }

  @override
  void dispose() {
    _problemController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
      );
      if (image != null) {
        setState(() {
          _selectedImages.add(image);
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  void _showImageSourceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: TestColors.navy),
                title: const Text('Open Camera', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: TestColors.navy),
                title: const Text('Select from Gallery', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _proceedWithBooking(BuildContext context, String address) {
    if (_problemController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please describe the problem before proceeding.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final problemDesc = _problemController.text.trim();
    final timeSlots = TestHomeStore.instance.timeSlots;
    final selectedSlotName = timeSlots.isNotEmpty && _selectedSlotIndex < timeSlots.length
        ? timeSlots[_selectedSlotIndex].slotName
        : '10:00 AM - 12:00 PM';

    setState(() => _isProcessingPayment = true);

    // If Razorpay Key is configured, trigger Razorpay sheet
    if (razorpayKeyId.isNotEmpty) {
      final amountPaise = (widget.inspectionFee * 100).toInt();
      final options = {
        'key': razorpayKeyId,
        'amount': amountPaise,
        'name': 'OneDistrict',
        'description': '${widget.categoryName} Inspection Fee',
        'prefill': {
          'contact': '9876543210',
          'email': 'customer@onedistrict.app',
        }
      };

      RazorpayCheckout.open(
        options: options,
        onSuccess: (orderId, paymentId, signature) {
          _saveBookingToSupabase(context, address, problemDesc, selectedSlotName, paymentVerified: true, paymentId: paymentId);
        },
        onError: (code, message) {
          setState(() => _isProcessingPayment = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Payment cancelled or failed: $message')),
          );
        },
      );
    } else {
      // Razorpay test fallback
      _saveBookingToSupabase(context, address, problemDesc, selectedSlotName, paymentVerified: true);
    }
  }

  void _saveBookingToSupabase(
    BuildContext context,
    String address,
    String problemDesc,
    String slotName, {
    required bool paymentVerified,
    String? paymentId,
  }) {
    final newBooking = TestBookingItem(
      id: '',
      serviceName: '${widget.categoryName} Inspection Visit',
      categoryName: widget.categoryName,
      imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=400&auto=format&fit=crop&q=80',
      bookingDate: DateTime.now(),
      timeSlot: slotName,
      address: address,
      price: widget.inspectionFee,
      status: 'awaiting_approval',
      isInspectionBooking: true,
      customerPhotos: _selectedImages.map((f) => f.path).toList(),
      paymentStatus: paymentVerified ? 'verified' : 'pending',
      inspectionFee: widget.inspectionFee,
    );

    final loc = Provider.of<UserLocationProvider>(context, listen: false).location;
    final rawDetails = {
      'service_id': '00000000-0000-0000-0000-000000000000',
      'preferred_date': DateTime.now().toIso8601String().split('T')[0],
      'description': problemDesc,
      if (loc != null) ...{
        'latitude': loc.latitude,
        'longitude': loc.longitude,
      },
    };

    TestHomeStore.instance.addBooking(newBooking, rawDetails);

    setState(() => _isProcessingPayment = false);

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
          'Your ${widget.categoryName} inspection request has been submitted. OneDistrict admin will review and assign a certified partner shortly.',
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

    final timeSlots = TestHomeStore.instance.timeSlots;

    return Scaffold(
      backgroundColor: TestColors.background,
      appBar: AppBar(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Book ${widget.categoryName} Inspection',
          style: const TextStyle(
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
                          'Inspection Fee: ₹${widget.inspectionFee.toStringAsFixed(0)}',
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

            // Describe the Problem (REQUIRED)
            Row(
              children: const [
                Text(
                  'Describe the Problem',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: TestColors.black,
                  ),
                ),
                Text(
                  ' *',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                ),
              ],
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
                    'Explain what issues you are facing in detail (e.g., door misaligned, cabinet hinge broken, bed frame creaking)...',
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

            // Upload Photo Section
            const Text(
              'Upload Photo of Issue (Optional)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: TestColors.black,
              ),
            ),
            const SizedBox(height: 8),

            // Selected Images Preview Row
            if (_selectedImages.isNotEmpty) ...[
              SizedBox(
                height: 80,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedImages.length,
                  itemBuilder: (ctx, i) => Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 80,
                            height: 80,
                            color: TestColors.navy.withValues(alpha: 0.1),
                            child: const Icon(Icons.image, color: TestColors.navy),
                          ),
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedImages.removeAt(i);
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close, color: Colors.white, size: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            GestureDetector(
              onTap: () => _showImageSourceSheet(context),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: TestColors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedImages.isNotEmpty
                        ? TestColors.navy
                        : TestColors.cardBorder,
                    width: _selectedImages.isNotEmpty ? 1.5 : 1.0,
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
                        _selectedImages.isNotEmpty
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
                            _selectedImages.isNotEmpty
                                ? '${_selectedImages.length} Photo(s) Attached'
                                : 'Take a Photo or Upload from Gallery',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: TestColors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Helps partner prepare exact spare tools before arrival',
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

            // Service Location Confirmation
            const Text(
              'Confirmed Service Address',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: TestColors.black,
              ),
            ),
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
                  TextButton(
                    onPressed: () => showLocationSelector(context),
                    style: TextButton.styleFrom(foregroundColor: TestColors.navy),
                    child: const Text('Change', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Select Inspection Time Slot
            const Text(
              'Select Preferred Time Slot',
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

            // Fee Summary & Razorpay Pay Button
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
                    onPressed: _isProcessingPayment
                        ? null
                        : () => _proceedWithBooking(context, address),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TestColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isProcessingPayment
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'Pay & Book Visit',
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
