/// Generic data models for the Events & Tickets engine.
///
/// Everything is driven from Supabase rows — no event name, price, date or
/// venue is ever hardcoded in the UI. Dandiya Night is just one event.
library;

// ---------------------------------------------------------------------------
// Shared formatting helpers
// ---------------------------------------------------------------------------

const List<String> _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String formatINR(num value) {
  final rounded = value.round();
  final negative = rounded < 0;
  final s = negative ? rounded.abs().toString() : rounded.toString();
  final sb = StringBuffer();
  if (rounded == 0) return '₹0';
  var body = s;
  if (body.length > 3) {
    final last3 = body.substring(body.length - 3);
    var rest = body.substring(0, body.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    body = '${parts.join(',')},$last3';
  }
  sb
    ..write(negative ? '-₹' : '₹')
    ..write(body);
  return sb.toString();
}

/// `2024-10-12` → `12 October 2024` (no year when identical to this year).
String formatEventDate(String? date, {bool withYear = false}) {
  if (date == null || date.isEmpty) return 'TBD';
  final d = DateTime.tryParse(date);
  if (d == null) return date;
  final now = DateTime.now();
  final showYear = withYear || d.year != now.year;
  return showYear
      ? '${d.day} ${_months[d.month - 1]} ${d.year}'
      : '${d.day} ${_months[d.month - 1]}';
}

/// `"19:00:00"` → `7:00 PM`.
String formatTime(String? time) {
  final t = time?.trim() ?? '';
  if (t.isEmpty) return '';
  final parts = t.split(':');
  if (parts.length < 2) return t;
  var hour = int.tryParse(parts[0]) ?? 0;
  final minute = parts[1].padLeft(2, '0');
  final period = hour >= 12 ? 'PM' : 'AM';
  hour = hour % 12;
  if (hour == 0) hour = 12;
  return '$hour:$minute $period';
}

String formatDateTime(DateTime? dt) {
  if (dt == null) return '';
  return '${dt.day} ${_months[dt.month - 1]} ${dt.year}, '
      '${dt.hour % 12 == 0 ? 12 : dt.hour % 12}:${dt.minute.toString().padLeft(2, '0')} '
      '${dt.hour >= 12 ? 'PM' : 'AM'}';
}

String maskMobile(String mobile) {
  if (mobile.isEmpty) return '';
  if (mobile.length <= 6) return '*' * mobile.length;
  return mobile.replaceRange(3, mobile.length - 2, '*' * 6);
}

// ---------------------------------------------------------------------------
// Event
// ---------------------------------------------------------------------------

class Event {
  final String id;
  final String eventCode;
  final String name;
  final String type;
  final String bannerImage;
  final String description;
  final String venueName;
  final String venueAddress;
  final String location;
  final String? eventDate;
  final String? startTime;
  final String? endTime;
  final String organizerName;
  final String organizerContact;
  final String status;
  final bool featuredOnHome;
  final int maxTicketsPerOrder;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;

  const Event({
    required this.id,
    required this.eventCode,
    required this.name,
    required this.type,
    required this.bannerImage,
    required this.description,
    required this.venueName,
    required this.venueAddress,
    required this.location,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.organizerName,
    required this.organizerContact,
    required this.status,
    required this.featuredOnHome,
    required this.maxTicketsPerOrder,
    this.latitude,
    this.longitude,
    this.createdAt,
  });

  factory Event.fromMap(Map<String, dynamic> map) {
    return Event(
      id: map['id']?.toString() ?? '',
      eventCode: map['event_code']?.toString() ?? '',
      name: map['event_name']?.toString() ?? '',
      type: map['event_type']?.toString() ?? 'other',
      bannerImage: map['banner_image']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      venueName: map['venue_name']?.toString() ?? '',
      venueAddress: map['venue_address']?.toString() ?? '',
      location: map['location']?.toString() ?? '',
      eventDate: map['event_date']?.toString(),
      startTime: map['start_time']?.toString(),
      endTime: map['end_time']?.toString(),
      organizerName: map['organizer_name']?.toString() ?? '',
      organizerContact: map['organizer_contact']?.toString() ?? '',
      status: map['status']?.toString() ?? 'draft',
      featuredOnHome: map['featured_on_home'] == true,
      maxTicketsPerOrder: (map['max_tickets_per_order'] as num?)?.toInt() ?? 10,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }

  /// True when the venue has been pinned on the map.
  bool get hasLocation => latitude != null && longitude != null;

  /// True only once the event *day* has fully passed. An event whose date is
  /// today is still bookable — stock/payment are managed by the SQL RPCs, so
  /// booking on the event day is safe.
  bool get isPast {
    final raw = eventDate;
    if (raw == null || raw.isEmpty) return false;
    final d = DateTime.tryParse(raw);
    if (d == null) return false;
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    final eventStart = DateTime(d.year, d.month, d.day);
    return eventStart.isBefore(todayStart);
  }

  bool get isBookable => status == 'active' && !isPast;

  String get venueDisplay =>
      venueName.isNotEmpty ? venueName : (venueAddress.isNotEmpty ? venueAddress : location);

  Map<String, dynamic> toMap() => {
        'event_code': eventCode,
        'event_name': name,
        'event_type': type,
        'banner_image': bannerImage,
        'description': description,
        'venue_name': venueName,
        'venue_address': venueAddress,
        'location': location,
        'event_date': eventDate,
        'start_time': startTime,
        'end_time': endTime,
        'organizer_name': organizerName,
        'organizer_contact': organizerContact,
        'status': status,
        'featured_on_home': featuredOnHome,
        'max_tickets_per_order': maxTicketsPerOrder,
        'latitude': latitude,
        'longitude': longitude,
      };
}

// ---------------------------------------------------------------------------
// EventTicketType
// ---------------------------------------------------------------------------

class EventTicketType {
  final String id;
  final String eventId;
  final String name;
  final String description;
  final double price;
  final String ageRule;
  final int totalQuantity;
  final int soldQuantity;
  final int maxPerOrder;
  final bool active;
  final int sortOrder;

  const EventTicketType({
    required this.id,
    required this.eventId,
    required this.name,
    required this.description,
    required this.price,
    required this.ageRule,
    required this.totalQuantity,
    required this.soldQuantity,
    required this.maxPerOrder,
    required this.active,
    required this.sortOrder,
  });

  factory EventTicketType.fromMap(Map<String, dynamic> map) {
    return EventTicketType(
      id: map['id']?.toString() ?? '',
      eventId: map['event_id']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      ageRule: map['age_rule']?.toString() ?? '',
      totalQuantity: (map['total_quantity'] as num?)?.toInt() ?? 0,
      soldQuantity: (map['sold_quantity'] as num?)?.toInt() ?? 0,
      maxPerOrder: (map['max_per_order'] as num?)?.toInt() ?? 5,
      active: map['active'] == true,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  /// Remaining sellable count. 0 `total_quantity` means unlimited.
  int get available {
    if (totalQuantity <= 0) return 999999;
    final left = totalQuantity - soldQuantity;
    return left < 0 ? 0 : left;
  }

  bool get unlimited => totalQuantity <= 0;

  Map<String, dynamic> toMap() => {
        'event_id': eventId,
        'name': name,
        'description': description,
        'price': price,
        'age_rule': ageRule,
        'total_quantity': totalQuantity,
        'max_per_order': maxPerOrder,
        'active': active,
        'sort_order': sortOrder,
      };
}

// ---------------------------------------------------------------------------
// EventPaymentSettings
// ---------------------------------------------------------------------------

class EventPaymentSettings {
  final String id;
  final String eventId;
  final String paymentMethod;
  final String upiId;
  final String upiQrImage;
  final String bankDetails;
  final String instructions;
  final bool gatewayEnabled;
  final String gatewayProvider;
  final String gatewayMerchantId;
  final String currency;

  const EventPaymentSettings({
    required this.id,
    required this.eventId,
    required this.paymentMethod,
    required this.upiId,
    required this.upiQrImage,
    required this.bankDetails,
    required this.instructions,
    required this.gatewayEnabled,
    required this.gatewayProvider,
    required this.gatewayMerchantId,
    required this.currency,
  });

  factory EventPaymentSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const EventPaymentSettings(
        id: '',
        eventId: '',
        paymentMethod: 'gateway',
        upiId: '',
        upiQrImage: '',
        bankDetails: '',
        instructions: '',
        gatewayEnabled: true,
        gatewayProvider: 'razorpay',
        gatewayMerchantId: '',
        currency: 'INR',
      );
    }
    return EventPaymentSettings(
      id: map['id']?.toString() ?? '',
      eventId: map['event_id']?.toString() ?? '',
      paymentMethod: map['payment_method']?.toString() ?? 'gateway',
      upiId: map['upi_id']?.toString() ?? '',
      upiQrImage: map['upi_qr_image']?.toString() ?? '',
      bankDetails: map['bank_details']?.toString() ?? '',
      instructions: map['instructions']?.toString() ?? '',
      gatewayEnabled: map['gateway_enabled'] == true,
      gatewayProvider: map['gateway_provider']?.toString() ?? '',
      gatewayMerchantId: map['gateway_merchant_id']?.toString() ?? '',
      currency: map['currency']?.toString() ?? 'INR',
    );
  }
}

// ---------------------------------------------------------------------------
// Booking & BookingItem
// ---------------------------------------------------------------------------

class BookingItem {
  final String id;
  final String bookingId;
  final String ticketTypeId;
  final String ticketName;
  final String ageRule;
  final double unitPrice;
  final int qty;
  final double lineTotal;

  const BookingItem({
    required this.id,
    required this.bookingId,
    required this.ticketTypeId,
    required this.ticketName,
    required this.ageRule,
    required this.unitPrice,
    required this.qty,
    required this.lineTotal,
  });

  factory BookingItem.fromMap(Map<String, dynamic> map) {
    return BookingItem(
      id: map['id']?.toString() ?? '',
      bookingId: map['booking_id']?.toString() ?? '',
      ticketTypeId: map['ticket_type_id']?.toString() ?? '',
      ticketName: map['ticket_name']?.toString() ?? '',
      ageRule: map['age_rule']?.toString() ?? '',
      unitPrice: (map['unit_price'] as num?)?.toDouble() ?? 0,
      qty: (map['qty'] as num?)?.toInt() ?? 0,
      lineTotal: (map['line_total'] as num?)?.toDouble() ?? 0,
    );
  }
}

class Booking {
  final String id;
  final String bookingNo;
  final String userId;
  final String eventId;
  final String customerName;
  final String mobile;
  final String email;
  final int totalTickets;
  final double totalAmount;
  final String paymentMethod;
  final String paymentStatus;
  final String bookingStatus;
  final String paymentRef;
  final DateTime? createdAt;
  final List<BookingItem> items;
  final List<Ticket> tickets;
  final Event? event;

  const Booking({
    required this.id,
    required this.bookingNo,
    required this.userId,
    required this.eventId,
    required this.customerName,
    required this.mobile,
    required this.email,
    required this.totalTickets,
    required this.totalAmount,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.bookingStatus,
    required this.paymentRef,
    this.createdAt,
    this.items = const [],
    this.tickets = const [],
    this.event,
  });

  factory Booking.fromMap(Map<String, dynamic> map) {
    final itemsRaw = map['booking_items'];
    final ticketsRaw = map['tickets'];
    final eventRaw = map['events'] ?? map['event'];
    return Booking(
      id: map['id']?.toString() ?? '',
      bookingNo: map['booking_no']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      eventId: map['event_id']?.toString() ?? '',
      customerName: map['customer_name']?.toString() ?? '',
      mobile: map['mobile']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      totalTickets: (map['total_tickets'] as num?)?.toInt() ?? 0,
      totalAmount: (map['total_amount'] as num?)?.toDouble() ?? 0,
      paymentMethod: map['payment_method']?.toString() ?? 'manual',
      paymentStatus: map['payment_status']?.toString() ?? 'pending',
      bookingStatus: map['booking_status']?.toString() ?? 'pending',
      paymentRef: map['payment_ref']?.toString() ?? '',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      items: itemsRaw is List
          ? itemsRaw
              .whereType<Map<String, dynamic>>()
              .map(BookingItem.fromMap)
              .toList()
          : const [],
      tickets: ticketsRaw is List
          ? ticketsRaw
              .whereType<Map<String, dynamic>>()
              .map((e) => Ticket.fromMap(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      event: eventRaw is Map<String, dynamic> ? Event.fromMap(eventRaw) : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Ticket
// ---------------------------------------------------------------------------

class Ticket {
  final String id;
  final String ticketNo;
  final String qrValue;
  final String bookingId;
  final String eventId;
  final String ticketTypeId;
  final String userId;
  final String customerName;
  final String ticketStatus;
  final DateTime? usedAt;
  final String usedBy;
  final DateTime? createdAt;
  final Event? event;
  final String ticketTypeName;
  final double ticketTypePrice;
  final String bookingNo;
  final String bookingStatus;
  final bool bookingConfirmed;

  const Ticket({
    required this.id,
    required this.ticketNo,
    required this.qrValue,
    required this.bookingId,
    required this.eventId,
    required this.ticketTypeId,
    required this.userId,
    required this.customerName,
    required this.ticketStatus,
    this.usedAt,
    this.usedBy = '',
    this.createdAt,
    this.event,
    this.ticketTypeName = '',
    this.ticketTypePrice = 0,
    this.bookingNo = '',
    this.bookingStatus = '',
    this.bookingConfirmed = false,
  });

  factory Ticket.fromMap(Map<String, dynamic> map) {
    final eventRaw = map['events'] ?? map['event'];
    final ttRaw = map['ticket_types'] ?? map['ticket_type'] ?? map['type'];
    final bookRaw = map['bookings'] ?? map['booking'];
    final bookingMap = bookRaw is Map<String, dynamic> ? bookRaw : null;
    return Ticket(
      id: map['id']?.toString() ?? '',
      ticketNo: map['ticket_no']?.toString() ?? '',
      qrValue: map['qr_value']?.toString() ?? map['ticket_no']?.toString() ?? '',
      bookingId: map['booking_id']?.toString() ?? '',
      eventId: map['event_id']?.toString() ?? '',
      ticketTypeId: map['ticket_type_id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      customerName: map['customer_name']?.toString() ?? '',
      ticketStatus: map['ticket_status']?.toString() ?? 'active',
      usedAt: map['used_at'] != null ? DateTime.tryParse(map['used_at'].toString()) : null,
      usedBy: map['used_by']?.toString() ?? '',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      event: eventRaw is Map<String, dynamic> ? Event.fromMap(eventRaw) : null,
      ticketTypeName: ttRaw is Map<String, dynamic>
          ? (ttRaw['name']?.toString() ?? '')
          : (ttRaw?.toString() ?? ''),
      ticketTypePrice: ttRaw is Map<String, dynamic>
          ? (ttRaw['price'] as num?)?.toDouble() ?? 0
          : 0,
      bookingNo: bookingMap?['booking_no']?.toString() ?? '',
      bookingStatus: bookingMap?['booking_status']?.toString() ?? '',
      bookingConfirmed: bookingMap?['booking_status']?.toString() == 'confirmed',
    );
  }

  bool get isValidForEntry =>
      ticketStatus == 'active' && bookingConfirmed;
}

// ---------------------------------------------------------------------------
// Scanner result (admin QR scanner)
// ---------------------------------------------------------------------------

class ScanTicketResult {
  final String result; // accepted | already_used | invalid | wrong_event | cancelled | refunded | booking_not_confirmed
  final String message;
  final Ticket? ticket;
  final DateTime? usedAt;

  const ScanTicketResult({
    required this.result,
    required this.message,
    this.ticket,
    this.usedAt,
  });

  factory ScanTicketResult.fromMap(Map<String, dynamic> map) {
    final rawTicket = map['ticket'];
    return ScanTicketResult(
      result: map['scan_result']?.toString() ?? 'invalid',
      message: map['message']?.toString() ?? '',
      usedAt: map['used_at'] != null
          ? DateTime.tryParse(map['used_at'].toString())
          : null,
      ticket: rawTicket is Map<String, dynamic>
          ? Ticket.fromMap(rawTicket)
          : null,
    );
  }
}