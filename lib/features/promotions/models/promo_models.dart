import 'dart:convert';

/// Numeric coercion used by every promo model `fromJson`, mirroring the
/// grocery models (`num _toNum`). JSON in the database is numeric so `int`,
/// `double` and `String` all de-serialize to `num`.
double _toNum(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _toInt(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

String _toStr(dynamic v) => v?.toString() ?? '';

DateTime _toDate(dynamic v) =>
    v is String ? (DateTime.tryParse(v)?.toLocal() ?? DateTime.now()) : DateTime.now();

/// Rule: pick the highest eligible tier whose minimum is met.
class PromoCouponTier {
  final double minValue;
  final String tierType; // percent | fixed
  final double value;

  const PromoCouponTier({
    required this.minValue,
    required this.tierType,
    required this.value,
  });

  factory PromoCouponTier.fromJson(Map<String, dynamic> m) => PromoCouponTier(
        minValue: _toNum(m['min_value']),
        tierType: _toStr(m['tier_type']).isEmpty ? 'percent' : _toStr(m['tier_type']),
        value: _toNum(m['value']),
      );

  Map<String, dynamic> toJson() => {
        'min_value': minValue,
        'tier_type': tierType,
        'value': value,
      };
}

class PromoCouponLink {
  final int couponId;
  final String mode; // include | exclude
  const PromoCouponLink({required this.couponId, this.mode = 'include'});
  Map<String, dynamic> toJson() => {'coupon_id': couponId, 'mode': mode};
}

class PromoCouponProductLink extends PromoCouponLink {
  final int productId;
  const PromoCouponProductLink({required this.productId, required super.couponId, super.mode});

  factory PromoCouponProductLink.fromJson(Map<String, dynamic> m) =>
      PromoCouponProductLink(
        couponId: _toInt(m['coupon_id']),
        productId: _toInt(m['product_id']),
        mode: _toStr(m['mode']).isEmpty ? 'include' : _toStr(m['mode']),
      );

  @override
  Map<String, dynamic> toJson() =>
      {'coupon_id': couponId, 'product_id': productId, 'mode': mode};
}

class PromoCouponCategoryLink extends PromoCouponLink {
  final int categoryId;
  const PromoCouponCategoryLink({required this.categoryId, required super.couponId, super.mode});

  factory PromoCouponCategoryLink.fromJson(Map<String, dynamic> m) =>
      PromoCouponCategoryLink(
        couponId: _toInt(m['coupon_id']),
        categoryId: _toInt(m['category_id']),
        mode: _toStr(m['mode']).isEmpty ? 'include' : _toStr(m['mode']),
      );

  @override
  Map<String, dynamic> toJson() =>
      {'coupon_id': couponId, 'category_id': categoryId, 'mode': mode};
}

class PromoCouponBrandLink extends PromoCouponLink {
  final String brand;
  const PromoCouponBrandLink({required this.brand, required super.couponId, super.mode});

  factory PromoCouponBrandLink.fromJson(Map<String, dynamic> m) =>
      PromoCouponBrandLink(
        couponId: _toInt(m['coupon_id']),
        brand: _toStr(m['brand']),
        mode: _toStr(m['mode']).isEmpty ? 'include' : _toStr(m['mode']),
      );

  @override
  Map<String, dynamic> toJson() =>
      {'coupon_id': couponId, 'brand': brand, 'mode': mode};
}

class PromoCouponZoneLink extends PromoCouponLink {
  final int zoneId;
  const PromoCouponZoneLink({required this.zoneId, required super.couponId});

  factory PromoCouponZoneLink.fromJson(Map<String, dynamic> m) =>
      PromoCouponZoneLink(
        couponId: _toInt(m['coupon_id']),
        zoneId: _toInt(m['zone_id']),
      );

  @override
  Map<String, dynamic> toJson() => {'coupon_id': couponId, 'zone_id': zoneId};
}

/// The one coupon every other screen reads. `id == 0` means "new, not saved".
class PromoCoupon {
  final int id;
  final String code;
  final String name;
  final String description;
  final String terms;
  final String notes;
  final String bannerImageUrl;
  final String couponType;
  final double value;
  final double maxDiscount;
  final double minCartValue;
  final String minOrderBasis;
  final int minEligibleQty;
  final int? bxgyBuyQty;
  final int? bxgyGetQty;
  final String scope;
  final int? storeId;
  final String status;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String timezone;
  final List<int> validDays;
  final String? validFromTime;
  final String? validToTime;
  final int? maxTotalRedemptions;
  final int? maxPerCustomer;
  final int? dailyRedemptionLimit;
  final int? perCustomerDailyLimit;
  final bool firstTimeOnly;
  final bool newCustomersOnly;
  final int customerMinOrders;
  final double customerMinSpend;
  final bool requiresManualEntry;
  final bool autoApply;
  final bool autoSuggest;
  final bool visibleToAll;
  final String? requiresPaymentMethod;
  final bool combinable;
  final bool combineWithDelivery;
  final int priority;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<PromoCouponProductLink> products;
  final List<PromoCouponCategoryLink> categories;
  final List<PromoCouponBrandLink> brands;
  final List<PromoCouponZoneLink> zones;
  final List<PromoCouponTier> tiers;

  const PromoCoupon({
    this.id = 0,
    this.code = '',
    this.name = '',
    this.description = '',
    this.terms = '',
    this.notes = '',
    this.bannerImageUrl = '',
    this.couponType = 'percent',
    this.value = 0,
    this.maxDiscount = 0,
    this.minCartValue = 0,
    this.minOrderBasis = 'subtotal',
    this.minEligibleQty = 0,
    this.bxgyBuyQty,
    this.bxgyGetQty,
    this.scope = 'global',
    this.storeId,
    this.status = 'draft',
    this.startsAt,
    this.endsAt,
    this.timezone = 'Asia/Kolkata',
    this.validDays = const [],
    this.validFromTime,
    this.validToTime,
    this.maxTotalRedemptions,
    this.maxPerCustomer,
    this.dailyRedemptionLimit,
    this.perCustomerDailyLimit,
    this.firstTimeOnly = false,
    this.newCustomersOnly = false,
    this.customerMinOrders = 0,
    this.customerMinSpend = 0,
    this.requiresManualEntry = true,
    this.autoApply = false,
    this.autoSuggest = false,
    this.visibleToAll = true,
    this.requiresPaymentMethod,
    this.combinable = false,
    this.combineWithDelivery = true,
    this.priority = 100,
    this.createdAt,
    this.updatedAt,
    this.products = const [],
    this.categories = const [],
    this.brands = const [],
    this.zones = const [],
    this.tiers = const [],
  });

  bool get isNew => id == 0;

  bool get isActiveNow {
    final now = DateTime.now().toUtc();
    if (status == 'active') {
      if (startsAt != null && startsAt!.toUtc().isAfter(now)) return false;
      if (endsAt != null && !endsAt!.toUtc().isAfter(now)) return false;
      return true;
    }
    if (status == 'scheduled') {
      return startsAt != null &&
          !startsAt!.toUtc().isAfter(now) &&
          (endsAt == null || endsAt!.toUtc().isAfter(now));
    }
    return false;
  }

  String get displayStatus {
    if (status == 'expired') return 'expired';
    if (status == 'archived') return 'archived';
    if (status == 'paused') return 'paused';
    if (status == 'scheduled' && startsAt != null && startsAt!.toUtc().isAfter(DateTime.now().toUtc())) {
      return 'scheduled';
    }
    if (endsAt != null && endsAt!.toUtc().isBefore(DateTime.now().toUtc())) return 'expired';
    return status;
  }

  PromoCoupon copyWith({
    int? id,
    String? code,
    String? name,
    String? description,
    String? terms,
    String? notes,
    String? bannerImageUrl,
    String? couponType,
    double? value,
    double? maxDiscount,
    double? minCartValue,
    String? minOrderBasis,
    int? minEligibleQty,
    int? bxgyBuyQty,
    int? bxgyGetQty,
    String? scope,
    int? storeId,
    String? status,
    DateTime? startsAt,
    DateTime? endsAt,
    String? timezone,
    List<int>? validDays,
    String? validFromTime,
    String? validToTime,
    int? maxTotalRedemptions,
    int? maxPerCustomer,
    int? dailyRedemptionLimit,
    int? perCustomerDailyLimit,
    bool? firstTimeOnly,
    bool? newCustomersOnly,
    int? customerMinOrders,
    double? customerMinSpend,
    bool? requiresManualEntry,
    bool? autoApply,
    bool? autoSuggest,
    bool? visibleToAll,
    String? requiresPaymentMethod,
    bool? combinable,
    bool? combineWithDelivery,
    int? priority,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<PromoCouponProductLink>? products,
    List<PromoCouponCategoryLink>? categories,
    List<PromoCouponBrandLink>? brands,
    List<PromoCouponZoneLink>? zones,
    List<PromoCouponTier>? tiers,
  }) {
    return PromoCoupon(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      description: description ?? this.description,
      terms: terms ?? this.terms,
      notes: notes ?? this.notes,
      bannerImageUrl: bannerImageUrl ?? this.bannerImageUrl,
      couponType: couponType ?? this.couponType,
      value: value ?? this.value,
      maxDiscount: maxDiscount ?? this.maxDiscount,
      minCartValue: minCartValue ?? this.minCartValue,
      minOrderBasis: minOrderBasis ?? this.minOrderBasis,
      minEligibleQty: minEligibleQty ?? this.minEligibleQty,
      bxgyBuyQty: bxgyBuyQty ?? this.bxgyBuyQty,
      bxgyGetQty: bxgyGetQty ?? this.bxgyGetQty,
      scope: scope ?? this.scope,
      storeId: storeId ?? this.storeId,
      status: status ?? this.status,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      timezone: timezone ?? this.timezone,
      validDays: validDays ?? this.validDays,
      validFromTime: validFromTime ?? this.validFromTime,
      validToTime: validToTime ?? this.validToTime,
      maxTotalRedemptions: maxTotalRedemptions ?? this.maxTotalRedemptions,
      maxPerCustomer: maxPerCustomer ?? this.maxPerCustomer,
      dailyRedemptionLimit: dailyRedemptionLimit ?? this.dailyRedemptionLimit,
      perCustomerDailyLimit:
          perCustomerDailyLimit ?? this.perCustomerDailyLimit,
      firstTimeOnly: firstTimeOnly ?? this.firstTimeOnly,
      newCustomersOnly: newCustomersOnly ?? this.newCustomersOnly,
      customerMinOrders: customerMinOrders ?? this.customerMinOrders,
      customerMinSpend: customerMinSpend ?? this.customerMinSpend,
      requiresManualEntry: requiresManualEntry ?? this.requiresManualEntry,
      autoApply: autoApply ?? this.autoApply,
      autoSuggest: autoSuggest ?? this.autoSuggest,
      visibleToAll: visibleToAll ?? this.visibleToAll,
      requiresPaymentMethod: requiresPaymentMethod ?? this.requiresPaymentMethod,
      combinable: combinable ?? this.combinable,
      combineWithDelivery: combineWithDelivery ?? this.combineWithDelivery,
      priority: priority ?? this.priority,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      products: products ?? this.products,
      categories: categories ?? this.categories,
      brands: brands ?? this.brands,
      zones: zones ?? this.zones,
      tiers: tiers ?? this.tiers,
    );
  }

  /// Persisted coupon row (leaf columns only — associations are written
  /// separately so include/exclude modes and tiers don't collide).
  Map<String, dynamic> toRow() => {
        if (id != 0) 'id': id,
        'code': code,
        'name': name,
        'description': description,
        'terms': terms,
        'notes': notes,
        'banner_image_url': bannerImageUrl,
        'coupon_type': couponType,
        'value': value,
        'max_discount': maxDiscount > 0 ? maxDiscount : null,
        'min_cart_value': minCartValue,
        'min_order_basis': minOrderBasis,
        'min_eligible_qty': minEligibleQty == 0 ? null : minEligibleQty,
        'bxgy_buy_qty': bxgyBuyQty,
        'bxgy_get_qty': bxgyGetQty,
        'scope': scope,
        'store_id': storeId,
        'status': status,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'ends_at': endsAt?.toUtc().toIso8601String(),
        'timezone': timezone,
        'valid_days': validDays.isEmpty ? null : jsonEncode(validDays),
        'valid_from_time': validFromTime,
        'valid_to_time': validToTime,
        'max_total_redemptions': maxTotalRedemptions,
        'max_per_customer': maxPerCustomer,
        'daily_redemption_limit': dailyRedemptionLimit,
        'per_customer_daily_limit': perCustomerDailyLimit,
        'first_time_only': firstTimeOnly,
        'new_customers_only': newCustomersOnly,
        'customer_min_orders': customerMinOrders == 0 ? null : customerMinOrders,
        'customer_min_spend': customerMinSpend > 0 ? customerMinSpend : null,
        'requires_manual_entry': requiresManualEntry,
        'auto_apply': autoApply,
        'auto_suggest': autoSuggest,
        'visible_to_all': visibleToAll,
        'requires_payment_method': requiresPaymentMethod,
        'combinable': combinable,
        'combine_with_delivery': combineWithDelivery,
        'priority': priority,
      };

  factory PromoCoupon.fromJson(Map<String, dynamic> m) {
    List<dynamic> rawList(dynamic v) => v is List ? v : const [];
    return PromoCoupon(
      id: _toInt(m['id']),
      code: _toStr(m['code']),
      name: _toStr(m['name']),
      description: _toStr(m['description']),
      terms: _toStr(m['terms']),
      notes: _toStr(m['notes']),
      bannerImageUrl: _toStr(m['banner_image_url']),
      couponType: _toStr(m['coupon_type']).isEmpty ? 'percent' : _toStr(m['coupon_type']),
      value: _toNum(m['value']),
      maxDiscount: _toNum(m['max_discount']),
      minCartValue: _toNum(m['min_cart_value']),
      minOrderBasis: _toStr(m['min_order_basis']).isEmpty ? 'subtotal' : _toStr(m['min_order_basis']),
      minEligibleQty: _toInt(m['min_eligible_qty']),
      bxgyBuyQty: m['bxgy_buy_qty'] == null ? null : _toInt(m['bxgy_buy_qty']),
      bxgyGetQty: m['bxgy_get_qty'] == null ? null : _toInt(m['bxgy_get_qty']),
      scope: _toStr(m['scope']).isEmpty ? 'global' : _toStr(m['scope']),
      storeId: m['store_id'] == null ? null : _toInt(m['store_id']),
      status: _toStr(m['status']).isEmpty ? 'draft' : _toStr(m['status']),
      startsAt: m['starts_at'] == null ? null : DateTime.tryParse(m['starts_at'].toString())?.toLocal(),
      endsAt: m['ends_at'] == null ? null : DateTime.tryParse(m['ends_at'].toString())?.toLocal(),
      timezone: _toStr(m['timezone']).isEmpty ? 'Asia/Kolkata' : _toStr(m['timezone']),
      validDays: (rawList(m['valid_days'])).map(_toInt).toList(),
      validFromTime: m['valid_from_time']?.toString(),
      validToTime: m['valid_to_time']?.toString(),
      maxTotalRedemptions: m['max_total_redemptions'] == null ? null : _toInt(m['max_total_redemptions']),
      maxPerCustomer: m['max_per_customer'] == null ? null : _toInt(m['max_per_customer']),
      dailyRedemptionLimit: m['daily_redemption_limit'] == null ? null : _toInt(m['daily_redemption_limit']),
      perCustomerDailyLimit: m['per_customer_daily_limit'] == null ? null : _toInt(m['per_customer_daily_limit']),
      firstTimeOnly: m['first_time_only'] == true,
      newCustomersOnly: m['new_customers_only'] == true,
      customerMinOrders: _toInt(m['customer_min_orders']),
      customerMinSpend: _toNum(m['customer_min_spend']),
      requiresManualEntry: m['requires_manual_entry'] != false,
      autoApply: m['auto_apply'] == true,
      autoSuggest: m['auto_suggest'] == true,
      visibleToAll: m['visible_to_all'] != false,
      requiresPaymentMethod: m['requires_payment_method']?.toString(),
      combinable: m['combinable'] == true,
      combineWithDelivery: m['combine_with_delivery'] != false,
      priority: _toInt(m['priority']) == 0 ? 100 : _toInt(m['priority']),
      createdAt: _toDate(m['created_at']),
      updatedAt: _toDate(m['updated_at']),
      products: rawList(m['promo_coupon_products'])
          .map((e) => PromoCouponProductLink.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      categories: rawList(m['promo_coupon_categories'])
          .map((e) => PromoCouponCategoryLink.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      brands: rawList(m['promo_coupon_brands'])
          .map((e) => PromoCouponBrandLink.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      zones: rawList(m['promo_coupon_zones'])
          .map((e) => PromoCouponZoneLink.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      tiers: rawList(m['promo_coupon_tiers'])
          .map((e) => PromoCouponTier.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class PromoCampaign {
  final int id;
  final String name;
  final String headline;
  final String description;
  final String imageUrl;
  final String imageUrlMobile;
  final int? couponId;
  final String deepLink;
  final String terms;
  final String targetScope;
  final int? storeId;
  final String status;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int displayOrder;
  final int priority;

  const PromoCampaign({
    this.id = 0,
    this.name = '',
    this.headline = '',
    this.description = '',
    this.imageUrl = '',
    this.imageUrlMobile = '',
    this.couponId,
    this.deepLink = '',
    this.terms = '',
    this.targetScope = 'all',
    this.storeId,
    this.status = 'draft',
    this.startsAt,
    this.endsAt,
    this.displayOrder = 0,
    this.priority = 100,
  });

  bool get isNew => id == 0;

  Map<String, dynamic> toRow() => {
        if (id != 0) 'id': id,
        'name': name,
        'headline': headline,
        'description': description,
        'image_url': imageUrl,
        'image_url_mobile': imageUrlMobile,
        'coupon_id': couponId,
        'deep_link': deepLink,
        'terms': terms,
        'target_scope': targetScope,
        'store_id': storeId,
        'status': status,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'ends_at': endsAt?.toUtc().toIso8601String(),
        'display_order': displayOrder,
        'priority': priority,
      };

  factory PromoCampaign.fromJson(Map<String, dynamic> m) => PromoCampaign(
        id: _toInt(m['id']),
        name: _toStr(m['name']),
        headline: _toStr(m['headline']),
        description: _toStr(m['description']),
        imageUrl: _toStr(m['image_url']),
        imageUrlMobile: _toStr(m['image_url_mobile']),
        couponId: m['coupon_id'] == null ? null : _toInt(m['coupon_id']),
        deepLink: _toStr(m['deep_link']),
        terms: _toStr(m['terms']),
        targetScope: _toStr(m['target_scope']).isEmpty ? 'all' : _toStr(m['target_scope']),
        storeId: m['store_id'] == null ? null : _toInt(m['store_id']),
        status: _toStr(m['status']).isEmpty ? 'draft' : _toStr(m['status']),
        startsAt: m['starts_at'] == null ? null : DateTime.tryParse(m['starts_at'].toString())?.toLocal(),
        endsAt: m['ends_at'] == null ? null : DateTime.tryParse(m['ends_at'].toString())?.toLocal(),
        displayOrder: _toInt(m['display_order']),
        priority: _toInt(m['priority']) == 0 ? 100 : _toInt(m['priority']),
      );

  PromoCampaign copyWith({
    int? id,
    String? name,
    String? headline,
    String? description,
    String? imageUrl,
    String? imageUrlMobile,
    int? couponId,
    String? deepLink,
    String? terms,
    String? targetScope,
    int? storeId,
    String? status,
    DateTime? startsAt,
    DateTime? endsAt,
    int? displayOrder,
    int? priority,
  }) {
    return PromoCampaign(
      id: id ?? this.id,
      name: name ?? this.name,
      headline: headline ?? this.headline,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrlMobile: imageUrlMobile ?? this.imageUrlMobile,
      couponId: couponId ?? this.couponId,
      deepLink: deepLink ?? this.deepLink,
      terms: terms ?? this.terms,
      targetScope: targetScope ?? this.targetScope,
      storeId: storeId ?? this.storeId,
      status: status ?? this.status,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      displayOrder: displayOrder ?? this.displayOrder,
      priority: priority ?? this.priority,
    );
  }
}

class PromoDeliveryRule {
  final int id;
  final String name;
  final String ruleScope; // global | store | zone
  final int? storeId;
  final int? zoneId;
  final String ruleType; // flat | free_above | base_plus_distance | surcharge
  final double baseFee;
  final double freeAbove;
  final double perKm;
  final double minFee;
  final double maxFee;
  final double expressSurcharge;
  final double peakSurcharge;
  final int priority;
  final bool isActive;
  final DateTime? startsAt;
  final DateTime? endsAt;

  const PromoDeliveryRule({
    this.id = 0,
    this.name = 'Delivery rule',
    this.ruleScope = 'global',
    this.storeId,
    this.zoneId,
    this.ruleType = 'flat',
    this.baseFee = 0,
    this.freeAbove = 0,
    this.perKm = 0,
    this.minFee = 0,
    this.maxFee = 0,
    this.expressSurcharge = 0,
    this.peakSurcharge = 0,
    this.priority = 100,
    this.isActive = true,
    this.startsAt,
    this.endsAt,
  });

  bool get isNew => id == 0;

  Map<String, dynamic> toRow() => {
        if (id != 0) 'id': id,
        'name': name,
        'rule_scope': ruleScope,
        'store_id': storeId,
        'zone_id': zoneId,
        'rule_type': ruleType,
        'base_fee': baseFee,
        'free_above': freeAbove > 0 ? freeAbove : null,
        'per_km': perKm,
        'min_fee': minFee > 0 ? minFee : null,
        'max_fee': maxFee > 0 ? maxFee : null,
        'express_surcharge': expressSurcharge,
        'peak_surcharge': peakSurcharge,
        'priority': priority,
        'is_active': isActive,
        'starts_at': startsAt?.toUtc().toIso8601String(),
        'ends_at': endsAt?.toUtc().toIso8601String(),
      };

  factory PromoDeliveryRule.fromJson(Map<String, dynamic> m) => PromoDeliveryRule(
        id: _toInt(m['id']),
        name: _toStr(m['name']),
        ruleScope: _toStr(m['rule_scope']).isEmpty ? 'global' : _toStr(m['rule_scope']),
        storeId: m['store_id'] == null ? null : _toInt(m['store_id']),
        zoneId: m['zone_id'] == null ? null : _toInt(m['zone_id']),
        ruleType: _toStr(m['rule_type']).isEmpty ? 'flat' : _toStr(m['rule_type']),
        baseFee: _toNum(m['base_fee']),
        freeAbove: _toNum(m['free_above']),
        perKm: _toNum(m['per_km']),
        minFee: _toNum(m['min_fee']),
        maxFee: _toNum(m['max_fee']),
        expressSurcharge: _toNum(m['express_surcharge']),
        peakSurcharge: _toNum(m['peak_surcharge']),
        priority: _toInt(m['priority']) == 0 ? 100 : _toInt(m['priority']),
        isActive: m['is_active'] != false,
        startsAt: m['starts_at'] == null ? null : DateTime.tryParse(m['starts_at'].toString())?.toLocal(),
        endsAt: m['ends_at'] == null ? null : DateTime.tryParse(m['ends_at'].toString())?.toLocal(),
      );

  PromoDeliveryRule copyWith({
    int? id,
    String? name,
    String? ruleScope,
    int? storeId,
    int? zoneId,
    String? ruleType,
    double? baseFee,
    double? freeAbove,
    double? perKm,
    double? minFee,
    double? maxFee,
    double? expressSurcharge,
    double? peakSurcharge,
    int? priority,
    bool? isActive,
    DateTime? startsAt,
    DateTime? endsAt,
  }) {
    return PromoDeliveryRule(
      id: id ?? this.id,
      name: name ?? this.name,
      ruleScope: ruleScope ?? this.ruleScope,
      storeId: storeId ?? this.storeId,
      zoneId: zoneId ?? this.zoneId,
      ruleType: ruleType ?? this.ruleType,
      baseFee: baseFee ?? this.baseFee,
      freeAbove: freeAbove ?? this.freeAbove,
      perKm: perKm ?? this.perKm,
      minFee: minFee ?? this.minFee,
      maxFee: maxFee ?? this.maxFee,
      expressSurcharge: expressSurcharge ?? this.expressSurcharge,
      peakSurcharge: peakSurcharge ?? this.peakSurcharge,
      priority: priority ?? this.priority,
      isActive: isActive ?? this.isActive,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
    );
  }
}

class PromoRedemption {
  final int id;
  final int couponId;
  final String customerId;
  final int? orderId;
  final int? storeId;
  final String code;
  final double subtotal;
  final double productDiscount;
  final double deliveryDiscount;
  final double totalDiscount;
  final String status;
  final String reason;
  final DateTime createdAt;
  final DateTime? finalizedAt;
  final String couponName;

  const PromoRedemption({
    required this.id,
    required this.couponId,
    required this.customerId,
    this.orderId,
    this.storeId,
    required this.code,
    required this.subtotal,
    required this.productDiscount,
    required this.deliveryDiscount,
    required this.totalDiscount,
    required this.status,
    this.reason = '',
    required this.createdAt,
    this.finalizedAt,
    this.couponName = '',
  });

  factory PromoRedemption.fromJson(Map<String, dynamic> m) {
    final coupon = m['promo_coupons'];
    return PromoRedemption(
      id: _toInt(m['id']),
      couponId: _toInt(m['coupon_id']),
      customerId: _toStr(m['customer_id']),
      orderId: m['order_id'] == null ? null : _toInt(m['order_id']),
      storeId: m['store_id'] == null ? null : _toInt(m['store_id']),
      code: _toStr(m['code']),
      subtotal: _toNum(m['subtotal']),
      productDiscount: _toNum(m['product_discount']),
      deliveryDiscount: _toNum(m['delivery_discount']),
      totalDiscount: _toNum(m['total_discount']),
      status: _toStr(m['status']).isEmpty ? 'reserved' : _toStr(m['status']),
      reason: _toStr(m['reason']),
      createdAt: _toDate(m['created_at']),
      finalizedAt: m['finalized_at'] == null ? null : DateTime.tryParse(m['finalized_at'].toString())?.toLocal(),
      couponName: coupon is Map ? _toStr(coupon['name']) : '',
    );
  }
}

class PromoDashboardStats {
  final int couponsTotal;
  final int couponsActive;
  final int couponsScheduled;
  final int couponsExpired;
  final int couponsPaused;
  final int redemptionsTotal;
  final int redemptionsInWindow;
  final double discountTotal;
  final double deliveryDiscountTotal;
  final int ordersWithPromo;
  final double promoRevenue;
  final double promoAov;
  final int reversedTotal;
  final List<Map<String, dynamic>> topCoupons;
  final List<Map<String, dynamic>> expiringSoon;
  final List<Map<String, dynamic>> nearLimits;

  const PromoDashboardStats({
    this.couponsTotal = 0,
    this.couponsActive = 0,
    this.couponsScheduled = 0,
    this.couponsExpired = 0,
    this.couponsPaused = 0,
    this.redemptionsTotal = 0,
    this.redemptionsInWindow = 0,
    this.discountTotal = 0,
    this.deliveryDiscountTotal = 0,
    this.ordersWithPromo = 0,
    this.promoRevenue = 0,
    this.promoAov = 0,
    this.reversedTotal = 0,
    this.topCoupons = const [],
    this.expiringSoon = const [],
    this.nearLimits = const [],
  });

  factory PromoDashboardStats.fromJson(Map<String, dynamic> m) {
    List<Map<String, dynamic>> listOf(String k) => (m[k] is List)
        ? (m[k] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : const [];
    return PromoDashboardStats(
      couponsTotal: _toInt(m['coupons_total']),
      couponsActive: _toInt(m['coupons_active']),
      couponsScheduled: _toInt(m['coupons_scheduled']),
      couponsExpired: _toInt(m['coupons_expired']),
      couponsPaused: _toInt(m['coupons_paused']),
      redemptionsTotal: _toInt(m['redemptions_total']),
      redemptionsInWindow: _toInt(m['redemptions_in_window']),
      discountTotal: _toNum(m['discount_total']),
      deliveryDiscountTotal: _toNum(m['delivery_discount_total']),
      ordersWithPromo: _toInt(m['orders_with_promo']),
      promoRevenue: _toNum(m['promo_revenue']),
      promoAov: _toNum(m['promo_aov']),
      reversedTotal: _toInt(m['reversed_total']),
      topCoupons: listOf('top_coupons'),
      expiringSoon: listOf('expiring_soon'),
      nearLimits: listOf('near_limits'),
    );
  }
}

/// Verified coupon result from `grocery_validate_coupon`.
class PromoValidation {
  final bool valid;
  final String reason;
  final int? couponId;
  final String code;
  final String name;
  final String couponType;
  final double eligibleSubtotal;
  final double minCartValue;
  final double productDiscount;
  final double deliveryDiscount;
  final double totalDiscount;
  final double subtotal;
  final double deliveryCharge;

  const PromoValidation({
    required this.valid,
    required this.reason,
    this.couponId,
    this.code = '',
    this.name = '',
    this.couponType = '',
    this.eligibleSubtotal = 0,
    this.minCartValue = 0,
    this.productDiscount = 0,
    this.deliveryDiscount = 0,
    this.totalDiscount = 0,
    this.subtotal = 0,
    this.deliveryCharge = 0,
  });

  factory PromoValidation.fromJson(Map<String, dynamic> m) => PromoValidation(
        valid: m['valid'] == true,
        reason: _toStr(m['reason']),
        couponId: m['coupon_id'] == null ? null : _toInt(m['coupon_id']),
        code: _toStr(m['code']),
        name: _toStr(m['name']),
        couponType: _toStr(m['coupon_type']),
        eligibleSubtotal: _toNum(m['eligible_subtotal']),
        minCartValue: _toNum(m['min_cart_value']),
        productDiscount: _toNum(m['product_discount']),
        deliveryDiscount: _toNum(m['delivery_discount']),
        totalDiscount: _toNum(m['total_discount']),
        subtotal: _toNum(m['subtotal']),
        deliveryCharge: _toNum(m['delivery_charge']),
      );
}