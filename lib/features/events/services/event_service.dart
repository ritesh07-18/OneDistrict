import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/event_models.dart';

/// Single source of truth for the Events & Tickets engine.
///
/// All reads/writes go through Supabase tables and SECURITY DEFINER RPCs that
/// enforce authentication, admin-only operations, atomic inventory and
/// double-scan-safe redemption. Never store a service-role key in this app.
class EventService {
  static const String _adminEmail = '7398500509@onedistrict.app';

  static bool isAdmin(User? user) {
    return (user?.userMetadata?['is_admin'] == true) ||
        (user?.email ?? '') == _adminEmail;
  }

  // --------------------------------------------------------------------
  // PUBLIC / USER
  // --------------------------------------------------------------------

  /// All published events (guest visible).
  static Future<List<Event>> fetchActiveEvents() async {
    final data = await Supabase.instance.client
        .from('events')
        .select()
        .eq('status', 'active')
        .order('event_date', ascending: true);
    return _mapEvents(data);
  }

  /// Single event by id (users can also read events they have booked).
  static Future<Event> fetchEvent(String eventId) async {
    final row = await Supabase.instance.client
        .from('events')
        .select()
        .eq('id', eventId)
        .maybeSingle();
    if (row == null) throw EventException('EVENT_NOT_FOUND', 'Event not found');
    return Event.fromMap(Map<String, dynamic>.from(row));
  }

  /// Active ticket types for an event, already sorted.
  static Future<List<EventTicketType>> fetchTicketTypes(String eventId) async {
    final data = await Supabase.instance.client
        .from('event_ticket_types')
        .select()
        .eq('event_id', eventId)
        .order('sort_order', ascending: true);
    return data
        .map((e) => EventTicketType.fromMap(Map<String, dynamic>.from(e)))
        .where((t) => t.active)
        .toList();
  }

  static Future<EventPaymentSettings> fetchPaymentSettings(String eventId) async {
    final row = await Supabase.instance.client
        .from('event_payment_settings')
        .select()
        .eq('event_id', eventId)
        .maybeSingle();
    return EventPaymentSettings.fromMap(
        row == null ? null : Map<String, dynamic>.from(row));
  }

