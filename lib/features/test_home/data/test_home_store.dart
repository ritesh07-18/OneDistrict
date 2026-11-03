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
  final List<TestActivityLogEntry> _activityLogs = [];
  final List<TestCoupon> _coupons = [];
  final List<TestPriceHistoryEntry> _priceHistory = [];
  bool _isLoading = true;

  List<TestCategoryItem> get categories => List.unmodifiable(_categories);
  List<TestBookingItem> get bookings => List.unmodifiable(_bookings);
  List<TestProfessional> get professionals => List.unmodifiable(_professionals);
  List<TestActivityLogEntry> get activityLogs => List.unmodifiable(_activityLogs);
  List<TestCoupon> get coupons => List.unmodifiable(_coupons);
  List<TestPriceHistoryEntry> get priceHistory => List.unmodifiable(_priceHistory);
  bool get isLoading => _isLoading;

  Future<void> _initializeStore() async {
    _isLoading = true;
    notifyListeners();

    try {
      await Future.wait([
        _fetchCategories(),
        _fetchBookings(),
        _fetchProfessionals(),
      ]);

      // Seed fallback mock categories if empty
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
          serviceName: svc?['name'] ?? 'Unknown Service',
          categoryName: cat?['name'] ?? 'Unknown Category',
          imageUrl: '',
          bookingDate: b['preferred_date'] != null ? DateTime.parse(b['preferred_date']) : DateTime.now(),
          timeSlot: b['preferred_time'] ?? '',
          price: (b['price_snapshot'] as num?)?.toDouble() ?? 0.0,
          status: b['status'] ?? 'Pending',
          address: b['address']?['address'] ?? 'Unknown Address',
          assignedProfessional: pro != null ? TestProfessional(
            id: pro['id'],
            name: pro['name'],
            phone: pro['phone'],
            avatarUrl: '',
            specialization: '',
            rating: (pro['rating'] as num?)?.toDouble() ?? 5.0,
            completedJobs: pro['jobs_completed'] ?? 0,
          ) : null,
        );
      }).toList();
    } catch (e) {
      debugPrint('Error fetching bookings: $e');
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
        specialization: '',
        rating: (p['rating'] as num?)?.toDouble() ?? 5.0,
        completedJobs: p['jobs_completed'] ?? 0,
      )).toList();
    } catch (e) {
      debugPrint('Error fetching professionals: $e');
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
      if (user == null) throw Exception('Not logged in');

      final newBooking = await _supabase.from('service_bookings').insert({
        'booking_reference': 'BKG-${DateTime.now().millisecondsSinceEpoch}',
        'customer_id': user.id,
        'service_id': rawDetails['service_id'], // Need this mapping later
        'address': {'address': booking.address},
        'preferred_date': rawDetails['preferred_date'] ?? DateTime.now().toIso8601String().split('T')[0],
        'preferred_time': booking.timeSlot,
        'customer_description': rawDetails['description'],
        'status': 'pending_admin_approval',
        'price_snapshot': booking.price,
      }).select().single();
      
      final updatedBooking = TestBookingItem(
        id: newBooking['id'],
        serviceName: booking.serviceName,
        categoryName: booking.categoryName,
        imageUrl: booking.imageUrl,
        bookingDate: booking.bookingDate,
        timeSlot: booking.timeSlot,
        address: booking.address,
        price: booking.price,
        status: 'pending_admin_approval',
        answers: booking.answers,
        isInspectionBooking: booking.isInspectionBooking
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
      rethrow;
    }
  }

  Future<void> updateBookingStatus(String bookingId, String newStatus, {String adminUser = 'System'}) async {
    try {
      await _supabase.from('service_bookings').update({'status': newStatus}).eq('id', bookingId);
      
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
    } catch (e) {
      debugPrint('Error updating booking status: $e');
    }
  }

  Future<void> assignProfessional(String bookingId, TestProfessional professional, {String adminUser = 'Admin'}) async {
    try {
      await _supabase.from('service_bookings').update({
        'assigned_professional_id': professional.id,
        'status': 'worker_assigned'
      }).eq('id', bookingId);
      
      final idx = _bookings.indexWhere((b) => b.id == bookingId);
      if (idx >= 0) {
        _bookings[idx].assignedProfessional = professional;
        _bookings[idx].status = 'worker_assigned';
      }

      logActivity(
        adminUser: adminUser,
        action: 'Assigned Partner',
        details: 'Assigned ${professional.name} to booking $bookingId.',
        recordId: bookingId,
      );
      notifyListeners();
    } catch (e) {
      debugPrint('Error assigning professional: $e');
    }
  }

  void attachQuotation(String bookingId, TestQuotation quotation, {String adminUser = 'Partner'}) {
      // Mocked for MVP
  }

  void approveQuotation(String bookingId, {String adminUser = 'Customer'}) {
      // Mocked for MVP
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
