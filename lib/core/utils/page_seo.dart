import 'package:onedistrict/core/constants/categories.dart';

/// Centralised per-page SEO copy for the web build.
///
/// Search engines and link previews only read the document `<title>` and
/// `<meta>` tags, so every major screen pushes copy that matches its own
/// content (e.g. the "Plumber" category page talks about plumbers). Applying it
/// is a no-op off web - see `seo_tags.dart`.
class PageSeo {
  const PageSeo._();

  static const String district = 'Balrampur';
  static const String brand = 'OneDistrict';

  /// Human-readable list of every local service on the platform, e.g.
  /// `Restaurant, Sweet Shop, Electrician, Plumber, ...`. Used in keyword
  /// tags (not descriptions, which should stay short).
  static final String serviceNames = allCategories
      .where((c) => c.type == 'Service')
      .map((c) => c.name)
      .join(', ');

  /// Every category name, used on directory-style pages.
  static final String allCategoryNames =
      allCategories.map((c) => c.name).join(', ');

  /// Category names plus their synonyms (search keywords), de-duplicated.
  static final String categoryKeywords = <String>{
    'grocery delivery',
    'online grocery',
    'home delivery',
    'local services',
    'local business',
    for (final c in allCategories) ...<String>[c.name, ...c.keywords],
  }.join(', ');

  // ── Home (main landing page) ───────────────────────────────────────────
  static const String homeTitle =
      'Grocery Delivery, Plumber, Electrician & Local Services in Balrampur | OneDistrict';
  static const String homeDescription =
      'OneDistrict is the Balrampur district super app - order grocery and kirana '
      'online with home delivery, and hire trusted local services like plumber, '
      'electrician, carpenter and more. Also find properties, vehicles, '
      'businesses, hotels, taxi and event tickets near you.';
  static String get homeKeywords =>
      '$brand, $district, grocery delivery, online grocery, home delivery, '
      'plumber, electrician, $categoryKeywords';

  // ── Grocery tab ────────────────────────────────────────────────────────
  static const String groceryTitle =
      'Online Grocery Delivery in Balrampur - Kirana & Daily Needs | OneDistrict';
  static const String groceryDescription =
      'Order grocery, kirana and daily essentials online in Balrampur with fast '
      'home delivery. Fruits, vegetables, atta, dairy, snacks and household items '
      'from local stores on OneDistrict.';
  static const String groceryKeywords =
      'grocery delivery Balrampur, online grocery Balrampur, kirana store, '
      'buy grocery online, home delivery grocery, daily needs, grocery store near me';

  // ── Search tab ─────────────────────────────────────────────────────────
  static const String searchTitle =
      'Search Local Businesses & Services in Balrampur | OneDistrict';
  static const String searchDescription =
      'Search verified local businesses, shops and services across Balrampur '
      'district - from plumbers and electricians to restaurants, hotels, grocery '
      'stores and more on OneDistrict.';
  static String get searchKeywords =>
      'search local services, find business near me, $district directory, $serviceNames';

  // ── Add listing tab ────────────────────────────────────────────────────
  static const String addTitle =
      'Post Free Listing & Ad in Balrampur | OneDistrict';
  static const String addDescription =
      'Create a free listing or ad for your business, shop or service in Balrampur '
      'district and reach local customers on OneDistrict.';
  static const String addKeywords =
      'post free ad Balrampur, free business listing, advertise local business, '
      'list your business, OneDistrict listing';

  // ── Profile tab ────────────────────────────────────────────────────────
  static const String profileTitle = 'My Account | OneDistrict Balrampur';
  static const String profileDescription =
      'Manage your OneDistrict account, listings, event tickets and grocery orders '
      'in Balrampur district.';
  static const String profileKeywords =
      'OneDistrict account, my listings, my orders, Balrampur';

  // ── Listing details (dynamic) ──────────────────────────────────────────
  static ({String title, String description, String keywords}) listingDetail(
    Map<String, dynamic> listing,
  ) {
    final title = (listing['title'] ?? '').toString().trim();
    final category = (listing['category'] ?? '').toString().trim();
    final location =
        (listing['location'] ?? listing['district'] ?? district).toString().trim();
    final displayTitle = title.isEmpty ? 'Local Listing' : title;
    final kind = category.isEmpty ? 'Local Listing' : category;
    final place = location.isEmpty ? district : location;
    return (
      title: '$displayTitle - $kind in $place | $brand',
      description:
          'View details and contact $displayTitle, a $kind in $place, $district '
          'district. Compare photos, prices and reviews on OneDistrict.',
      keywords:
          '${displayTitle.toLowerCase()}, ${kind.toLowerCase()}, $place, $district, '
          'local business, OneDistrict',
    );
  }

  // ── Category listings (dynamic) ────────────────────────────────────────
  static ({String title, String description, String keywords}) categoryDetail(
    String category,
  ) {
    final cat = category.trim().isEmpty ? 'Local Services' : category.trim();
    return (
      title: 'Best $cat in Balrampur - Contact & Prices | OneDistrict',
      description:
          'Find and contact the best $cat in $district district. Browse verified '
          'listings with reviews and prices for $cat near you on OneDistrict.',
      keywords:
          '$cat Balrampur, best $cat near me, $cat services, ${cat.toLowerCase()}, '
          'local $cat, $district, OneDistrict',
    );
  }

  // ── All categories / more categories ───────────────────────────────────
  static const String allCategoriesTitle =
      'All Categories - Local Services & Businesses in Balrampur | OneDistrict';
  static String get allCategoriesDescription =>
      'Browse every category on OneDistrict - restaurants, sweet shops, hotels, '
      'electricians, plumbers, carpenters, travel and more across $district district.';
  static String get allCategoriesKeywords =>
      'all categories, local services, local business, $categoryKeywords';

