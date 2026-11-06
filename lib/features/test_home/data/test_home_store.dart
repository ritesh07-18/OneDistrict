import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/data/test_service_catalog.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';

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
  final List<TestSupportChat> _supportChats = [];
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
          imageUrl: 'https://images.unsplash.com/photo-1533090161767-e6ffed986c88?w=500&auto=format&fit=crop&q=80',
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
  List<TestSupportChat> get supportChats => List.unmodifiable(_supportChats);
  List<CombinedServiceGroup> get combinedServiceGroups => List.unmodifiable(_combinedServiceGroups);
  bool get isLoading => _isLoading;

  List<TestSupportMessage> get customerSupportMessages {
    if (_supportChats.isEmpty) return const [];
    return _supportChats.first.messages;
  }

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
        _fetchTimeSlots(),
        _fetchBookings(),
        _fetchProfessionals(),
      ]);
    } catch (e) {
      debugPrint('Error initializing test store: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _fetchCategories() async {
    try {
      final res = await _supabase.from('service_categories').select().order('sort_order');
      _categories = (res as List).map((c) => TestCategoryItem(
        id: c['id'],
        name: c['name'],
        illustrationUrl: c['illustration_url'] ?? '',
        description: c['description'] ?? '',
        keywords: List<String>.from(c['keywords'] ?? []),
        isEnabled: c['is_enabled'] ?? true,
      )).toList();

      if (_categories.isEmpty) {
        _categories = TestHomeMockData.categories;
      }
    } catch (e) {
      debugPrint('Error fetching categories: $e');
      _categories = TestHomeMockData.categories;
    }
  }

  Future<void> _fetchTimeSlots() async {
    try {
      final res = await _supabase.from('service_time_slots').select().eq('is_enabled', true);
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

  Future<void> addCategoryWithSubServices(TestCategoryItem cat, List<TestSubService> subServices) async {
    try {
      final res = await _supabase.from('service_categories').insert({
        'name': cat.name,
        'description': cat.description,
        'illustration_url': cat.illustrationUrl,
        'is_enabled': cat.isEnabled,
      }).select().single();
      
      final catId = res['id'];
      
      for (final sub in subServices) {
        await _supabase.from('services').insert({
          'category_id': catId,
          'subcategory_name': sub.subcategoryName,
          'name': sub.name,
          'description': sub.description,
          'starting_price': sub.startingPrice,
          'is_enabled': sub.isEnabled,
        });
      }
    } catch (e) {
      debugPrint('Error inserting category/services to Supabase: $e');
    }

    _categories.insert(0, cat);
    TestServiceCatalog.addSubServicesBatch(cat.name, subServices);
    
    logActivity(
      adminUser: 'Founder Admin',
      action: 'Created New Category',
      details: 'Created category "${cat.name}" with ${subServices.length} sub-services.',
      recordId: cat.name,
    );
    notifyListeners();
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
      final catalogList = TestServiceCatalog.getSubServices(categoryName);
      if (catalogList.isNotEmpty) {
        final sub = catalogList.firstWhere((s) => s.id == serviceId, orElse: () => catalogList.first);
        final prevPrice = sub.startingPrice;
        sub.previousPrice = prevPrice;
        sub.startingPrice = newPrice;

        _priceHistory.insert(0, TestPriceHistoryEntry(
          serviceId: serviceId,
          serviceName: sub.name,
          previousPrice: prevPrice,
          newPrice: newPrice,
          changedBy: adminUser,
          timestamp: DateTime.now(),
          reason: reason,
        ));

        logActivity(
          adminUser: adminUser,
          action: 'Updated Price',
          details: 'Changed "${sub.name}" price from ₹${prevPrice.toStringAsFixed(0)} to ₹${newPrice.toStringAsFixed(0)}. Reason: $reason',
          recordId: serviceId,
        );
      }

      await _supabase.from('services').update({'starting_price': newPrice}).eq('id', serviceId);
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
        'address': {
          'address': booking.address,
          if (rawDetails['latitude'] != null) 'latitude': rawDetails['latitude'],
          if (rawDetails['longitude'] != null) 'longitude': rawDetails['longitude'],
        },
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
        status: newBooking['status'],
        isInspectionBooking: booking.isInspectionBooking,
        customerPhotos: booking.customerPhotos,
        procurementChoice: booking.procurementChoice,
        inspectionFee: booking.inspectionFee,
        paymentStatus: booking.paymentStatus,
      );

      _bookings.insert(0, updatedBooking);
      
      logActivity(
        adminUser: 'System Customer',
        action: 'Created Booking',
        details: 'Created new booking for ${booking.serviceName} at ${booking.address}',
        recordId: newBooking['id'],
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error adding booking to Supabase: $e');
      final fallbackBooking = TestBookingItem(
        id: 'BK-${(1000 + (DateTime.now().millisecondsSinceEpoch % 8999))}',
        serviceName: booking.serviceName,
        categoryName: booking.categoryName,
        imageUrl: booking.imageUrl,
        bookingDate: booking.bookingDate,
        timeSlot: booking.timeSlot,
        address: booking.address,
        price: booking.price,
        status: 'awaiting_approval',
        isInspectionBooking: booking.isInspectionBooking,
        customerPhotos: booking.customerPhotos,
        procurementChoice: booking.procurementChoice,
        inspectionFee: booking.inspectionFee,
        paymentStatus: booking.paymentStatus,
      );
      _bookings.insert(0, fallbackBooking);
      notifyListeners();
    }
  }

  Future<void> updateBookingStatus(String bookingId, String newStatus, {String adminUser = 'Founder Admin', String? notes}) async {
    try {
      final b = getBookingById(bookingId);
      if (b != null) {
        b.status = newStatus;
        if (notes != null) b.inspectionNotes = notes;
      }
      
      await _supabase.from('service_bookings').update({
        'status': newStatus,
        if (notes != null) 'admin_notes': notes,
      }).eq('id', bookingId);

      logActivity(
        adminUser: adminUser,
        action: 'Updated Status',
        details: 'Changed status of booking $bookingId to "$newStatus"',
        recordId: bookingId,
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error updating booking status: $e');
    }
  }

  Future<void> assignProfessional(String bookingId, TestProfessional pro, {String adminUser = 'Founder Admin'}) async {
    try {
      final b = getBookingById(bookingId);
      if (b != null) {
        b.assignedProfessional = pro;
        b.status = 'professional_assigned';
      }

      await _supabase.from('service_bookings').update({
        'professional_id': pro.id,
        'status': 'professional_assigned',
      }).eq('id', bookingId);

      logActivity(
        adminUser: adminUser,
        action: 'Assigned Partner',
        details: 'Assigned ${pro.name} to booking $bookingId',
        recordId: bookingId,
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error assigning professional: $e');
    }
  }

  // --- Quotation & Review Workflows ---

  void submitReview(String bookingId, int rating, String reviewText) {
    final b = getBookingById(bookingId);
    if (b != null) {
      b.review = TestServiceReview(
        id: 'REV-${DateTime.now().millisecondsSinceEpoch}',
        bookingId: bookingId,
        rating: rating,
        reviewText: reviewText,
        createdAt: DateTime.now(),
      );
      notifyListeners();
    }
  }

  void respondToQuotation(String bookingId, bool isApproved) {
    final b = getBookingById(bookingId);
    if (b != null && b.quotation != null) {
      b.quotation!.status = isApproved ? 'Approved' : 'Rejected';
      if (isApproved) {
        b.status = 'in_progress';
      }
      notifyListeners();
    }
  }

  void respondToMaterialEstimate(String bookingId, String materialId, bool isApproved) {
    final b = getBookingById(bookingId);
    if (b != null) {
      final idx = b.materials.indexWhere((m) => m.id == materialId);
      if (idx >= 0) {
        b.materials[idx].status = isApproved ? 'approved' : 'rejected';
        notifyListeners();
      }
    }
  }

  void submitQuotation(String bookingId, TestQuotation quotation) {
    final b = getBookingById(bookingId);
    if (b != null) {
      b.quotation = quotation;
      b.status = 'quotation_submitted';
      notifyListeners();
    }
  }

  void submitMaterialEstimate(String bookingId, TestBookingMaterialItem item) {
    final b = getBookingById(bookingId);
    if (b != null) {
      b.materials.add(item);
      notifyListeners();
    }
  }

  // --- Live Support Chat Operations ---

  void sendCustomerSupportMessage({required String messageText, String? bookingId}) {
    final user = _supabase.auth.currentUser;
    final userName = user?.userMetadata?['name']?.toString() ?? 'Customer User';
    final userPhone = user?.email ?? '+91 7398500509';

    if (_supportChats.isEmpty) {
      _supportChats.add(TestSupportChat(
        id: 'CHAT-${DateTime.now().millisecondsSinceEpoch}',
        userId: user?.id ?? 'usr_1',
        userName: userName,
        userPhone: userPhone,
        bookingId: bookingId,
        status: 'open',
        lastMessage: messageText,
        lastMessageTime: DateTime.now(),
        unreadAdminCount: 1,
        unreadUserCount: 0,
        messages: [],
      ));
    }

    final chat = _supportChats.first;
    chat.lastMessage = messageText;
    chat.lastMessageTime = DateTime.now();
    chat.unreadAdminCount += 1;
    if (bookingId != null) chat.bookingId = bookingId;

    chat.messages.add(TestSupportMessage(
      id: 'MSG-${DateTime.now().microsecondsSinceEpoch}',
      chatId: chat.id,
      senderType: 'customer',
      senderId: user?.id ?? 'usr_1',
      senderName: userName,
      messageText: messageText,
      isRead: false,
      timestamp: DateTime.now(),
    ));

    notifyListeners();
  }

  void sendAdminSupportReply({
    required String chatId,
    required String replyText,
    required String adminUser,
  }) {
    final idx = _supportChats.indexWhere((c) => c.id == chatId);
    if (idx >= 0) {
      final chat = _supportChats[idx];
      chat.lastMessage = replyText;
      chat.lastMessageTime = DateTime.now();
      chat.unreadAdminCount = 0;
      chat.unreadUserCount += 1;

      chat.messages.add(TestSupportMessage(
        id: 'MSG-${DateTime.now().microsecondsSinceEpoch}',
        chatId: chatId,
        senderType: 'admin',
        senderId: 'admin_1',
        senderName: adminUser,
        messageText: replyText,
        isRead: true,
        timestamp: DateTime.now(),
      ));

      logActivity(
        adminUser: adminUser,
        action: 'Replied to Support Chat',
        details: 'Sent reply to customer ${chat.userName}',
        recordId: chatId,
      );

      notifyListeners();
    }
  }

  void markChatReadByAdmin(String chatId) {
    final idx = _supportChats.indexWhere((c) => c.id == chatId);
    if (idx >= 0) {
      _supportChats[idx].unreadAdminCount = 0;
      notifyListeners();
    }
  }

  void toggleChatStatus(String chatId, String newStatus) {
    final idx = _supportChats.indexWhere((c) => c.id == chatId);
    if (idx >= 0) {
      _supportChats[idx].status = newStatus;
      notifyListeners();
    }
  }

  void logActivity({
    required String adminUser,
    required String action,
    required String details,
    String? recordId,
  }) {
    final entry = TestActivityLogEntry(
      id: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      adminUser: adminUser,
      action: action,
      details: details,
      timestamp: DateTime.now(),
      relatedRecordId: recordId,
    );
    _activityLogs.insert(0, entry);
    notifyListeners();
  }
}
