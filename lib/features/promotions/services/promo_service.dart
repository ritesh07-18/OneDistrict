import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/promotions/models/promo_models.dart';

/// Raised when a promotions RPC returns a known application error code.
class PromoException implements Exception {
  final String code;
  final String raw;
  PromoException(this.code, [this.raw = '']);
  @override
  String toString() => raw.isNotEmpty ? '$code ($raw)' : code;
}

/// Data layer for the grocery promotions / coupons / delivery-pricing module.
/// The authoritative math lives on the server (`promo_evaluate_coupon`,
/// `promo_compute_delivery`, `grocery_validate_coupon`, `grocery_place_order`).
/// This service only reads the same state and saves admin edits (gated by
/// `public.promo_is_admin()` via RLS). Customer-facing totals are always
/// re-verified by the server at order time.
class PromoService {
  static SupabaseClient get _client => Supabase.instance.client;

  // ------------------------------------------------------------------
  // COUPONS
  // ------------------------------------------------------------------

  static const String _couponSelect =
      '*, promo_coupon_products(product_id, mode), '
      'promo_coupon_categories(category_id, mode), '
      'promo_coupon_brands(brand, mode), '
      'promo_coupon_zones(zone_id), '
      'promo_coupon_tiers(min_value, tier_type, value)';

