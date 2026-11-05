import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';

class TestHomeStore extends ChangeNotifier {
  static final TestHomeStore instance = TestHomeStore._();

  final _supabase = Supabase.instance.client;

  TestHomeStore._() {
    _initializeStore();
  }

  List<TestCategoryItem> _categories = [];
  List<TestBookingItem> _bookings = [];
  List<TestProfessional> _professionals = [];
  List<ServiceTimeSlot> _timeSlots = [];
  final List<CartItem> _cartItems = [];
  final List<TestActivityLogEntry> _activityLogs = [];
  final List<TestCoupon> _coupons = [];
  final List<TestPriceHistoryEntry> _priceHistory = [];
  bool _isLoading = true;

  final List<CombinedServiceGroup> _combinedServiceGroups = const [
    CombinedServiceGroup(
      id: 'grp_repairs',
      title: 'Home repairs',
      items: [
        CombinedServiceCardItem(
          id: 'card_elec',
          name: 'Electrician',
          imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Electrician',
        ),
        CombinedServiceCardItem(
          id: 'card_plumb',
          name: 'Plumber',
          imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Plumbing',
        ),
        CombinedServiceCardItem(
          id: 'card_carp',
          name: 'Carpenter',
          imageUrl: 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Carpentry',
        ),
      ],
    ),
    CombinedServiceGroup(
      id: 'grp_installation',
      title: 'Home installation',
      items: [
        CombinedServiceCardItem(
          id: 'card_furn_ass',
          name: 'Furniture Assembly',
          imageUrl: 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Carpentry',
          targetServiceId: 'carp_4',
        ),
        CombinedServiceCardItem(
          id: 'card_inv_inst',
          name: 'Inverter Installation',
          imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Electrician',
          targetServiceId: 'elec_6',
        ),
        CombinedServiceCardItem(
          id: 'card_geyser',
          name: 'Geyser Service & Repair',
          imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Plumbing',
        ),
        CombinedServiceCardItem(
          id: 'card_ikea',
          name: 'IKEA Furniture Assembly',
          imageUrl: 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Carpentry',
          targetServiceId: 'carp_4',
        ),
        CombinedServiceCardItem(
          id: 'card_fan_inst',
          name: 'Fan Installation',
          imageUrl: 'https://images.unsplash.com/photo-1541123437800-1bb1317badc2?w=500&auto=format&fit=crop&q=80',
          targetCategory: 'Electrician',
          targetServiceId: 'elec_2',
        ),
      ],
    ),
  ];

  List<TestCategoryItem> get categories => List.unmodifiable(_categories);
  List<TestBookingItem> get bookings => List.unmodifiable(_bookings);
  List<TestProfessional> get professionals => List.unmodifiable(_professionals);
  List<ServiceTimeSlot> get timeSlots => List.unmodifiable(_timeSlots);
  List<CartItem> get cartItems => List.unmodifiable(_cartItems);
  List<TestActivityLogEntry> get activityLogs => List.unmodifiable(_activityLogs);
  List<TestCoupon> get coupons => List.unmodifiable(_coupons);
  List<TestPriceHistoryEntry> get priceHistory => List.unmodifiable(_priceHistory);
  List<CombinedServiceGroup> get combinedServiceGroups => List.unmodifiable(_combinedServiceGroups);
  bool get isLoading => _isLoading;

  int get cartItemCount => _cartItems.fold(0, (sum, item) => sum + item.quantity);

  double get cartSubtotal =>
      _cartItems.fold(0.0, (sum, item) => sum + (item.service.startingPrice * item.quantity));

  int getQuantityInCart(String serviceId) {
    final idx = _cartItems.indexWhere((i) => i.service.id == serviceId);
    return idx >= 0 ? _cartItems[idx].quantity : 0;
  }

  void addToCart(TestSubService service) {
    final idx = _cartItems.indexWhere((i) => i.service.id == service.id);
    if (idx >= 0) {
      _cartItems[idx].quantity += 1;
    } else {
      _cartItems.add(CartItem(service: service, quantity: 1));
    }
    notifyListeners();
  }

  void removeFromCart(String serviceId) {
    _cartItems.removeWhere((i) => i.service.id == serviceId);
    notifyListeners();
  }

