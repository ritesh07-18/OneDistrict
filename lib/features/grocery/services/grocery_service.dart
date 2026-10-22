import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/core/constants/app_constants.dart';

/// Raised when a grocery RPC returns a known application error code
/// (e.g. STORE_CLOSED, OUTSIDE_SERVICE_AREA, ORDER_LOCKED ...).
class GroceryException implements Exception {
  final String code;
  final String raw;
  GroceryException(this.code, [this.raw = '']);
  @override
  String toString() => raw.isNotEmpty ? '$code ($raw)' : code;
}

/// Data layer for the grocery ordering & delivery system.
/// All mutations go through SECURITY DEFINER RPCs so the backend enforces
/// the order state machine regardless of which client calls.
class GroceryService {
  static String? get userId => Supabase.instance.client.auth.currentUser?.id;

  static bool get isAdmin {
    final meta = Supabase.instance.client.auth.currentUser?.userMetadata ?? {};
    return meta['is_admin'] == true ||
        Supabase.instance.client.auth.currentUser?.email == kAdminEmail;
  }

  // ------------------------------------------------------------------
  // CATALOG
  // ------------------------------------------------------------------

  static Future<List<GroceryStore>> fetchStores() async {
    final data = await Supabase.instance.client
        .from('grocery_shops')
        .select()
        .eq('is_active', true)
        .order('created_at', ascending: true);
    return data.map((e) => GroceryStore.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Stores the logged-in user owns (matches `grocery_shops.store_owner_id`).
  static Future<List<GroceryStore>> fetchMyStores() async {
    final uid = userId;
    if (uid == null) return [];
    final data = await Supabase.instance.client
        .from('grocery_shops')
        .select()
        .eq('store_owner_id', uid)
        .order('created_at', ascending: true);
    return data.map((e) => GroceryStore.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<GroceryStore?> fetchStore(int storeId) async {
    final data = await Supabase.instance.client
        .from('grocery_shops')
        .select()
        .eq('id', storeId)
        .maybeSingle();
    if (data == null) return null;
    return GroceryStore.fromJson(Map<String, dynamic>.from(data));
  }

  /// Update editable store settings. Allowed for admins and the store owner.
  static Future<void> updateStore(
    int storeId, {
    required String name,
    required String location,
    required String phone,
    required String description,
    String imageUrl = '',
    String operatingStatus = 'open',
    String nextOpenTime = '',
    bool deliveryAvailable = true,
    String deliveryInfo = '',
    String expectedDeliveryWindow = 'Same-day delivery',
    double serviceRadiusKm = 5,
    String openingHours = '',
    String closingHours = '',
    double minimumOrderValue = 0,
    double? latitude,
    double? longitude,
    String gstin = '',
  }) async {
    try {
      await Supabase.instance.client
          .from('grocery_shops')
          .update({
            'name': name,
            'location': location,
            'phone': phone,
            'description': description,
            'image_url': imageUrl,
            'operating_status': operatingStatus,
            'next_open_time': nextOpenTime,
            'delivery_available': deliveryAvailable,
            'delivery_info': deliveryInfo,
            'expected_delivery_window': expectedDeliveryWindow,
            'service_radius_km': serviceRadiusKm,
            'opening_hours': openingHours,
            'closing_hours': closingHours,
            'minimum_order_value': minimumOrderValue,
            'gstin': gstin,
            if (latitude != null && longitude != null) 'latitude': latitude,
            if (latitude != null && longitude != null) 'longitude': longitude,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', storeId);
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('new row violates row-level security policy') ||
          raw.contains('row-level security policy')) {
        throw GroceryException('NEW_ROW_VIOLATES_RLS', raw);
      }
      throw GroceryException('SAVE_FAILED', raw);
    }
  }

  static Future<List<GroceryCategory>> fetchCategories(int storeId) async {
    final data = await Supabase.instance.client
        .from('grocery_categories')
        .select()
        .eq('store_id', storeId)
        .order('sort_order', ascending: true)
        .order('id', ascending: true);
    return data.map((e) => GroceryCategory.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<List<GroceryProduct>> fetchProducts(
    int storeId, {
    int? categoryId,
    String? search,
    int? offset,
    int? limit,
  }) async {
    var q = Supabase.instance.client
        .from('v_grocery_catalog')
        .select()
        .eq('store_id', storeId);
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (search != null && search.trim().isNotEmpty) {
      q = q.ilike('name', '%${search.trim()}%');
    }
    var q2 = q.order('sort_order', ascending: true).order('name', ascending: true);
    if (offset != null && limit != null) {
      q2 = q2.range(offset, offset + limit - 1);
    }
    final data = await q2;
    return data.map((e) => GroceryProduct.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<ConfigMap> fetchConfig() async {
    final data = await Supabase.instance.client.from('grocery_config').select();
    return ConfigMap({
      for (final row in data)
        row['key']?.toString() ?? '': row['value']?.toString() ?? '',
    });
  }

  // ------------------------------------------------------------------
  // DELIVERY AREA (per-store service radius + optional zones)
  // ------------------------------------------------------------------

  /// Authoritative answer to "does this store deliver here, and at what
  /// charge / minimum order?". Mirrors what `grocery_place_order` enforces.
  static Future<Map<String, dynamic>> checkDelivery({
    required int storeId,
    double? latitude,
    double? longitude,
    double subtotal = 0,
    int itemCount = 0,
  }) async {
    final res = await _rpc('grocery_check_delivery', {
      'p_store_id': storeId,
      'p_lat': latitude,
      'p_lng': longitude,
      'p_subtotal': subtotal,
      'p_item_count': itemCount,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<List<Map<String, dynamic>>> fetchDeliveryZones(
      int storeId) async {
    final data = await Supabase.instance.client
        .from('grocery_delivery_zones')
        .select()
        .eq('store_id', storeId)
        .order('id', ascending: true);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<void> saveDeliveryZone({
    int? id,
    required int storeId,
    required String name,
    required String zoneType,
    double? centerLat,
    double? centerLng,
    double? radiusKm,
    List<Map<String, double>>? polygon,
    double? deliveryCharge,
    double? freeDeliveryThreshold,
    double? minOrderValue,
    bool isActive = true,
  }) async {
    final row = <String, dynamic>{
      'store_id': storeId,
      'name': name,
      'zone_type': zoneType,
      'center_lat': centerLat,
      'center_lng': centerLng,
      'radius_km': radiusKm,
      'polygon': polygon,
      'delivery_charge': deliveryCharge,
      'free_delivery_threshold': freeDeliveryThreshold,
      'min_order_value': minOrderValue,
      'is_active': isActive,
    };
    try {
      if (id == null) {
        await Supabase.instance.client.from('grocery_delivery_zones').insert(row);
      } else {
        await Supabase.instance.client
            .from('grocery_delivery_zones')
            .update(row)
            .eq('id', id);
      }
    } catch (e) {
      throw GroceryException('SAVE_FAILED', e.toString());
    }
  }

  static Future<void> deleteDeliveryZone(int id) async {
    try {
      await Supabase.instance.client
          .from('grocery_delivery_zones')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw GroceryException('DELETE_FAILED', e.toString());
    }
  }

  // ------------------------------------------------------------------
  // ADMIN: PRODUCT & CATALOG MANAGEMENT
  // ------------------------------------------------------------------

  static Future<List<GroceryProduct>> fetchAllProductsAdmin(int storeId) async {
    final data = await Supabase.instance.client
        .from('grocery_products')
        .select()
        .eq('shop_id', storeId)
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return data
        .map((e) => Map<String, dynamic>.from(e)..['store_id'] = storeId)
        .map((e) => GroceryProduct.fromJson(e))
        .toList();
  }

  /// Search the global product catalog (every item name across all shops).
  /// Returns suggestions the vendor can tap to prefill the add-product form.
  static Future<List<CatalogItem>> searchCatalogSuggestions(String query) async {
    final q = query.trim();
    if (q.length < 2) return [];
    final data = await Supabase.instance.client
        .from('grocery_catalog_items')
        .select()
        .ilike('name', '%$q%')
        .order('name', ascending: true)
        .limit(15);
    return data.map((e) => CatalogItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  // ------------------------------------------------------------------
  // SHOPPING LIST REQUESTS (customer uploads list image)
  // ------------------------------------------------------------------

  /// Upload a shopping list image and create a request for the store.
  static Future<Map<String, dynamic>> submitListRequest({
    required int storeId,
    required String imageUrl,
    String customerName = '',
    String customerPhone = '',
    String note = '',
  }) async {
    final uid = userId;
    if (uid == null) throw GroceryException('LOGIN_REQUIRED');
    final data = await Supabase.instance.client
        .from('grocery_list_requests')
        .insert({
          'store_id': storeId,
          'user_id': uid,
          'customer_name': customerName,
          'customer_phone': customerPhone,
          'image_url': imageUrl,
          'note': note,
          'status': 'pending',
        })
        .select()
        .single();
    return Map<String, dynamic>.from(data);
  }

  /// Customer: their own list requests for a store.
  static Future<List<GroceryListRequest>> fetchMyListRequests(int storeId) async {
    final uid = userId;
    if (uid == null) return [];
    final data = await Supabase.instance.client
        .from('grocery_list_requests')
        .select()
        .eq('store_id', storeId)
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return data.map((e) => GroceryListRequest.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Staff: all list requests for a store.
  static Future<List<GroceryListRequest>> fetchStoreListRequests(int storeId) async {
    final data = await Supabase.instance.client
        .from('grocery_list_requests')
        .select()
        .eq('store_id', storeId)
        .order('created_at', ascending: false);
    return data.map((e) => GroceryListRequest.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Admin: every list request in the system with its store name.
  static Future<List<GroceryListRequest>> fetchAllListRequests() async {
    final data = await Supabase.instance.client
        .from('grocery_list_requests')
        .select('*, grocery_shops(name)')
        .order('created_at', ascending: false);
    return data.map((e) => GroceryListRequest.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Staff: update status and/or feedback for a list request.
  static Future<void> updateListRequestFeedback(int id, {required String status, required String feedback}) async {
    await Supabase.instance.client
        .from('grocery_list_requests')
        .update({
          'status': status,
          'feedback': feedback,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', id);
  }

  /// Delete a list request. Admin only — the DELETE policy on
  /// `grocery_list_requests` rejects everyone else at the database layer.
  ///
  /// The deletion is *verified*: we delete with `RETURNING id` and throw if
  /// no row was actually removed (RLS hiding the row, missing policy, or an
  /// already-deleted row all surface as zero affected rows instead of a
  /// misleading success). The uploaded image in the `grocery-lists` storage
  /// bucket is also removed so no orphaned object is left behind.
  static Future<void> deleteListRequest(int id) async {
    if (!isAdmin) throw GroceryException('UNAUTHORIZED');

    // Capture the image URL first — after the row is gone we can't read it.
    var imageUrl = '';
    try {
      final row = await Supabase.instance.client
          .from('grocery_list_requests')
          .select('image_url')
          .eq('id', id)
          .maybeSingle();
      if (row != null) imageUrl = row['image_url']?.toString() ?? '';
    } catch (_) {
      // Proceed even if the pre-read fails; the delete is the source of truth.
    }

    final removed = await Supabase.instance.client
        .from('grocery_list_requests')
        .delete()
        .eq('id', id)
        .select('id');
    if (removed.isEmpty) {
      throw GroceryException('DELETE_FAILED');
    }

    if (imageUrl.isNotEmpty) {
      try {
        final marker = '/object/public/grocery-lists/';
        final idx = imageUrl.indexOf(marker);
        if (idx != -1) {
          final path = imageUrl.substring(idx + marker.length);
          if (path.isNotEmpty) {
            await Supabase.instance.client.storage.from('grocery-lists').remove([path]);
          }
        }
      } catch (_) {
        // Best-effort cleanup; the database row (source of truth) is already gone.
      }
    }
  }

  /// Uploads a product image to the public `grocery-products` bucket and
  /// returns its public URL. The bytes are compressed to JPEG first so the
  /// stored object stays small. Returns an empty string only when [raw] is
  /// empty; upload failures surface as a [GroceryException].
  static Future<String> uploadProductImage(Uint8List raw) =>
      _uploadImage(raw, bucket: 'grocery-products', folder: 'products');

  /// Uploads a store image to the public `grocery-stores` bucket and returns
  /// its public URL. See [uploadProductImage] for the compression contract.
  static Future<String> uploadStoreImage(Uint8List raw) =>
      _uploadImage(raw, bucket: 'grocery-stores', folder: 'stores');

  static Future<String> _uploadImage(
    Uint8List raw, {
    required String bucket,
    required String folder,
  }) async {
    if (raw.isEmpty) return '';
    final uid = userId ?? 'anon';
    final compressed = await FlutterImageCompress.compressWithList(
      raw,
      quality: 60,
      format: CompressFormat.jpeg,
    );
    final bytes = compressed.isEmpty ? raw : compressed;
    final path = '$folder/${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    try {
      await Supabase.instance.client.storage.from(bucket).uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(upsert: true, cacheControl: '31536000'),
          );
    } catch (e) {
      throw GroceryException('IMAGE_UPLOAD_FAILED', e.toString());
    }
    return Supabase.instance.client.storage.from(bucket).getPublicUrl(path);
  }

  static Future<int> createProduct({
    required int storeId,
    required String name,
    required num price,
    num? mrp,
    required String unit,
    String brand = '',
    String description = '',
    String imageUrl = '',
    bool inStock = true,
    bool isAvailable = true,
    bool isHidden = false,
    int sortOrder = 0,
    int? categoryId,
    double gstRate = 0,
    String hsnCode = '',
    double costPrice = 0,
  }) async {
    final data = await Supabase.instance.client.from('grocery_products').insert({
      'shop_id': storeId,
      'name': name,
      'price': price,
      'mrp': mrp,
      'unit': unit,
      'brand': brand,
      'description': description,
      'image_url': imageUrl,
      'in_stock': inStock,
      'is_available': isAvailable,
      'is_hidden': isHidden,
      'sort_order': sortOrder,
      'category_id': categoryId,
      'gst_rate': gstRate,
      'hsn_code': hsnCode,
      'cost_price': costPrice,
    }).select();
    if (data.isEmpty) throw GroceryException('SAVE_FAILED');
    final id = data.first['id'];
    return id is num ? id.toInt() : int.tryParse(id?.toString() ?? '') ?? 0;
  }

  static Future<void> updateProduct(
    int productId, {
    required String name,
    required num price,
    num? mrp,
    required String unit,
    String brand = '',
    String description = '',
    String imageUrl = '',
    bool inStock = true,
    bool isAvailable = true,
    bool isHidden = false,
    int sortOrder = 0,
    int? categoryId,
    double gstRate = 0,
    String hsnCode = '',
    double costPrice = 0,
  }) async {
    await Supabase.instance.client.from('grocery_products').update({
      'name': name,
      'price': price,
      'mrp': mrp,
      'unit': unit,
      'brand': brand,
      'description': description,
      'image_url': imageUrl,
      'in_stock': inStock,
      'is_available': isAvailable,
      'is_hidden': isHidden,
      'sort_order': sortOrder,
      'category_id': categoryId,
      'gst_rate': gstRate,
      'hsn_code': hsnCode,
      'cost_price': costPrice,
    }).eq('id', productId);
  }

  static Future<void> deleteProduct(int productId) async {
    final removed = await Supabase.instance.client
        .from('grocery_products')
        .delete()
        .eq('id', productId)
        .select('id');
    if (removed.isEmpty) throw GroceryException('DELETE_FAILED');
  }

  /// Admin-only profit summary for a date window. Revenue is what customers
  /// paid; cost is the live product cost on the effective ordered quantity.
  static Future<Map<String, dynamic>> fetchMarginReport({
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _rpc('grocery_margin_report', {
      'p_from': from?.toUtc().toIso8601String(),
      'p_to': to?.toUtc().toIso8601String(),
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  /// Safe seller profile (name, address, GSTIN) for the tax invoice.
  static Future<Map<String, dynamic>> fetchStoreInvoiceProfile(int storeId) async {
    final res = await _rpc('grocery_store_invoice_profile', {
      'p_store_id': storeId,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<int?> createCategory(int storeId, String name, {int sortOrder = 0}) async {
    final data = await Supabase.instance.client
        .from('grocery_categories')
        .insert({'store_id': storeId, 'name': name, 'sort_order': sortOrder})
        .select();
    if (data.isEmpty) return null;
    final id = data.first['id'];
    return id is num ? id.toInt() : int.tryParse(id?.toString() ?? '');
  }

  /// Standard grocery categories offered to store owners so their customers can
  /// browse products category-wise (Dairy, Masala, Oil, ...) on the storefront.
  static const List<String> defaultCategories = [
    'Essentials',
    'Dairy Products & Eggs',
    'Fresh Fruits & Vegetables',
    'Masala & Spices',
    'Oil & Ghee',
    'Grains, Rice & Dal',
    'Sugar, Salt & Staples',
    'Beverages & Drinks',
    'Snacks & Biscuits',
    'Bakery & Breakfast',
    'Personal Care',
    'Household & Cleaning',
  ];

  /// Creates any standard categories the store does not already have.
  /// Skips names that exist, so it's safe to call multiple times.
  static Future<void> seedDefaultCategories(int storeId) async {
    final existing = await fetchCategories(storeId);
    final names = existing.map((c) => c.name.trim().toLowerCase()).toSet();
    var order = 10;
    for (final name in defaultCategories) {
      order += 10;
      if (names.contains(name.toLowerCase())) continue;
      await createCategory(storeId, name, sortOrder: order);
    }
  }

  static Future<void> renameCategory(int categoryId, String name) async {
    await Supabase.instance.client
        .from('grocery_categories')
        .update({'name': name})
        .eq('id', categoryId);
  }

  /// Deletes a category. Products assigned to it lose their category
  /// reference (category_id becomes NULL via ON DELETE SET NULL).
  static Future<void> deleteCategory(int categoryId) async {
    final removed = await Supabase.instance.client
        .from('grocery_categories')
        .delete()
        .eq('id', categoryId)
        .select('id');
    if (removed.isEmpty) throw GroceryException('DELETE_FAILED');
  }

  // ------------------------------------------------------------------
  // CUSTOMER ORDER FLOW
  // ------------------------------------------------------------------

  static Future<Map<String, dynamic>> placeOrder({
    required int storeId,
    required String orderType,
    required String customerName,
    required String customerPhone,
    required String address,
    String landmark = '',
    double? lat,
    double? lng,
    String instructions = '',
    required String paymentMethod,
    required List<CartItem> items,
    String couponCode = '',
    bool specialDiscount = false,
  }) async {
    final res = await _rpc(
      'grocery_place_order',
      {
        'p_store_id': storeId,
        'p_order_type': orderType,
        'p_customer_name': customerName,
        'p_customer_phone': customerPhone,
        'p_address': address,
        'p_landmark': landmark,
        'p_lat': lat,
        'p_lng': lng,
        'p_instructions': instructions,
        'p_payment_method': paymentMethod,
        'p_items': items.map((e) => e.toRpc()).toList(),
        'p_coupon_code': couponCode,
        'p_apply_special_discount': specialDiscount,
      },
    );
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  /// Public checkout settings (which payment methods are available, gateway
  /// fee). Never throws — falls back to a COD-enabled default on error so a
  /// transient failure never blocks checkout.
  static Future<Map<String, dynamic>> fetchCheckoutConfig() async {
    try {
      final res = await _rpc('grocery_checkout_config', const {});
      return res is Map ? Map<String, dynamic>.from(res) : {};
    } catch (_) {
      return {'cod_enabled': true};
    }
  }

  static Future<Map<String, dynamic>> editOrder(
    int orderId, {
    required List<CartItem> items,
    String? address,
    String? landmark,
    String? instructions,
  }) async {
    final res = await _rpc(
      'grocery_customer_edit',
      {
        'p_order_id': orderId,
        'p_items': items.map((e) => e.toRpc()).toList(),
        'p_address': address,
        'p_landmark': landmark,
        'p_instructions': instructions,
      },
    );
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  static Future<bool> cancelOrder(int orderId) async {
    await _rpc('grocery_customer_cancel', {'p_order_id': orderId});
    return true;
  }

  static Future<Map<String, dynamic>> confirmOrder(int orderId, bool accept) async {
    final res = await _rpc('grocery_customer_confirm', {
      'p_order_id': orderId,
      'p_accept': accept,
    });
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  // ------------------------------------------------------------------
  // ORDER LOOKUP
  // ------------------------------------------------------------------

  static Future<List<GroceryOrder>> fetchMyOrders() async {
    final data = await Supabase.instance.client
        .from('v_grocery_orders')
        .select()
        .eq('customer_id', userId ?? '')
        .order('created_at', ascending: false);
    return data.map((e) => GroceryOrder.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<List<GroceryOrder>> fetchStoreOrders(int storeId) async {
    final data = await Supabase.instance.client
        .from('v_grocery_orders')
        .select()
        .eq('store_id', storeId)
        .neq('status', 'AWAITING_PAYMENT')
        .order('created_at', ascending: false);
    return data.map((e) => GroceryOrder.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  static Future<GroceryOrder> fetchOrderDetail(int orderId) async {
    final orderRow = await Supabase.instance.client
        .from('v_grocery_orders')
        .select()
        .eq('id', orderId)
        .maybeSingle();
    if (orderRow == null) throw GroceryException('ORDER_NOT_FOUND');

    final itemsRows = await Supabase.instance.client
        .from('v_grocery_order_items')
        .select()
        .eq('order_id', orderId)
        .order('id', ascending: true);
    final historyRows = await Supabase.instance.client
        .from('grocery_order_status_history')
        .select()
        .eq('order_id', orderId)
        .order('id', ascending: true);
    final deliveryRow = await Supabase.instance.client
        .from('grocery_delivery_details')
        .select()
        .eq('order_id', orderId)
        .maybeSingle();

    // Proof-of-delivery OTP. Only the customer/store/admin can read it; the
    // RPC returns null for anyone else, so a failure here is non-fatal.
    String? deliveryOtp;
    try {
      final otp = await Supabase.instance.client
          .rpc('grocery_order_otp', params: {'p_order_id': orderId});
      if (otp is String && otp.isNotEmpty) deliveryOtp = otp;
    } catch (_) {
      deliveryOtp = null;
    }

    return GroceryOrder.fromJson(
      Map<String, dynamic>.from(orderRow),
      items: itemsRows.map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e))).toList(),
      history: historyRows
          .map((e) => OrderStatusHistory.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      delivery: DeliveryDetail.fromJson(
        deliveryRow == null ? null : Map<String, dynamic>.from(deliveryRow),
      ),
      deliveryOtp: deliveryOtp,
    );
  }

  // ------------------------------------------------------------------
  // STAFF / OWNER
  // ------------------------------------------------------------------

  static Future<Map<String, dynamic>> advanceStatus(
    int orderId,
    String action, {
    String note = '',
    String deliveryName = '',
    String deliveryPhone = '',
  }) async {
    final res = await _rpc('grocery_advance_status', {
      'p_order_id': orderId,
      'p_action': action,
      'p_note': note,
      'p_delivery_name': deliveryName,
      'p_delivery_phone': deliveryPhone,
    });
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  static Future<Map<String, dynamic>> reviewItems(
    int orderId,
    List<Map<String, dynamic>> items,
  ) async {
    final res = await _rpc('grocery_review_items', {
      'p_order_id': orderId,
      'p_items': items,
    });
    return Map<String, dynamic>.from(res is Map ? res : {});
  }

  static Future<int> raiseSupport(
    int orderId,
    String issueType,
    String message,
  ) async {
    final res = await _rpc('grocery_support_request', {
      'p_order_id': orderId,
      'p_issue_type': issueType,
      'p_message': message,
    });
    return res is num ? res.toInt() : int.tryParse(res?.toString() ?? '') ?? 0;
  }

  static Future<List<Map<String, dynamic>>> fetchSupportRequests({List<int>? orderIds}) async {
    var q = Supabase.instance.client
        .from('grocery_support_requests')
        .select();
    if (orderIds != null && orderIds.isNotEmpty) {
      q = q.inFilter('order_id', orderIds);
    }
    final data = await q.order('created_at', ascending: false);
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Permanently deletes an order. Backend RLS allows DELETEs on
  /// grocery_orders for admins only (store owners cannot delete).
  /// Order items / status history / support / delivery details are
  /// removed automatically via ON DELETE CASCADE.
  static Future<void> deleteOrder(int orderId) async {
    final removed = await Supabase.instance.client
        .from('grocery_orders')
        .delete()
        .eq('id', orderId)
        .select('id');
    if (removed.isEmpty) throw GroceryException('DELETE_FAILED');
  }

  // ------------------------------------------------------------------
  // ADMIN: STORE VENDOR ASSIGNMENT
  // ------------------------------------------------------------------

  /// All stores with their assigned vendor (for the admin vendor screen).
  static Future<List<Map<String, dynamic>>> fetchStoreVendors() async {
    final data = await Supabase.instance.client.rpc('admin_store_vendors');
    if (data is! List) return [];
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Search users (by phone or name) to assign as a store vendor.
  static Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final data = await Supabase.instance.client.rpc(
      'admin_search_users',
      params: {'p_query': query},
    );
    if (data is! List) return [];
    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// Assign (or clear, with null ownerId) the vendor for a store.
  static Future<void> assignStoreVendor(int storeId, {String? ownerId}) async {
    await Supabase.instance.client.rpc(
      'admin_assign_store_owner',
      params: {'p_store_id': storeId, 'p_owner_id': ownerId},
    );
  }

  /// Create a new store (admin only). Returns the new store id.
  static Future<Map<String, dynamic>> createStore({
    required String name,
    String location = '',
    String phone = '',
    String description = '',
    String imageUrl = '',
    String operatingStatus = 'open',
    String nextOpenTime = '',
    bool deliveryAvailable = true,
    String deliveryInfo = '',
    String expectedDeliveryWindow = 'Same-day delivery',
    double serviceRadiusKm = 5,
    String openingHours = '',
    String closingHours = '',
    double minimumOrderValue = 0,
    double? latitude,
    double? longitude,
  }) async {
    final data = await _rpc('admin_create_store', {
      'p_name': name,
      'p_location': location,
      'p_phone': phone,
      'p_description': description,
      'p_image_url': imageUrl,
      'p_operating_status': operatingStatus,
      'p_next_open_time': nextOpenTime,
      'p_delivery_available': deliveryAvailable,
      'p_delivery_info': deliveryInfo,
      'p_delivery_window': expectedDeliveryWindow,
      'p_service_radius_km': serviceRadiusKm,
      'p_minimum_order_value': minimumOrderValue,
      'p_latitude': latitude,
      'p_longitude': longitude,
    });
    if (data is! Map) return {};
    return Map<String, dynamic>.from(data);
  }

  // ------------------------------------------------------------------
  // ERROR HANDLING
  // ------------------------------------------------------------------

  // ------------------------------------------------------------------
  // TRANSACTIONS & SETTLEMENT (admin)
  // ------------------------------------------------------------------

  static Map<String, dynamic> _win(DateTime? from, DateTime? to) => {
        'p_from': from?.toUtc().toIso8601String(),
        'p_to': to?.toUtc().toIso8601String(),
      };

  static Future<Map<String, dynamic>> fetchSettlementSettings() async {
    final res = await _rpc('admin_settlement_settings', const {});
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<Map<String, dynamic>> updateSettlementConfig({
    double? gatewayFeePct,
    String? gatewayFeeBearer,
  }) async {
    final res = await _rpc('admin_update_settlement_config', {
      'p_gateway_fee_pct': gatewayFeePct,
      'p_gateway_fee_bearer': gatewayFeeBearer,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<bool> setCodEnabled(bool enabled) async {
    final res = await _rpc('admin_set_cod_enabled', {'p_enabled': enabled});
    return res is Map ? res['cod_enabled'] == true : enabled;
  }

  static Future<Map<String, dynamic>> fetchSettlementSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _rpc('admin_settlement_summary', _win(from, to));
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<List<dynamic>> fetchSettlementByStore({
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _rpc('admin_settlement_by_store', _win(from, to));
    return res is List ? res : const [];
  }

  static Future<List<dynamic>> fetchSettlementByPartner({
    DateTime? from,
    DateTime? to,
  }) async {
    final res = await _rpc('admin_settlement_by_partner', _win(from, to));
    return res is List ? res : const [];
  }

  static Future<List<dynamic>> fetchSettlementOrders({
    DateTime? from,
    DateTime? to,
    int limit = 200,
  }) async {
    final res = await _rpc('admin_settlement_orders', {
      ..._win(from, to),
      'p_limit': limit,
    });
    return res is List ? res : const [];
  }

  static Future<Map<String, dynamic>> runStorePayouts({
    bool dryRun = false,
    DateTime? ref,
  }) async {
    final params = <String, dynamic>{'p_dry_run': dryRun};
    if (ref != null) params['p_ref'] = ref.toIso8601String().split('T').first;
    final res = await _rpc('admin_run_store_payouts', params);
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<List<dynamic>> fetchStorePayouts({String status = 'all'}) async {
    final res = await _rpc('admin_list_store_payouts', {
      'p_status': status,
      'p_limit': 300,
    });
    return res is List ? res : const [];
  }

  /// Order-level lines that make up a store payout statement.
  static Future<List<dynamic>> fetchPayoutEntries(int payoutId) async {
    return await Supabase.instance.client
        .from('grocery_settlement_entries')
        .select('order_id, order_no, created_at, product_collected, store_goods_share')
        .eq('store_payout_id', payoutId)
        .order('created_at', ascending: true);
  }

  static Future<void> approveStorePayout(int id) async {
    await _rpc('admin_approve_store_payout', {'p_payout_id': id});
  }

  static Future<void> markStorePayoutPaid(int id, {String notes = ''}) async {
    await _rpc('admin_mark_store_payout_paid', {
      'p_payout_id': id,
      'p_notes': notes,
    });
  }

  static Future<void> cancelStorePayout(int id) async {
    await _rpc('admin_cancel_store_payout', {'p_payout_id': id});
  }

  // ------------------------------------------------------------------
  // TESTING TOOLS (temporary)
  // ------------------------------------------------------------------

  /// Wipes grocery order history (and, by default, generated store payouts).
  /// Admin-only; the server also requires the literal confirmation token.
  /// Remove together with `kGroceryTestToolsEnabled` once testing is done.
  static Future<Map<String, dynamic>> clearGroceryOrderHistory({
    bool includePayouts = true,
  }) async {
    final res = await _rpc('admin_clear_grocery_order_history', {
      'p_confirm': 'CLEAR',
      'p_include_payouts': includePayouts,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  static Future<dynamic> _rpc(String fn, Map<String, dynamic> params) async {
    try {
      return await Supabase.instance.client.rpc(fn, params: params);
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('new row violates row-level security policy')) {
        throw GroceryException('NEW_ROW_VIOLATES_RLS', raw);
      }
      if (raw.contains('PGRST202') || raw.contains('Could not find the function')) {
        throw GroceryException('FUNCTION_NOT_FOUND', raw);
      }
      if (raw.contains('extension "pg_net"') || raw.contains('pg_net') && raw.contains('extension')) {
        throw GroceryException('PG_NET_MISSING', raw);
      }
      final code = knownCodes.firstWhere(raw.contains, orElse: () => 'RPC_ERROR');
      throw GroceryException(code, raw);
    }
  }

  static const List<String> knownCodes = [
    'LOGIN_REQUIRED',
    'INVALID_ORDER',
    'STORE_NOT_FOUND',
    'STORE_CLOSED',
    'DELIVERY_UNAVAILABLE',
    'OUTSIDE_SERVICE_AREA',
    'MINIMUM_ORDER_NOT_MET',
    'ORDER_CREATE_FAILED',
    'NO_ORDERABLE_ITEMS',
    'COD_DISABLED',
    'CONFIRM_REQUIRED',
    'ORDER_NOT_FOUND',
    'ORDER_LOCKED',
    'UNAUTHORIZED',
    'INVALID_STATUS',
    'INVALID_TRANSITION',
    'UNKNOWN_ACTION',
    'REJECTION_REASON_REQUIRED',
    'SAVE_FAILED',
    'DELETE_FAILED',
    'FUNCTION_NOT_FOUND',
    'NEW_ROW_VIOLATES_RLS',
    'PG_NET_MISSING',
  ];

  /// Human readable message key for a known grocery error code.
  static String? errorKeyFor(String? code) {
    switch (code) {
      case 'LOGIN_REQUIRED':
        return 'error_login_required';
      case 'STORE_CLOSED':
        return 'error_store_closed';
      case 'DELIVERY_UNAVAILABLE':
        return 'error_delivery_unavailable';
      case 'OUTSIDE_SERVICE_AREA':
        return 'error_outside_service_area';
      case 'MINIMUM_ORDER_NOT_MET':
        return 'error_minimum_order_not_met';
      case 'NO_ORDERABLE_ITEMS':
        return 'error_no_orderable_items';
      case 'COD_DISABLED':
        return 'error_cod_disabled';
      case 'CONFIRM_REQUIRED':
        return 'error_confirm_required';
      case 'ORDER_NOT_FOUND':
        return 'error_order_not_found';
      case 'ORDER_LOCKED':
        return 'error_order_locked';
      case 'UNAUTHORIZED':
        return 'error_unauthorized';
      case 'INVALID_TRANSITION':
        return 'error_invalid_transition';
      case 'REJECTION_REASON_REQUIRED':
        return 'error_rejection_reason_required';
      case 'DELETE_FAILED':
        return 'error_delete_failed';
      case 'RPC_ERROR':
        return 'error_generic';
      case 'FUNCTION_NOT_FOUND':
        return 'error_func_not_found';
      case 'NEW_ROW_VIOLATES_RLS':
        return 'error_rls_violation';
      case 'PG_NET_MISSING':
        return 'error_pg_net_missing';
      default:
        return null;
    }
  }
}