  /// Creates a booking + individual tickets atomically in the database.
  /// Returns the created [Booking].
  static Future<Booking> createBooking({
    required String eventId,
    required String customerName,
    required String mobile,
    required String email,
    required String paymentMethod,
    required Map<String, int> quantities, // ticket_type_id -> qty
  }) async {
    final items = quantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'ticket_type_id': e.key, 'qty': e.value})
        .toList();
    if (items.isEmpty) throw EventException('NO_TICKETS_SELECTED', 'No tickets selected');

    final res = await _rpc('event_create_booking', {
      'p_event_id': eventId,
      'p_customer_name': customerName,
      'p_mobile': mobile,
      'p_email': email,
      'p_payment_method': paymentMethod,
      'p_items': items,
    });
    if (res is! Map || res.isEmpty) {
      throw EventException('BOOKING_CREATE_FAILED', 'Booking could not be created');
    }
    final bookingId = res['booking_id']?.toString() ?? '';
    return fetchBooking(bookingId);
  }

  /// Customer marks payment as submitted (booking is NOT self-confirmed —
  /// admin must verify before the booking becomes confirmed).
  static Future<void> submitPayment(String bookingId, {String paymentRef = ''}) async {
    await _rpc('event_submit_payment', {
      'p_booking_id': bookingId,
      'p_payment_ref': paymentRef,
    });
  }

  static Future<Booking> fetchBooking(String bookingId) async {
    final row = await Supabase.instance.client
        .from('bookings')
        .select('*, booking_items(*), tickets(*, ticket_types:ticket_type_id(*)), events:event_id(*)')
        .eq('id', bookingId)
        .maybeSingle();
    if (row == null) throw EventException('BOOKING_NOT_FOUND', 'Booking not found');
    return Booking.fromMap(Map<String, dynamic>.from(row));
  }

  /// Bookings for the signed-in user (own bookings only via RLS).
  static Future<List<Booking>> fetchMyBookings() async {
    final data = await Supabase.instance.client
        .from('bookings')
        .select('*, booking_items(*), tickets(*, ticket_types:ticket_type_id(*)), events:event_id(*)')
        .order('created_at', ascending: false);
    return data.map((e) => Booking.fromMap(Map<String, dynamic>.from(e))).toList();
  }

  /// All tickets belonging to the signed-in user (RSL restricts to own rows).
  static Future<List<Ticket>> fetchMyTickets() async {
    final data = await Supabase.instance.client
        .from('tickets')
        .select(
            '*, events:event_id(*), ticket_types:ticket_type_id(*), bookings:booking_id(booking_no, booking_status, payment_status)')
        .order('created_at', ascending: false);
    return data.map((e) => Ticket.fromMap(Map<String, dynamic>.from(e))).toList();
  }

  // --------------------------------------------------------------------
  // ADMIN — EVENTS / TICKET TYPES / PAYMENT SETTINGS
  // --------------------------------------------------------------------

  static Future<List<Event>> fetchAllEvents() async {
    final data = await Supabase.instance.client
        .from('events')
        .select()
        .order('event_date', ascending: false);
    return _mapEvents(data);
  }

  static Future<Event> saveEvent({
    String? eventId,
    required String eventCode,
    required String name,
    required String type,
    required String bannerImage,
    required String description,
    required String venueName,
    required String venueAddress,
    required String location,
    String? eventDate,
    String? startTime,
    String? endTime,
    required String organizerName,
    required String organizerContact,
    required String status,
    required bool featuredOnHome,
    required int maxTicketsPerOrder,
  }) async {
    final res = await _rpc('event_upsert_event', {
      'p_event_id': eventId,
      'p_event_code': eventCode,
      'p_event_name': name,
      'p_event_type': type,
      'p_banner_image': bannerImage,
      'p_description': description,
      'p_venue_name': venueName,
      'p_venue_address': venueAddress,
      'p_location': location,
      'p_event_date': eventDate,
      'p_start_time': startTime,
      'p_end_time': endTime,
      'p_organizer_name': organizerName,
      'p_organizer_contact': organizerContact,
      'p_status': status,
      'p_featured_on_home': featuredOnHome,
      'p_max_tickets_per_order': maxTicketsPerOrder,
    });
    if (res is! Map) throw EventException('EVENT_SAVE_FAILED', 'Could not save event');
    return Event.fromMap(Map<String, dynamic>.from(res));
  }

  static Future<void> setEventStatus(String eventId, String status) async {
    await _rpc('event_set_event_status', {'p_event_id': eventId, 'p_status': status});
  }

  static Future<void> deleteEvent(String eventId) async {
    await _rpc('event_delete_event', {'p_event_id': eventId});
  }

  static Future<List<EventTicketType>> fetchAllTicketTypes(String eventId) async {
    final data = await Supabase.instance.client
        .from('event_ticket_types')
        .select()
        .eq('event_id', eventId)
        .order('sort_order', ascending: true);
    return data
        .map((e) => EventTicketType.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<EventTicketType> saveTicketType({
    String? ticketTypeId,
    required String eventId,
    required String name,
    required String description,
    required double price,
    required String ageRule,
    required int totalQuantity,
    required int maxPerOrder,
    required bool active,
    required int sortOrder,
  }) async {
    final res = await _rpc('event_upsert_ticket_type', {
      'p_ticket_type_id': ticketTypeId,
      'p_event_id': eventId,
      'p_name': name,
      'p_description': description,
      'p_price': price,
      'p_age_rule': ageRule,
      'p_total_quantity': totalQuantity,
      'p_max_per_order': maxPerOrder,
      'p_active': active,
      'p_sort_order': sortOrder,
    });
    if (res is! Map) throw EventException('TICKET_TYPE_SAVE_FAILED', 'Could not save ticket type');
    return EventTicketType.fromMap(Map<String, dynamic>.from(res));
  }

  /// Quick admin price change — re-uses the same upsert RPC as the full
  /// ticket type form so every other field and stat is preserved.
  static Future<EventTicketType> changeTicketTypePrice(
      EventTicketType tt, double price) {
    return saveTicketType(
      ticketTypeId: tt.id,
      eventId: tt.eventId,
      name: tt.name,
      description: tt.description,
      price: price,
      ageRule: tt.ageRule,
      totalQuantity: tt.totalQuantity,
      maxPerOrder: tt.maxPerOrder,
      active: tt.active,
      sortOrder: tt.sortOrder,
    );
  }

  static Future<void> setTicketTypeStatus(String ticketTypeId, bool active) async {
    await _rpc('event_set_ticket_type_status', {
      'p_ticket_type_id': ticketTypeId,
      'p_active': active,
    });
  }

  static Future<void> deleteTicketType(String ticketTypeId) async {
    await _rpc('event_delete_ticket_type', {'p_ticket_type_id': ticketTypeId});
  }

  static Future<void> savePaymentSettings({
    required String eventId,
    required String paymentMethod,
    required String upiId,
    required String upiQrImage,
    required String bankDetails,
    required String instructions,
    required bool gatewayEnabled,
    required String gatewayProvider,
    required String gatewayMerchantId,
  }) async {
    await _rpc('event_save_payment_settings', {
      'p_event_id': eventId,
      'p_payment_method': paymentMethod,
      'p_upi_id': upiId,
      'p_upi_qr_image': upiQrImage,
      'p_bank_details': bankDetails,
      'p_instructions': instructions,
      'p_gateway_enabled': gatewayEnabled,
      'p_gateway_provider': gatewayProvider,
      'p_gateway_merchant_id': gatewayMerchantId,
    });
  }

  // --------------------------------------------------------------------
  // ADMIN — BOOKINGS / TICKETS
  // --------------------------------------------------------------------

  static Future<List<Booking>> fetchAllBookings({
    String? eventId,
    String? bookingStatus,
    String? paymentStatus,
    String? query,
  }) async {
    var q = Supabase.instance.client
        .from('bookings')
        .select('*, booking_items(*), tickets(*, ticket_types:ticket_type_id(*)), events:event_id(*)');
    if (eventId != null && eventId.isNotEmpty) q = q.eq('event_id', eventId);
    if (bookingStatus != null && bookingStatus.isNotEmpty) {
      q = q.eq('booking_status', bookingStatus);
    }
    if (paymentStatus != null && paymentStatus.isNotEmpty) {
      q = q.eq('payment_status', paymentStatus);
    }
    if (query != null && query.trim().isNotEmpty) {
      q = q.or('booking_no.ilike.%${query.trim()}%,customer_name.ilike.%${query.trim()}%,mobile.ilike.%${query.trim()}%');
    }
    final data = await q.order('created_at', ascending: false);
    return data.map((e) => Booking.fromMap(Map<String, dynamic>.from(e))).toList();
  }

  static Future<List<Ticket>> fetchAllTickets({
    String? eventId,
    String? query,
    int limit = 300,
  }) async {
    var q = Supabase.instance.client
        .from('tickets')
        .select(
            '*, events:event_id(*), ticket_types:ticket_type_id(*), bookings:booking_id(booking_no, booking_status, payment_status, customer_name, mobile)');
    if (eventId != null && eventId.isNotEmpty) q = q.eq('event_id', eventId);
    if (query != null && query.trim().isNotEmpty) {
      q = q.or('ticket_no.ilike.%${query.trim()}%');
    }
    final data = await q.order('created_at', ascending: false).limit(limit);
    var tickets = data
        .map((e) => Ticket.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    // Client-side secondary filter for booking id / customer / mobile matches.
    if (query != null && query.trim().isNotEmpty) {
      final needle = query.trim().toLowerCase();
      tickets = tickets
          .where((t) =>
              t.bookingNo.toLowerCase().contains(needle) ||
              t.customerName.toLowerCase().contains(needle))
          .toList();
    }
    return tickets;
  }

  static Future<void> confirmBooking({
    required String bookingId,
    required bool verifyPayment,
    required bool confirm,
  }) async {
    await _rpc('event_confirm_booking', {
      'p_booking_id': bookingId,
      'p_verify_payment': verifyPayment,
      'p_confirm': confirm,
    });
  }

  static Future<void> cancelBooking(String bookingId) async {
    await _rpc('event_cancel_booking', {'p_booking_id': bookingId});
  }

  static Future<void> refundBooking(String bookingId) async {
    await _rpc('event_refund_booking', {'p_booking_id': bookingId});
  }

  // --------------------------------------------------------------------
  // ADMIN — SCANNER
  // --------------------------------------------------------------------

  /// Read-only lookup of a QR value (validated against the selected event
  /// when [eventId] is provided). Never changes state.
  static Future<ScanTicketResult> lookupQr(String qrValue, {String? eventId}) async {
    final res = await _rpc('event_lookup_qr', {
      'p_qr_value': qrValue.trim(),
      'p_event_id': eventId,
    });
    if (res is! Map) {
      return const ScanTicketResult(result: 'invalid', message: 'This ticket could not be verified.');
    }
    return ScanTicketResult.fromMap(Map<String, dynamic>.from(res));
  }

  /// Atomic redemption. Exactly one concurrent scanner wins; all others get
  /// `already_used`.
  static Future<ScanTicketResult> markTicketUsed(String ticketId) async {
    final res = await _rpc('event_mark_ticket_used', {'p_ticket_id': ticketId});
    if (res is! Map) {
      return const ScanTicketResult(result: 'invalid', message: 'This ticket could not be verified.');
    }
    return ScanTicketResult.fromMap(Map<String, dynamic>.from(res));
  }

  // --------------------------------------------------------------------
  // ADMIN — STATS & REPORTS
  // --------------------------------------------------------------------

  static Future<Map<String, dynamic>> dashboardStats() async {
    final res = await _rpc('event_admin_dashboard_stats', const {});
    if (res is! Map) return {};
    return Map<String, dynamic>.from(res);
  }

  static Future<Map<String, dynamic>> reports({String? eventId, String? from, String? to}) async {
    final res = await _rpc('event_admin_reports', {
      'p_event_id': eventId,
      'p_from': from,
      'p_to': to,
    });
    if (res is! Map) return {};
    return Map<String, dynamic>.from(res);
  }

  // --------------------------------------------------------------------
  // HELPERS
  // --------------------------------------------------------------------

  static List<Event> _mapEvents(List<dynamic> data) {
    return data
        .map((e) => Event.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<dynamic> _rpc(String fn, Map<String, dynamic> params) async {
    try {
      return await Supabase.instance.client.rpc(fn, params: params);
    } catch (e) {
      final raw = e.toString();
      final code = knownErrorCodes.firstWhere(raw.contains, orElse: () => 'EVENT_ERROR');
      throw EventException(code, raw);
    }
  }

  static const List<String> knownErrorCodes = [
    'LOGIN_REQUIRED',
    'NO_TICKETS_SELECTED',
    'EVENT_NOT_FOUND',
    'EVENT_NOT_AVAILABLE',
    'EVENT_CODE_REQUIRED',
    'EVENT_CODE_EXISTS',
    'EVENT_HAS_BOOKINGS',
    'TICKET_TYPE_NOT_FOUND',
    'TICKET_TYPE_UNAVAILABLE',
    'TICKET_TYPE_HAS_SOLD',
    'WRONG_EVENT_TICKET_TYPE',
    'MAX_PER_ORDER',
    'MAX_TICKETS_PER_ORDER',
    'SOLD_OUT',
    'BOOKING_NOT_FOUND',
    'BOOKING_CREATE_FAILED',
    'INVALID_PAYMENT_STATUS',
    'INVALID_BOOKING_STATUS',
    'INVALID_TRANSITION',
    'UNAUTHORIZED',
    'INVALID_STATUS',
  ];
}

/// Typed exception whose [code] maps to a friendly message in the UI.
class EventException implements Exception {
  final String code;
  final String raw;
  const EventException(this.code, this.raw);

  @override
  String toString() => 'EventException($code)';
}