  static const String otherCategoriesTitle =
      'More Categories in Balrampur | OneDistrict';
  static const String otherCategoriesDescription =
      'Explore additional business and service categories across Balrampur '
      'district on OneDistrict.';
  static const String otherCategoriesKeywords =
      'more categories, other services, Balrampur business, OneDistrict';

  // ── Wedding & events services ──────────────────────────────────────────
  static String get weddingTitle =>
      'Wedding Services in Balrampur - ${weddingEventCategoryNames.join(', ')} | OneDistrict';
  static String get weddingDescription =>
      'Plan your wedding in Balrampur with OneDistrict: book '
      '${weddingEventCategoryNames.join(', ')} and more wedding vendors online.';
  static const String weddingKeywords =
      'wedding services Balrampur, marriage services, wedding planner, '
      'catering, decoration, banquet hall, DJ, OneDistrict';

  // ── Event ticket booking ───────────────────────────────────────────────
  static const String eventsTitle =
      'Dandiya Night & Garba Night Tickets Balrampur | Event Ticket Booking | OneDistrict';
  static const String eventsDescription =
      'Browse and book Dandiya Night tickets, Garba Night tickets, Navratri event '
      'tickets and other event tickets online in Balrampur, UP with OneDistrict.';
  static const String eventsKeywords =
      'event tickets Balrampur, Dandiya Night tickets, Garba Night tickets, '
      'Navratri tickets, ticket booking, OneDistrict';

  static ({String title, String description, String keywords}) eventDetail(
    String name,
    String venue,
  ) {
    final eventName = name.trim().isEmpty ? 'Event' : name.trim();
    final place = venue.trim().isEmpty ? district : venue.trim();
    return (
      title:
          '$eventName Ticket Booking in $place - Dandiya Night & Garba Night | $brand',
      description:
          'Book $eventName tickets online at $place, $district. Secure Dandiya '
          'Night and Garba Night ticket booking with OneDistrict.',
      keywords:
          '$eventName tickets, event booking $district, $place, Dandiya Night, '
          'Garba Night, ticket booking, OneDistrict',
    );
  }

  // ── Grocery store (dynamic) ────────────────────────────────────────────
  static ({String title, String description, String keywords}) shopDetail(
    String storeName,
  ) {
    final name =
        storeName.trim().isEmpty ? 'Online Grocery Store' : storeName.trim();
    return (
      title: '$name - Online Grocery Store in Balrampur | $brand',
      description:
          'Order grocery, kirana and daily needs online from $name in $district '
          'with home delivery on OneDistrict.',
      keywords:
          '$name, grocery store $district, online grocery, kirana, home delivery, '
          'buy grocery online, OneDistrict',
    );
  }

  // ── Grocery orders ─────────────────────────────────────────────────────
  static const String myOrdersTitle = 'My Grocery Orders | OneDistrict';
  static const String myOrdersDescription =
      'Track and view your grocery and kirana orders placed on OneDistrict with '
      'home delivery in Balrampur.';
  static const String myOrdersKeywords =
      'my orders, grocery order history, OneDistrict grocery, Balrampur';

  static ({String title, String description, String keywords}) orderTrack(
    String orderId,
  ) =>
      (
        title: 'Track Grocery Order #$orderId | $brand',
        description:
            'Track the live status of your OneDistrict grocery order #$orderId '
            'with delivery updates in $district.',
        keywords: 'track order, grocery delivery status, OneDistrict order',
      );

  // ── Suggestion center ──────────────────────────────────────────────────
  static const String suggestionsTitle =
      'Suggestion Center - Share Ideas & Vote for Balrampur | OneDistrict';
  static const String suggestionsDescription =
      'Share your ideas and vote for the most wanted services, businesses and '
      'features for Balrampur district on the OneDistrict Suggestion Center.';
  static const String suggestionsKeywords =
      'suggestion center, share ideas, vote, Balrampur, OneDistrict';

  // ── Listing type hubs ──────────────────────────────────────────────────
  static const String propertiesTitle =
      'Properties in Balrampur - Houses, Flats, Plots & Shops | OneDistrict';
  static const String propertiesDescription =
      'Buy, sell and rent properties in Balrampur district - houses, flats, land, '
      'plots and shops. Contact owners and dealers directly on OneDistrict.';
  static const String propertiesKeywords =
      'property Balrampur, house for sale, flat, plot, land, shop for rent, '
      'real estate Balrampur, OneDistrict';

  static const String vehiclesTitle =
      'Buy & Sell Vehicles in Balrampur - Cars, Bikes, Scooters | OneDistrict';
  static const String vehiclesDescription =
      'Buy and sell new and used vehicles in Balrampur district - cars, bikes, '
      'scooters, tractors and more. Contact sellers directly on OneDistrict.';
  static const String vehiclesKeywords =
      'vehicles Balrampur, buy car Balrampur, used bikes, second hand car, '
      'sell vehicle, OneDistrict';

  static const String businessesTitle =
      'Local Businesses & Shops in Balrampur | OneDistrict';
  static const String businessesDescription =
      'Discover shops, showrooms and businesses across Balrampur district - '
      'restaurants, hotels, electronics, clothing and more on OneDistrict.';
  static const String businessesKeywords =
      'businesses Balrampur, local shops, showroom, business directory, OneDistrict';

  static const String servicesTitle =
      'Local Services in Balrampur - Plumber, Electrician, Carpenter & More | OneDistrict';
  static String get servicesDescription =>
      'Hire trusted local services in $district district - plumber, electrician, '
      'carpenter, painter, mechanic and more. Contact verified professionals '
      'directly on OneDistrict.';
  static String get servicesKeywords =>
      'local services $district, $serviceNames, home services, OneDistrict';
}