  void updateCartQuantity(String serviceId, int newQty) {
    if (newQty <= 0) {
      removeFromCart(serviceId);
      return;
    }
    final idx = _cartItems.indexWhere((i) => i.service.id == serviceId);
    if (idx >= 0) {
      _cartItems[idx].quantity = newQty;
      notifyListeners();
    }
  }

  void clearCart() {
    _cartItems.clear();
    notifyListeners();
  }

  Future<void> _initializeStore() async {
    _isLoading = true;
    notifyListeners();

    try {
      await Future.wait([
        _fetchCategories(),
        _fetchBookings(),
        _fetchProfessionals(),
        _fetchTimeSlots(),
      ]);

      if (_categories.isEmpty) {
        _categories.addAll(TestHomeMockData.categories);
      }
    } catch (e) {
      debugPrint('Error initializing TestHomeStore: $e');
      if (_categories.isEmpty) _categories.addAll(TestHomeMockData.categories);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await _initializeStore();
  }

  Future<void> _fetchCategories() async {
    try {
      final res = await _supabase
          .from('service_categories')
          .select()
          .order('display_order', ascending: true);
      
      _categories = (res as List).map((c) => TestCategoryItem(
        id: c['id'],
        name: c['name'],
        illustrationUrl: c['illustration_url'] ?? '',
        description: c['description'] ?? '',
        isEnabled: c['is_enabled'] ?? true,
      )).toList();
    } catch (e) {
      debugPrint('Error fetching categories: $e');
    }
  }

  Future<void> _fetchTimeSlots() async {
    try {
      final res = await _supabase
          .from('service_time_slots')
          .select()
          .eq('is_enabled', true)
          .order('display_order', ascending: true);

      _timeSlots = (res as List).map((s) => ServiceTimeSlot(
        id: s['id'].toString(),
        slotName: s['slot_name'],
        isEnabled: s['is_enabled'] ?? true,
      )).toList();
    } catch (e) {
      debugPrint('Error fetching time slots: $e');
      if (_timeSlots.isEmpty) {
        _timeSlots = const [
          ServiceTimeSlot(id: 's1', slotName: '10:00 AM - 12:00 PM'),
          ServiceTimeSlot(id: 's2', slotName: '12:00 PM - 02:00 PM'),
          ServiceTimeSlot(id: 's3', slotName: '02:00 PM - 04:00 PM'),
          ServiceTimeSlot(id: 's4', slotName: '04:00 PM - 06:00 PM'),
        ];
      }
    }
  }

  Future<void> _fetchBookings() async {
    try {
      final res = await _supabase
          .from('service_bookings')
          .select('*, service_professionals(*), services(name, category_id, service_categories(name))');
      
      _bookings = (res as List).map((b) {
        final svc = b['services'];
        final pro = b['service_professionals'];
        final cat = svc?['service_categories'];
        
        return TestBookingItem(
          id: b['id'],
          serviceName: svc?['name'] ?? 'Inspection & Repair Visit',
          categoryName: cat?['name'] ?? 'Electrician',
          imageUrl: '',
          bookingDate: b['preferred_date'] != null ? DateTime.parse(b['preferred_date']) : DateTime.now(),
          timeSlot: b['preferred_time'] ?? '',
          price: (b['price_snapshot'] as num?)?.toDouble() ?? 99.0,
          status: b['status'] ?? 'awaiting_approval',
          address: b['address']?['address'] ?? 'Civil Lines, Central District',
          customerPhotos: List<String>.from(b['customer_photos'] ?? []),
          completionPhotos: List<String>.from(b['completion_photos'] ?? []),
          procurementChoice: b['procurement_choice'] ?? 'electrician_provided',
          inspectionFee: (b['inspection_fee'] as num?)?.toDouble() ?? 99.0,
          paymentStatus: b['payment_status'] ?? 'verified',
          confirmedSlot: b['confirmed_slot'],
          assignedProfessional: pro != null ? TestProfessional(
            id: pro['id'],
            name: pro['name'],
            phone: pro['phone'],
            avatarUrl: '',
            specialization: 'Electrician & Safety Specialist',
            rating: (pro['rating'] as num?)?.toDouble() ?? 5.0,
            completedJobs: pro['jobs_completed'] ?? 0,
          ) : null,
        );
      }).toList();

      if (_bookings.isEmpty) {
        _bookings.addAll(TestHomeMockData.initialBookings);
      }
    } catch (e) {
      debugPrint('Error fetching bookings: $e');
      if (_bookings.isEmpty) {
        _bookings.addAll(TestHomeMockData.initialBookings);
      }
    }
  }

  Future<void> _fetchProfessionals() async {
    try {
      final res = await _supabase.from('service_professionals').select();
      _professionals = (res as List).map((p) => TestProfessional(
        id: p['id'],
        name: p['name'],
        phone: p['phone'],
        avatarUrl: '',
        specialization: 'Certified Electrician',
        rating: (p['rating'] as num?)?.toDouble() ?? 5.0,
        completedJobs: p['jobs_completed'] ?? 0,
      )).toList();
    } catch (e) {
      debugPrint('Error fetching professionals: $e');
    }
  }

  TestBookingItem? getBookingById(String id) {
    try {
      return _bookings.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }

  // --- Category & Service Availability Toggles ---

  bool isCategoryEnabled(String categoryName) {
    final cat = _categories.firstWhere(
      (c) => c.name.toLowerCase() == categoryName.toLowerCase(),
      orElse: () => TestCategoryItem(id: 'c', name: categoryName, illustrationUrl: '', description: '', isEnabled: true),
    );
    return cat.isEnabled;
  }

  Future<void> toggleCategoryEnabled(String categoryName, bool isEnabled, {String adminUser = 'Founder Admin'}) async {
    try {
      final cat = _categories.firstWhere((c) => c.name.toLowerCase() == categoryName.toLowerCase());
      if (cat.id != 'c') {
        await _supabase.from('service_categories').update({'is_enabled': isEnabled}).eq('id', cat.id);
      }
      cat.isEnabled = isEnabled;
      
      logActivity(
        adminUser: adminUser,
        action: isEnabled ? 'Enabled Category' : 'Disabled Category',
        details: 'Category "$categoryName" set to ${isEnabled ? "ON" : "OFF"}.',
        recordId: categoryName,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error toggling category: $e');
    }
  }

  Future<void> toggleServiceEnabled(String categoryName, String serviceId, bool isEnabled, {String adminUser = 'Founder Admin'}) async {
    try {
      await _supabase.from('services').update({'is_enabled': isEnabled}).eq('id', serviceId);
      logActivity(
        adminUser: adminUser,
        action: isEnabled ? 'Enabled Service' : 'Disabled Service',
        details: 'Service "$serviceId" set to ${isEnabled ? "ON" : "OFF"}.',
        recordId: serviceId,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error toggling service: $e');
    }
  }

  // --- Pricing Management ---

  Future<void> updateServicePrice(String categoryName, String serviceId, double newPrice, String reason, {String adminUser = 'Founder Admin'}) async {
    try {
      await _supabase.from('services').update({'starting_price': newPrice}).eq('id', serviceId);
      logActivity(
        adminUser: adminUser,
        action: 'Updated Price',
        details: 'Changed service $serviceId price to ₹${newPrice.toStringAsFixed(0)}. Reason: $reason',
        recordId: serviceId,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating price: $e');
    }
  }

  // --- Booking Operations ---

  Future<void> addBooking(TestBookingItem booking, Map<String, dynamic> rawDetails) async {
    try {
      final user = _supabase.auth.currentUser;

      final insertData = {
        'booking_reference': 'BKG-${DateTime.now().millisecondsSinceEpoch}',
        'customer_id': user?.id,
        'service_id': rawDetails['service_id'] != '00000000-0000-0000-0000-000000000000' ? rawDetails['service_id'] : null,
        'address': {'address': booking.address},
        'preferred_date': rawDetails['preferred_date'] ?? DateTime.now().toIso8601String().split('T')[0],
        'preferred_time': booking.timeSlot,
        'customer_description': rawDetails['description'],
        'status': 'awaiting_approval',
        'price_snapshot': booking.price,
        'procurement_choice': booking.procurementChoice,
        'customer_photos': booking.customerPhotos,
        'payment_status': booking.paymentStatus,
        'inspection_fee': booking.inspectionFee,
      };

      final newBooking = await _supabase.from('service_bookings').insert(insertData).select().single();
      
      final updatedBooking = TestBookingItem(
        id: newBooking['id'],
        serviceName: booking.serviceName,
        categoryName: booking.categoryName,
        imageUrl: booking.imageUrl,
        bookingDate: booking.bookingDate,
        timeSlot: booking.timeSlot,
        address: booking.address,
        price: booking.price,
        status: 'awaiting_approval',
        answers: booking.answers,
        isInspectionBooking: booking.isInspectionBooking,
        customerPhotos: booking.customerPhotos,
        procurementChoice: booking.procurementChoice,
        paymentStatus: booking.paymentStatus,
        inspectionFee: booking.inspectionFee,
      );

      _bookings.insert(0, updatedBooking);
      logActivity(
        adminUser: 'Customer App',
        action: 'New Booking Created',
        details: 'Booking ${updatedBooking.id} created for ${updatedBooking.serviceName} (₹${updatedBooking.price.toStringAsFixed(0)}).',
        recordId: updatedBooking.id,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error creating booking: $e');
      // Append locally for smooth user demo/offline fallback
      _bookings.insert(0, booking);
      notifyListeners();
    }
  }

  Future<void> updateBookingStatus(String bookingId, String newStatus, {String adminUser = 'System'}) async {
    try {
      await _supabase.from('service_bookings').update({'status': newStatus}).eq('id', bookingId);
    } catch (e) {
      debugPrint('Error updating booking status in DB: $e');
    }

    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      _bookings[idx].status = newStatus;
    }

    logActivity(
      adminUser: adminUser,
      action: 'Updated Booking Status',
      details: 'Booking $bookingId status changed to "$newStatus".',
      recordId: bookingId,
    );
    notifyListeners();
  }

  Future<void> assignProfessional(String bookingId, TestProfessional professional, {String adminUser = 'Admin'}) async {
    try {
      await _supabase.from('service_bookings').update({
        'assigned_professional_id': professional.id,
        'status': 'electrician_assigned'
      }).eq('id', bookingId);
    } catch (e) {
      debugPrint('Error assigning professional in DB: $e');
    }

    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      _bookings[idx].assignedProfessional = professional;
      _bookings[idx].status = 'electrician_assigned';
    }

    logActivity(
      adminUser: adminUser,
      action: 'Assigned Partner',
      details: 'Assigned ${professional.name} to booking $bookingId.',
      recordId: bookingId,
    );
    notifyListeners();
  }

  // --- Material Estimates ---

  Future<void> submitMaterialEstimate(String bookingId, List<TestBookingMaterialItem> items) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      _bookings[idx].materials = items;
      notifyListeners();
    }
  }

  Future<void> respondToMaterialEstimate(String bookingId, String materialId, String status) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      final matIdx = _bookings[idx].materials.indexWhere((m) => m.id == materialId);
      if (matIdx >= 0) {
        _bookings[idx].materials[matIdx].status = status;
        notifyListeners();
      }
    }
  }

