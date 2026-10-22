/// Typed models for the Grocery Ordering & Delivery system.
/// Mirrors the public schema created by supabase/migrations/013_grocery_setup.sql + supabase/migrations/014_grocery_ordering_setup.sql.
library;

import 'package:flutter/material.dart';

num _toNum(dynamic v) => v is num ? v : (v == null ? 0 : num.tryParse(v.toString()) ?? 0);

/// Parses a free-text hour string ("09:30 PM", "9 am", "1730", "09:00") into
/// minutes since midnight. Returns null when unparseable.
int? _hourToMinutes(String t) {
  final s = t.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (s.isEmpty) return null;
  var isPm = false;
  var body = s;
  if (s.endsWith('pm')) {
    isPm = true;
    body = s.substring(0, s.length - 2).trim();
  } else if (s.endsWith('am')) {
    body = s.substring(0, s.length - 2).trim();
  }
  final colon = body.contains(':');
  final digits = body.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  int h;
  int m;
  if (colon) {
    h = int.tryParse(body.split(':')[0].trim()) ?? -1;
    m = int.tryParse(body.split(':')[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  } else if (digits.length == 3) {
    h = int.parse(digits[0]);
    m = int.parse(digits.substring(1));
  } else if (digits.length == 4) {
    h = int.parse(digits.substring(0, 2));
    m = int.parse(digits.substring(2));
  } else {
    h = int.tryParse(digits) ?? -1;
    m = 0;
  }
  if (h < 0 || h > 23 || m > 59) return null;
  if (isPm && h != 12) h += 12;
  if (!isPm && h == 12) h = 0;
  return h * 60 + m;
}

/// Returns the closest-relatable Material icon for a grocery product based on
/// its name. Falls back to [Icons.shopping_basket] when no keyword matches.
IconData productFallbackIcon(String name) {
  final n = name.toLowerCase();
  // --- grains & staples ---
  if (RegExp(r'\b(rice|चावल|basmati|sona masoori|irri)\b').hasMatch(n)) return Icons.grain;
  if (RegExp(r'\b(atta|flour|मैदा|suji|sooji|rava|maida)\b').hasMatch(n)) return Icons.grain;
  if (RegExp(r'\b(dal|daal|lentil|moong|masoor|chana|toor|urad)\b').hasMatch(n)) return Icons.grain;
  if (RegExp(r'\b(maida|cornflour|besan|gram flour)\b').hasMatch(n)) return Icons.grain;
  // --- oil & ghee ---
  if (RegExp(r'\b(ghee|घी)\b').hasMatch(n)) return Icons.water_drop;
  if (RegExp(r'\b(oil|तेल|mustard|sunflower|coconut oil|olive)\b').hasMatch(n)) return Icons.water_drop;
  // --- dairy ---
  if (RegExp(r'\b(milk|दूध|doodh)\b').hasMatch(n)) return Icons.local_drink;
  if (RegExp(r'\b(cur[dh]|dahi|yogurt|योगर्ट)\b').hasMatch(n)) return Icons.local_drink;
  if (RegExp(r'\b(paneer|cheese)\b').hasMatch(n)) return Icons.local_dining;
  if (RegExp(r'\b(butter|makkhan)\b').hasMatch(n)) return Icons.local_dining;
  // --- sugar, salt, spices ---
  if (RegExp(r'\b(sugar|चीनी|shakkar)\b').hasMatch(n)) return Icons.scatter_plot;
  if (RegExp(r'\b(salt|namak|नमक)\b').hasMatch(n)) return Icons.scatter_plot;
  if (RegExp(r'\b(haldi|turmeric)\b').hasMatch(n)) return Icons.color_lens_outlined;
  if (RegExp(r'\b(chilli|mirch|lal mirch|red chilli)\b').hasMatch(n)) return Icons.local_fire_department;
  if (RegExp(r'\b(masala|spice|garam|kitchen king)\b').hasMatch(n)) return Icons.local_fire_department;
  if (RegExp(r'\b(coriander|dhaniya)\b').hasMatch(n)) return Icons.eco;
  if (RegExp(r'\b(cumin|jeera)\b').hasMatch(n)) return Icons.eco;
  if (RegExp(r'\b(ginger|adrak)\b').hasMatch(n)) return Icons.eco;
  if (RegExp(r'\b(garlic|lahsun)\b').hasMatch(n)) return Icons.eco;
  // --- tea & coffee ---
  if (RegExp(r'\b(tea|chai|चाय)\b').hasMatch(n)) return Icons.local_cafe;
  if (RegExp(r'\b(coffee|कॉफ़ी)\b').hasMatch(n)) return Icons.local_cafe;
  // --- snacks & biscuits ---
  if (RegExp(r'\b(biscuit|biscuits|cookies)\b').hasMatch(n)) return Icons.cookie;
  if (RegExp(r'\b(chips|wafers|lays)\b').hasMatch(n)) return Icons.cookie;
  if (RegExp(r'\b(namkeen|sev|bhujia|mixture|samosa)\b').hasMatch(n)) return Icons.cookie;
  if (RegExp(r'\b(chocolate| chocolate)\b').hasMatch(n)) return Icons.cookie;
  if (RegExp(r'\b(candy|toffee|gummy|lollipop)\b').hasMatch(n)) return Icons.cookie;
  // --- bread & bakery ---
  if (RegExp(r'\b(bread|pav|roti|naan|paratha)\b').hasMatch(n)) return Icons.bakery_dining;
  if (RegExp(r'\b(cake|pastry|muffin)\b').hasMatch(n)) return Icons.bakery_dining;
  // --- noodles & instant ---
  if (RegExp(r'\b(noodle|noodles|maggi|pasta|vermicelli|seviyan)\b').hasMatch(n)) return Icons.ramen_dining;
  if (RegExp(r'\b(rice noodle|chowmein)\b').hasMatch(n)) return Icons.ramen_dining;
  // --- beverages & drinks ---
  if (RegExp(r'\b(juice|sharbat|squash|frooti)\b').hasMatch(n)) return Icons.local_bar;
  if (RegExp(r'\b(water|पानी|bisleri|mineral)\b').hasMatch(n)) return Icons.local_drink;
  if (RegExp(r'\b(soft drink|cold drink|cola|sprite|pepsi|coke|fanta)\b').hasMatch(n)) return Icons.local_bar;
  if (RegExp(r'\b(protein shake|energy drink|health drink)\b').hasMatch(n)) return Icons.local_bar;
  if (RegExp(r'\b(bournvita|horlicks|complan|boost)\b').hasMatch(n)) return Icons.local_bar;
  // --- rice products ---
  if (RegExp(r'\b(poha|upma|cornflakes|muesli|oats)\b').hasMatch(n)) return Icons.breakfast_dining;
  // --- cleaning & household ---
  if (RegExp(r'\b(detergent|surf|washing powder|nirma|rin)\b').hasMatch(n)) return Icons.cleaning_services;
  if (RegExp(r'\b(soap|sabun|bath soap)\b').hasMatch(n)) return Icons.clean_hands;
  if (RegExp(r'\b(shampoo|conditioner)\b').hasMatch(n)) return Icons.content_cut;
  if (RegExp(r'\b(toothpaste|dant manjan|colgate)\b').hasMatch(n)) return Icons.brush;
  if (RegExp(r'\b(toothbrush|brush)\b').hasMatch(n)) return Icons.brush;
  if (RegExp(r'\b(face wash|face cream|moisturizer|lotion)\b').hasMatch(n)) return Icons.face;
  if (RegExp(r'\b(razor|blade|shaving)\b').hasMatch(n)) return Icons.content_cut;
  if (RegExp(r'\b(bleach|fairness|cream)\b').hasMatch(n)) return Icons.face;
  if (RegExp(r'\b(deodorant|perfume|attar|spray)\b').hasMatch(n)) return Icons.air;
  if (RegExp(r'\b(tissue|paper|napkin)\b').hasMatch(n)) return Icons.description;
  if (RegExp(r'\b(phenyl|floor cleaner|cleaner|vinegar)\b').hasMatch(n)) return Icons.cleaning_services;
  if (RegExp(r'\b(bucket|mug|balti)\b').hasMatch(n)) return Icons.local_drink;
  // --- baby & personal ---
  if (RegExp(r'\b(baby|diaper|napkin|pampers)\b').hasMatch(n)) return Icons.child_care;
  if (RegExp(r'\b(sanitary|whisper|stayfree)\b').hasMatch(n)) return Icons.health_and_safety;
  if (RegExp(r'\b(condom|skore|durex)\b').hasMatch(n)) return Icons.health_and_safety;
  // --- pet ---
  if (RegExp(r'\b(pedigree|dog food|cat food|pet)\b').hasMatch(n)) return Icons.pets;
  // --- electronics / accessories ---
  if (RegExp(r'\b(battery|cell|aa|aaa)\b').hasMatch(n)) return Icons.battery_full;
  if (RegExp(r'\b(bulb|led|light)\b').hasMatch(n)) return Icons.lightbulb;
  // --- stationery ---
  if (RegExp(r'\b(pen|pencil|marker|scale|ruler)\b').hasMatch(n)) return Icons.edit;
  if (RegExp(r'\b(notebook|register|copy)\b').hasMatch(n)) return Icons.note;
  // --- default ---
  return Icons.shopping_basket;
}

class GroceryStore {
  final int id;
  final String name;
  final String imageUrl;
  final String location;
  final String phone;
  final String description;
  final bool isActive;
  final String? storeOwnerId;
  final String operatingStatus;
  final String nextOpenTime;
  final double? latitude;
  final double? longitude;
  final double serviceRadiusKm;
  final bool deliveryAvailable;
  final double minimumOrderValue;
  final String deliveryInfo;
  final String expectedDeliveryWindow;
  final String openingHours;
  final String closingHours;
  final String gstin;

  const GroceryStore({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.location,
    required this.phone,
    required this.description,
    required this.isActive,
    this.storeOwnerId,
    this.operatingStatus = 'open',
    this.nextOpenTime = '',
    this.latitude,
    this.longitude,
    this.serviceRadiusKm = 5,
    this.deliveryAvailable = true,
    this.minimumOrderValue = 0,
    this.deliveryInfo = '',
    this.expectedDeliveryWindow = 'Same-day delivery',
    this.openingHours = '',
    this.closingHours = '',
    this.gstin = '',
  });

  bool get isOpen => isOpenAt(DateTime.now());

  /// True when the store has a pinned map location (both coordinates set).
  bool get hasCoordinates => latitude != null && longitude != null;

  /// True when the shop's [operatingStatus] is 'open' AND the current local
  /// time falls inside [openingHours]..[closingHours] (when both are set).
  bool isOpenAt(DateTime now) {
    if (operatingStatus != 'open') return false;
    final open = _hourToMinutes(openingHours);
    final close = _hourToMinutes(closingHours);
    if (open == null || close == null) return true;
    final cur = now.hour * 60 + now.minute;
    if (close > open) return cur >= open && cur < close;
    if (close < open) return cur >= open || cur < close;
    return true; // open == close => 24h
  }

  /// Human-readable hours label, e.g. "09:00 AM - 08:00 PM".
  String get hoursLabel {
    if (openingHours.isNotEmpty && closingHours.isNotEmpty) return '$openingHours - $closingHours';
    if (openingHours.isNotEmpty) return openingHours;
    return closingHours;
  }

  factory GroceryStore.fromJson(Map<String, dynamic> m) => GroceryStore(
        id: _toNum(m['id']).toInt(),
        name: m['name']?.toString() ?? '',
        imageUrl: m['image_url']?.toString() ?? '',
        location: m['location']?.toString() ?? '',
        phone: m['phone']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        isActive: m['is_active'] ?? true,
        storeOwnerId: m['store_owner_id']?.toString(),
        operatingStatus: m['operating_status']?.toString() ?? 'open',
        nextOpenTime: m['next_open_time']?.toString() ?? '',
        latitude: m['latitude'] is num ? (m['latitude'] as num).toDouble() : null,
        longitude: m['longitude'] is num ? (m['longitude'] as num).toDouble() : null,
        serviceRadiusKm: _toNum(m['service_radius_km']).toDouble(),
        deliveryAvailable: m['delivery_available'] ?? true,
        minimumOrderValue: _toNum(m['minimum_order_value']).toDouble(),
        deliveryInfo: m['delivery_info']?.toString() ?? '',
        expectedDeliveryWindow: m['expected_delivery_window']?.toString() ?? 'Same-day delivery',
        openingHours: m['opening_hours']?.toString() ?? '',
        closingHours: m['closing_hours']?.toString() ?? '',
        gstin: m['gstin']?.toString() ?? '',
      );
}

class GroceryCategory {
  final int id;
  final int storeId;
  final String name;
  final int sortOrder;

  const GroceryCategory({
    required this.id,
    required this.storeId,
    required this.name,
    required this.sortOrder,
  });

  factory GroceryCategory.fromJson(Map<String, dynamic> m) => GroceryCategory(
        id: _toNum(m['id']).toInt(),
        storeId: _toNum(m['store_id']).toInt(),
        name: m['name']?.toString() ?? '',
        sortOrder: (m['sort_order'] is num ? (m['sort_order'] as num) : 0).toInt(),
      );
}

class GroceryProduct {
  final int id;
  final int storeId;
  final String name;
  final String imageUrl;
  final double price;
  final double mrp;
  final String unit;
  final String description;
  final String brand;
  final bool isAvailable;
  final bool isHidden;
  final bool inStock;
  final int sortOrder;
  final int? categoryId;
  final String categoryName;
  final int? subcategoryId;
  final String subcategoryName;
  final double gstRate;
  final String hsnCode;
  final double costPrice;

  const GroceryProduct({
    required this.id,
    required this.storeId,
    required this.name,
    required this.imageUrl,
    required this.price,
    this.mrp = 0,
    required this.unit,
    required this.description,
    required this.brand,
    required this.isAvailable,
    required this.isHidden,
    required this.inStock,
    required this.sortOrder,
    this.categoryId,
    this.categoryName = '',
    this.subcategoryId,
    this.subcategoryName = '',
    this.gstRate = 0,
    this.hsnCode = '',
    this.costPrice = 0,
  });

  bool get orderable => isAvailable && !isHidden && inStock;

  // Whether this product is on an offer, and by how much, is deliberately not
  // decided here. GroceryPrice owns that rule so the catalogue, the cart and an
  // order line cannot drift apart; read it off the widget rather than
  // recomputing `mrp > price` at each call site.

  factory GroceryProduct.fromJson(Map<String, dynamic> m) => GroceryProduct(
        id: _toNum(m['id']).toInt(),
        storeId: _toNum(m['store_id']).toInt(),
        name: m['name']?.toString() ?? '',
        imageUrl: m['image_url']?.toString() ?? '',
        price: _toNum(m['price']).toDouble(),
        mrp: _toNum(m['mrp']).toDouble(),
        unit: m['unit']?.toString() ?? '',
        description: m['description']?.toString() ?? '',
        brand: m['brand']?.toString() ?? '',
        isAvailable: m['is_available'] ?? true,
        isHidden: m['is_hidden'] ?? false,
        inStock: m['in_stock'] ?? true,
        sortOrder: (m['sort_order'] is num ? (m['sort_order'] as num) : 0).toInt(),
        categoryId: m['category_id'] == null ? null : _toNum(m['category_id']).toInt(),
        categoryName: m['category_name']?.toString() ?? '',
        subcategoryId: m['subcategory_id'] == null ? null : _toNum(m['subcategory_id']).toInt(),
        subcategoryName: m['subcategory_name']?.toString() ?? '',
        gstRate: _toNum(m['gst_rate']).toDouble(),
        hsnCode: m['hsn_code']?.toString() ?? '',
        costPrice: _toNum(m['cost_price']).toDouble(),
      );
}

/// A suggestion from the global product catalog — every item name seen
/// across all shops. Used to prefill name/price/unit/brand when a vendor
/// adds a new product.
class CatalogItem {
  final String name;
  final double suggestedPrice;
  final double suggestedMrp;
  final String unit;
  final String brand;

  const CatalogItem({
    required this.name,
    required this.suggestedPrice,
    this.suggestedMrp = 0,
    required this.unit,
    required this.brand,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> m) => CatalogItem(
        name: m['name']?.toString() ?? '',
        suggestedPrice: _toNum(m['suggested_price']).toDouble(),
        suggestedMrp: _toNum(m['suggested_mrp']).toDouble(),
        unit: m['unit']?.toString() ?? '',
        brand: m['brand']?.toString() ?? '',
      );
}

/// A customer-submitted shopping list image request.
class GroceryListRequest {
  final int id;
  final int storeId;
  final String? userId;
  final String customerName;
  final String customerPhone;
  final String imageUrl;
  final String note;
  final String status;
  final String feedback;
  final String storeName;
  final DateTime createdAt;

  const GroceryListRequest({
    required this.id,
    required this.storeId,
    this.userId,
    required this.customerName,
    required this.customerPhone,
    required this.imageUrl,
    this.note = '',
    this.status = 'pending',
    this.feedback = '',
    this.storeName = '',
    required this.createdAt,
  });

  factory GroceryListRequest.fromJson(Map<String, dynamic> m) => GroceryListRequest(
        id: _toNum(m['id']).toInt(),
        storeId: _toNum(m['store_id']).toInt(),
        userId: m['user_id']?.toString(),
        customerName: m['customer_name']?.toString() ?? '',
        customerPhone: m['customer_phone']?.toString() ?? '',
        imageUrl: m['image_url']?.toString() ?? '',
        note: m['note']?.toString() ?? '',
        status: m['status']?.toString() ?? 'pending',
        feedback: m['feedback']?.toString() ?? '',
        storeName: m['grocery_shops'] is Map
            ? (m['grocery_shops']! as Map)['name']?.toString() ?? ''
            : '',
        createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      );
}

class CartItem {
  final GroceryProduct product;
  int qty;

  CartItem({required this.product, required this.qty});

  double get lineTotal => product.price * qty;

  /// Printed MRP per unit when it genuinely sits above the price (mirrors
  /// GroceryPrice.hasDiscount); otherwise the selling price, so an item sold at
  /// its MRP contributes no saving.
  double get mrpUnit => product.mrp > product.price ? product.mrp : product.price;

  /// Printed (MRP) value of the whole line.
  double get mrpLineTotal => mrpUnit * qty;

  /// GST component already included in [lineTotal] (prices are GST-inclusive).
  double get taxAmount {
    final rate = product.gstRate;
    if (rate <= 0) return 0;
    final taxable = (lineTotal / (1 + rate / 100) * 100).roundToDouble() / 100;
    return ((lineTotal - taxable) * 100).roundToDouble() / 100;
  }

  Map<String, dynamic> toRpc() => {'product_id': product.id, 'qty': qty};
}

class OrderItem {
  final int id;
  final int orderId;
  final int? productId;
  final String productName;
  final String productImage;
  final String brand;
  final String unit;
  final double priceAtOrder;
  final int qty;
  final double lineTotal;
  final String availability;
  final int? replacementProductId;
  final String replacementName;
  final double? replacementPrice;
  final String replacementUnit;
  final int? replacementQty;
  final bool isCustomerApproved;
  final double gstRate;
  final String hsnCode;
  final double taxableValue;
  final double taxAmount;
  final double cgstAmount;
  final double sgstAmount;

  const OrderItem({
    required this.id,
    required this.orderId,
    this.productId,
    required this.productName,
    this.productImage = '',
    this.brand = '',
    this.unit = '',
    required this.priceAtOrder,
    required this.qty,
    required this.lineTotal,
    this.availability = 'available',
    this.replacementProductId,
    this.replacementName = '',
    this.replacementPrice,
    this.replacementUnit = '',
    this.replacementQty,
    this.isCustomerApproved = true,
    this.gstRate = 0,
    this.hsnCode = '',
    this.taxableValue = 0,
    this.taxAmount = 0,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
  });

  double get effectivePrice => availability == 'replaced' && replacementPrice != null
      ? replacementPrice!
      : priceAtOrder;
  int get effectiveQty => availability == 'replaced' && replacementQty != null
      ? replacementQty!
      : qty;
  String get displayName => availability == 'replaced' && replacementName.isNotEmpty
      ? replacementName
      : productName;

  factory OrderItem.fromJson(Map<String, dynamic> m) => OrderItem(
        id: _toNum(m['id']).toInt(),
        orderId: _toNum(m['order_id']).toInt(),
        productId: m['product_id'] == null ? null : _toNum(m['product_id']).toInt(),
        productName: m['product_name']?.toString() ?? '',
        productImage: m['product_image']?.toString() ?? '',
        brand: m['brand']?.toString() ?? '',
        unit: m['unit']?.toString() ?? '',
        priceAtOrder: _toNum(m['price_at_order']).toDouble(),
        qty: _toNum(m['qty']).toInt(),
        lineTotal: _toNum(m['line_total']).toDouble(),
        availability: m['availability']?.toString() ?? 'available',
        replacementProductId: m['replacement_product_id'] == null
            ? null
            : _toNum(m['replacement_product_id']).toInt(),
        replacementName: m['replacement_name']?.toString() ?? '',
        replacementPrice: m['replacement_price'] == null
            ? null
            : _toNum(m['replacement_price']).toDouble(),
        replacementUnit: m['replacement_unit']?.toString() ?? '',
        replacementQty: m['replacement_qty'] == null
            ? null
            : _toNum(m['replacement_qty']).toInt(),
        isCustomerApproved: m['is_customer_approved'] ?? true,
        gstRate: _toNum(m['gst_rate']).toDouble(),
        hsnCode: m['hsn_code']?.toString() ?? '',
        taxableValue: _toNum(m['taxable_value']).toDouble(),
        taxAmount: _toNum(m['tax_amount']).toDouble(),
        cgstAmount: _toNum(m['cgst_amount']).toDouble(),
        sgstAmount: _toNum(m['sgst_amount']).toDouble(),
      );
}

class OrderStatusHistory {
  final int id;
  final int orderId;
  final String? fromStatus;
  final String toStatus;
  final String changedByRole;
  final String note;
  final DateTime createdAt;

  const OrderStatusHistory({
    required this.id,
    required this.orderId,
    this.fromStatus,
    required this.toStatus,
    required this.changedByRole,
    required this.note,
    required this.createdAt,
  });

  factory OrderStatusHistory.fromJson(Map<String, dynamic> m) => OrderStatusHistory(
        id: _toNum(m['id']).toInt(),
        orderId: _toNum(m['order_id']).toInt(),
        fromStatus: m['from_status']?.toString(),
        toStatus: m['to_status']?.toString() ?? '',
        changedByRole: m['changed_by_role']?.toString() ?? '',
        note: m['note']?.toString() ?? '',
        createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      );
}

class DeliveryDetail {
  final String deliveryPersonName;
  final String deliveryPersonPhone;
  final DateTime? dispatchedAt;
  final DateTime? deliveredAt;
  final DateTime? failedAt;
  final String failureReason;

  const DeliveryDetail({
    this.deliveryPersonName = '',
    this.deliveryPersonPhone = '',
    this.dispatchedAt,
    this.deliveredAt,
    this.failedAt,
    this.failureReason = '',
  });

  factory DeliveryDetail.fromJson(Map<String, dynamic>? m) => DeliveryDetail(
        deliveryPersonName: m?['delivery_person_name']?.toString() ?? '',
        deliveryPersonPhone: m?['delivery_person_phone']?.toString() ?? '',
        dispatchedAt: _parseDt(m?['dispatched_at']),
        deliveredAt: _parseDt(m?['delivered_at']),
        failedAt: _parseDt(m?['failed_at']),
        failureReason: m?['failure_reason']?.toString() ?? '',
      );

  static DateTime? _parseDt(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
}

class GroceryOrder {
  final int id;
  final String orderNo;
  final String? customerId;
  final int storeId;
  final String orderType;
  final String customerName;
  final String customerPhone;
  final double subtotal;
  final double mrpSubtotal;
  final double productCollected;
  final bool specialDiscountApplied;
  final double deliveryCharge;
  final double total;
  final double taxTotal;
  final double cgstTotal;
  final double sgstTotal;
  final double discountTotal;
  final double paidAmount;
  final double refundAmount;
  final String refundStatus;
  final String refundId;
  final DateTime? refundedAt;
  final String deliveryAddress;
  final String deliveryLandmark;
  final String deliveryInstructions;
  final String paymentMethod;
  final String paymentStatus;
  final String status;
  final String delayReason;
  final int delayMinutes;
  final DateTime? estimatedDeliveryAt;
  final String rejectionReason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String storeName;
  final String storeOperatingStatus;
  final int? deliveryPartnerId;
  final String deliveryPartnerName;
  final String deliveryPartnerPhone;

  /// 4-digit proof-of-delivery code the customer shares with the partner.
  /// Fetched through `grocery_order_otp` and never exposed to the partner.
  final String? deliveryOtp;
  final DeliveryDetail delivery;
  final List<OrderItem> items;
  final List<OrderStatusHistory> history;

  const GroceryOrder({
    required this.id,
    required this.orderNo,
    this.customerId,
    required this.storeId,
    required this.orderType,
    required this.customerName,
    required this.customerPhone,
    required this.subtotal,
    this.mrpSubtotal = 0,
    this.productCollected = 0,
    this.specialDiscountApplied = false,
    required this.deliveryCharge,
    required this.total,
    this.taxTotal = 0,
    this.cgstTotal = 0,
    this.sgstTotal = 0,
    this.discountTotal = 0,
    this.paidAmount = 0,
    this.refundAmount = 0,
    this.refundStatus = 'none',
    this.refundId = '',
    this.refundedAt,
    required this.deliveryAddress,
    required this.deliveryLandmark,
    required this.deliveryInstructions,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    required this.delayReason,
    this.delayMinutes = 0,
    this.estimatedDeliveryAt,
    this.rejectionReason = '',
    required this.createdAt,
    required this.updatedAt,
    required this.storeName,
    required this.storeOperatingStatus,
    this.deliveryPartnerId,
    this.deliveryPartnerName = '',
    this.deliveryPartnerPhone = '',
    this.deliveryOtp,
    this.delivery = const DeliveryDetail(),
    this.items = const [],
    this.history = const [],
  });

  bool get canCancel =>
      status == 'AWAITING_PAYMENT' ||
      status == 'PENDING_STORE_APPROVAL' ||
      status == 'WAITING_FOR_CUSTOMER_CONFIRMATION';
  bool get needsCustomerReview => status == 'WAITING_FOR_CUSTOMER_CONFIRMATION';
  bool get canEdit => status == 'PENDING_STORE_APPROVAL';

  /// True when a delivery partner has claimed this order. In the partner-first
  /// flow this can be set while the store is still yet to approve.
  bool get hasDeliveryPartner => deliveryPartnerId != null;

  /// The partner claimed the order but the store has not accepted it yet.
  bool get awaitingStoreApprovalWithPartner =>
      status == 'PENDING_STORE_APPROVAL' && deliveryPartnerId != null;

  /// True when the store removed items and a refund is due.
  bool get hasRefund => refundAmount > 0 && refundStatus != 'none';

  /// True when a refund still has to be (re)issued to Razorpay.
  bool get refundPending =>
      refundAmount > 0 && (refundStatus == 'pending' || refundStatus == 'failed');

  /// The goods value the customer was actually billed (MRP by default, the
  /// selling price when the special discount was applied). Falls back to the
  /// selling subtotal for legacy rows that predate the settlement columns.
  double get goodsTotal => productCollected > 0 ? productCollected : subtotal;

  factory GroceryOrder.fromJson(
    Map<String, dynamic> m, {
    List<OrderItem>? items,
    List<OrderStatusHistory>? history,
    DeliveryDetail? delivery,
    String? deliveryOtp,
  }) {
    return GroceryOrder(
      id: _toNum(m['id']).toInt(),
      orderNo: m['order_no']?.toString() ?? '',
      customerId: m['customer_id']?.toString(),
      storeId: _toNum(m['store_id']).toInt(),
      orderType: m['order_type']?.toString() ?? 'normal',
      customerName: m['customer_name']?.toString() ?? '',
      customerPhone: m['customer_phone']?.toString() ?? '',
      subtotal: _toNum(m['subtotal']).toDouble(),
      mrpSubtotal: _toNum(m['mrp_subtotal']).toDouble(),
      productCollected: _toNum(m['product_collected']).toDouble(),
      specialDiscountApplied: m['special_discount_applied'] == true,
      deliveryCharge: _toNum(m['delivery_charge']).toDouble(),
      total: _toNum(m['total']).toDouble(),
      taxTotal: _toNum(m['tax_total']).toDouble(),
      cgstTotal: _toNum(m['cgst_total']).toDouble(),
      sgstTotal: _toNum(m['sgst_total']).toDouble(),
      discountTotal: _toNum(m['discount_total']).toDouble(),
      paidAmount: _toNum(m['paid_amount']).toDouble(),
      refundAmount: _toNum(m['refund_amount']).toDouble(),
      refundStatus: m['refund_status']?.toString() ?? 'none',
      refundId: m['refund_id']?.toString() ?? '',
      refundedAt: m['refunded_at'] == null
          ? null
          : DateTime.tryParse(m['refunded_at'].toString())?.toLocal(),
      deliveryAddress: m['delivery_address']?.toString() ?? '',
      deliveryLandmark: m['delivery_landmark']?.toString() ?? '',
      deliveryInstructions: m['delivery_instructions']?.toString() ?? '',
      paymentMethod: m['payment_method']?.toString() ?? 'cod',
      paymentStatus: m['payment_status']?.toString() ?? 'pending',
      status: m['status']?.toString() ?? '',
      delayReason: m['delay_reason']?.toString() ?? '',
      delayMinutes: _toNum(m['delay_minutes']).toInt(),
      estimatedDeliveryAt: m['estimated_delivery_at'] == null
          ? null
          : DateTime.tryParse(m['estimated_delivery_at'].toString())?.toLocal(),
      rejectionReason: m['rejection_reason']?.toString() ?? '',
      createdAt: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      updatedAt: DateTime.tryParse(m['updated_at']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      storeName: m['store_name']?.toString() ?? '',
      storeOperatingStatus: m['store_operating_status']?.toString() ?? 'open',
      deliveryPartnerId: m['delivery_partner_id'] == null
          ? null
          : _toNum(m['delivery_partner_id']).toInt(),
      deliveryPartnerName: m['delivery_partner_name']?.toString() ?? '',
      deliveryPartnerPhone: m['delivery_partner_phone']?.toString() ?? '',
      deliveryOtp: deliveryOtp,
      delivery: delivery ??
          DeliveryDetail.fromJson(m['delivery'] is Map<String, dynamic>
              ? m['delivery'] as Map<String, dynamic>
              : null),
      items: items ?? const [],
      history: history ?? const [],
    );
  }
}

class ConfigMap {
  final Map<String, String> values;
  ConfigMap(this.values);

  double deliveryCharge(String orderType) {
    final key = orderType == 'large' ? 'large_delivery_charge' : 'normal_delivery_charge';
    return double.tryParse(values[key] ?? '') ?? (orderType == 'large' ? 150 : 50);
  }

  double get freeDeliveryThreshold => double.tryParse(values['free_delivery_threshold'] ?? '0') ?? 0;
  double get serviceRadiusKm => double.tryParse(values['service_radius_km'] ?? '5') ?? 5;
}