  static Future<List<PromoCoupon>> fetchCoupons() async {
    final data = await _client
        .from('promo_coupons')
        .select(_couponSelect)
        .order('updated_at', ascending: false)
        .limit(500);
    return data
        .map((e) => PromoCoupon.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Inserts or updates a coupon and replaces its product/category/brand/zone
  /// and tier associations in the same sequence (best-effort atomicity).
  static Future<int> saveCoupon(PromoCoupon c) async {
    if (c.isNew) {
      final inserted = await _client
          .from('promo_coupons')
          .insert(c.toRow())
          .select('id')
          .single();
      final id = (inserted['id'] as num).toInt();
      await _replaceAssociations(id, c);
      return id;
    }
    final row = c.toRow()..remove('id');
    await _client.from('promo_coupons').update(row).eq('id', c.id);
    await _replaceAssociations(c.id, c);
    return c.id;
  }

  static Future<void> _replaceAssociations(int id, PromoCoupon c) async {
    await _client.from('promo_coupon_products').delete().eq('coupon_id', id);
    if (c.products.isNotEmpty) {
      await _client.from('promo_coupon_products').insert(
            c.products.map((e) => e.toJson()).toList(),
          );
    }
    await _client.from('promo_coupon_categories').delete().eq('coupon_id', id);
    if (c.categories.isNotEmpty) {
      await _client.from('promo_coupon_categories').insert(
            c.categories.map((e) => e.toJson()).toList(),
          );
    }
    await _client.from('promo_coupon_brands').delete().eq('coupon_id', id);
    if (c.brands.isNotEmpty) {
      await _client.from('promo_coupon_brands').insert(
            c.brands.map((e) => e.toJson()).toList(),
          );
    }
    await _client.from('promo_coupon_zones').delete().eq('coupon_id', id);
    if (c.zones.isNotEmpty) {
      await _client.from('promo_coupon_zones').insert(
            c.zones.map((e) => e.toJson()).toList(),
          );
    }
    await _client.from('promo_coupon_tiers').delete().eq('coupon_id', id);
    if (c.tiers.isNotEmpty) {
      await _client.from('promo_coupon_tiers').insert(
            c.tiers.map((e) => e.toJson()).toList(),
          );
    }
  }

  static Future<void> setCouponStatus(int id, String status) =>
      _client.from('promo_coupons').update({'status': status}).eq('id', id);

  static Future<void> deleteCoupon(int id) =>
      _client.from('promo_coupons').delete().eq('id', id);

  // ------------------------------------------------------------------
  // CAMPAIGNS
  // ------------------------------------------------------------------

  static Future<List<PromoCampaign>> fetchCampaigns() async {
    final data = await _client
        .from('promo_campaigns')
        .select()
        .order('display_order', ascending: true)
        .order('created_at', ascending: false)
        .limit(500);
    return data
        .map((e) => PromoCampaign.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Active campaigns only, for the customer-facing promotion rail.
  static Future<List<PromoCampaign>> fetchActiveCampaigns({int limit = 12}) async {
    final data = await _client
        .from('promo_campaigns')
        .select()
        .eq('status', 'active')
        .lte('starts_at', DateTime.now().toUtc().toIso8601String())
        .or('ends_at.is.null,ends_at.gt.${DateTime.now().toUtc().toIso8601String()}')
        .order('display_order', ascending: true)
        .limit(limit);
    return data
        .map((e) => PromoCampaign.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// All delivery zones (any store) so coupon zone-scoping can be picked.
  static Future<List<Map<String, dynamic>>> fetchZones() async {
    final data = await _client
        .from('grocery_delivery_zones')
        .select('id, name, store_id, is_active')
        .order('name', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<int> saveCampaign(PromoCampaign c) async {
    if (c.isNew) {
      final inserted = await _client
          .from('promo_campaigns')
          .insert(c.toRow())
          .select('id')
          .single();
      return (inserted['id'] as num).toInt();
    }
    final row = c.toRow()..remove('id');
    await _client.from('promo_campaigns').update(row).eq('id', c.id);
    return c.id;
  }

  static Future<void> deleteCampaign(int id) =>
      _client.from('promo_campaigns').delete().eq('id', id);

  /// Just the code + name of a coupon, for the customer campaign sheet.
  static Future<Map<String, dynamic>?> fetchCouponBrief(int id) async {
    final data = await _client
        .from('promo_coupons')
        .select('code, name')
        .eq('id', id)
        .maybeSingle();
    return data == null ? null : Map<String, dynamic>.from(data);
  }

  // ------------------------------------------------------------------
  // DELIVERY PRICING RULES
  // ------------------------------------------------------------------

  static Future<List<PromoDeliveryRule>> fetchDeliveryRules() async {
    final data = await _client
        .from('promo_delivery_rules')
        .select()
        .order('rule_scope', ascending: true)
        .order('priority', ascending: true);
    return data
        .map((e) => PromoDeliveryRule.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<int> saveDeliveryRule(PromoDeliveryRule r) async {
    if (r.isNew) {
      final inserted = await _client
          .from('promo_delivery_rules')
          .insert(r.toRow())
          .select('id')
          .single();
      return (inserted['id'] as num).toInt();
    }
    final row = r.toRow()..remove('id');
    await _client.from('promo_delivery_rules').update(row).eq('id', r.id);
    return r.id;
  }

  static Future<void> deleteDeliveryRule(int id) =>
      _client.from('promo_delivery_rules').delete().eq('id', id);

  // ------------------------------------------------------------------
  // SETTINGS + REDEMPTIONS + DASHBOARD
  // ------------------------------------------------------------------

  static Future<Map<String, String>> fetchSettings() async {
    final data = await _client.from('promo_settings').select('key, value');
    return {
      for (final e in data)
        e['key']?.toString() ?? '': e['value']?.toString() ?? '',
    };
  }

  static Future<void> saveSettings(Map<String, String> settings) async {
    for (final entry in settings.entries) {
      await _client.from('promo_settings').upsert({
        'key': entry.key,
        'value': entry.value,
      });
    }
  }

  static Future<List<PromoRedemption>> fetchRedemptions({int limit = 200}) async {
    final data = await _client
        .from('promo_redemptions')
        .select('*, promo_coupons(name)')
        .order('created_at', ascending: false)
        .limit(limit);
    return data
        .map((e) => PromoRedemption.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<PromoDashboardStats> dashboardStats({
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _client.rpc('promo_dashboard_stats', params: {
      'p_from': from?.toUtc().toIso8601String(),
      'p_to': to?.toUtc().toIso8601String(),
    });
    return PromoDashboardStats.fromJson(
        Map<String, dynamic>.from(res is Map ? res : {}));
  }

  // ------------------------------------------------------------------
  // CUSTOMER-FACING (used by checkout; totals are re-verified server-side)
  // ------------------------------------------------------------------

  /// Server-calculated delivery fee after `promo_delivery_rules`.
  static Future<Map<String, dynamic>> computeDelivery({
    required int storeId,
    double? latitude,
    double? longitude,
    double subtotal = 0,
    int itemCount = 0,
  }) async {
    final res = await _client.rpc('promo_compute_delivery', params: {
      'p_store_id': storeId,
      'p_lat': latitude,
      'p_lng': longitude,
      'p_subtotal': subtotal,
      'p_item_count': itemCount,
    });
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  /// Preview a coupon against the live cart, strictly server-computed.
  static Future<PromoValidation> validateCoupon({
    required int storeId,
    double? latitude,
    double? longitude,
    required List<Map<String, dynamic>> items,
    required String couponCode,
  }) async {
    final res = await _client.rpc('grocery_validate_coupon', params: {
      'p_store_id': storeId,
      'p_lat': latitude,
      'p_lng': longitude,
      'p_items': items,
      'p_coupon_code': couponCode,
    });
    return PromoValidation.fromJson(Map<String, dynamic>.from(res is Map ? res : {}));
  }

  /// Human readable message key for a known coupon error code.
  static String? errorKeyFor(String? reason) {
    switch (reason) {
      case 'COUPON_NOT_FOUND':
        return 'coupon_not_found';
      case 'COUPON_INACTIVE':
      case 'COUPON_PAUSED':
        return 'coupon_inactive';
      case 'COUPON_NOT_STARTED':
        return 'coupon_not_started';
      case 'COUPON_EXPIRED':
        return 'coupon_expired';
      case 'COUPON_NOT_TODAY':
        return 'coupon_not_today';
      case 'COUPON_OUTSIDE_HOURS':
        return 'coupon_outside_hours';
      case 'COUPON_WRONG_STORE':
        return 'coupon_wrong_store';
      case 'COUPON_NOT_ELIGIBLE':
        return 'coupon_not_eligible';
      case 'COUPON_FIRST_ORDER_ONLY':
        return 'coupon_first_order_only';
      case 'COUPON_MIN_CART':
        return 'coupon_min_cart';
      case 'COUPON_MIN_QTY':
        return 'coupon_min_qty';
      case 'COUPON_USAGE_LIMIT':
      case 'COUPON_DAILY_LIMIT':
      case 'COUPON_CUSTOMER_LIMIT':
      case 'COUPON_CUSTOMER_DAILY_LIMIT':
        return 'coupon_usage_limit';
      case 'COUPON_INVALID_CONFIG':
        return 'coupon_invalid';
      default:
        return null;
    }
  }
}