  // --- Quotations ---

  Future<void> submitQuotation(String bookingId, TestQuotation quotation) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      _bookings[idx].quotation = quotation;
      _bookings[idx].status = 'quotation_submitted';
      notifyListeners();
    }
  }

  Future<void> respondToQuotation(String bookingId, String quotationId, String status) async {
    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0 && _bookings[idx].quotation != null) {
      _bookings[idx].quotation!.status = status == 'approved' ? 'Approved' : 'Rejected';
      _bookings[idx].status = status == 'approved' ? 'work_confirmed' : 'rejected';
      notifyListeners();
    }
  }

  // --- Reviews & Ratings ---

  Future<void> submitReview(String bookingId, int rating, String reviewText) async {
    final user = _supabase.auth.currentUser;
    try {
      await _supabase.from('service_reviews').insert({
        'booking_id': bookingId,
        'customer_id': user?.id,
        'rating': rating,
        'review_text': reviewText,
      });
    } catch (e) {
      debugPrint('Error saving review to DB: $e');
    }

    final idx = _bookings.indexWhere((b) => b.id == bookingId);
    if (idx >= 0) {
      _bookings[idx].review = TestServiceReview(
        id: 'REV-${DateTime.now().millisecondsSinceEpoch}',
        bookingId: bookingId,
        rating: rating,
        reviewText: reviewText,
        createdAt: DateTime.now(),
      );
      notifyListeners();
    }
  }

  void logActivity({required String adminUser, required String action, required String details, String? recordId}) {
    final entry = TestActivityLogEntry(
      id: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      adminUser: adminUser,
      action: action,
      details: details,
      timestamp: DateTime.now(),
      relatedRecordId: recordId,
    );
    _activityLogs.insert(0, entry);
  }
}
