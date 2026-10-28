import 'package:onedistrict/core/constants/categories.dart';

/// Centralised per-page SEO copy for the web build.
class PageSeo {
  PageSeo._();

  static const String district = 'Balrampur';
  static const String brand = 'OneDistrict';

  // Home
  static const String homeTitle = 'Local Businesses and Services in Balrampur | OneDistrict';
  static const String homeDesc = 'Hire trusted local services in Balrampur district on OneDistrict.';
  static String get homeKeywords => 'plumber, electrician, $categoryKeywords';

  // Search tab
  static const String searchTitle = 'Search Local Businesses & Services in Balrampur | OneDistrict';
  static const String searchDescription = 'Search verified local businesses, shops and services across Balrampur on OneDistrict.';
  static String get searchKeywords => 'search local services, find business near me, $district directory, $serviceNames';

  // Add listing tab
  static const String addTitle = 'Post Free Listing & Ad in Balrampur | OneDistrict';
  static const String addDescription = 'Create a free listing or ad for your business, shop or service in Balrampur district and reach local customers on OneDistrict.';
  static const String addKeywords = 'post free ad Balrampur, free business listing, advertise local business, list your business, OneDistrict listing';

  // Profile tab
  static const String profileTitle = 'My Account | OneDistrict Balrampur';
  static const String profileDescription = 'Manage your account and listings on OneDistrict in Balrampur district.';
  static const String profileKeywords = 'OneDistrict account, my listings, Balrampur';

  // Suggestion center
  static const String suggestionsTitle = 'Suggestion Center - Share Ideas & Vote for Balrampur | OneDistrict';
  static const String suggestionsDescription = 'Share your ideas and vote for the most wanted services, businesses and features for Balrampur district on the OneDistrict Suggestion Center.';
  static const String suggestionsKeywords = 'suggestion center, share ideas, vote, Balrampur, OneDistrict';

  // Listing type hubs
  static const String propertiesTitle = 'Properties in Balrampur - Houses, Flats, Plots & Shops | OneDistrict';
  static const String propertiesDescription = 'Buy, sell and rent properties in Balrampur district - houses, flats, land, plots and shops. Contact owners and dealers directly on OneDistrict.';
  static const String propertiesKeywords = 'property Balrampur, house for sale, flat, plot, land, shop for rent, real estate Balrampur, OneDistrict';

  static const String vehiclesTitle = 'Buy & Sell Vehicles in Balrampur - Cars, Bikes, Scooters | OneDistrict';
  static const String vehiclesDescription = 'Buy and sell new and used vehicles in Balrampur district - cars, bikes, scooters, tractors and more. Contact sellers directly on OneDistrict.';
  static const String vehiclesKeywords = 'vehicles Balrampur, buy car Balrampur, used bikes, second hand car, sell vehicle, OneDistrict';

  static const String businessesTitle = 'Local Businesses & Shops in Balrampur | OneDistrict';
  static const String businessesDescription = 'Discover shops, showrooms and businesses across Balrampur district - restaurants, hotels, electronics, clothing and more on OneDistrict.';
  static const String businessesKeywords = 'businesses Balrampur, local shops, showroom, business directory, OneDistrict';

  static const String servicesTitle = 'Local Services in Balrampur - Plumber, Electrician, Carpenter & More | OneDistrict';

  static String get serviceNames => allCategories
      .where((c) => c.type == 'Service')
      .map((c) => c.name)
      .join(', ');

  static String get allCategoryNames =>
      allCategories.map((c) => c.name).join(', ');

  static String get categoryKeywords => <String>{
        'local services',
        'local business',
        for (final c in allCategories) ...<String>[c.name, ...c.keywords],
      }.join(', ');

  static String get servicesDescription =>
      'Hire trusted local services in $district district - plumber, electrician, carpenter, painter, mechanic and more. Contact verified professionals directly on OneDistrict.';
  static String get servicesKeywords =>
      'local services $district, $serviceNames, home services, OneDistrict';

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
          'View details and contact $displayTitle, a $kind in $place, $district district. Compare photos, prices and reviews on OneDistrict.',
      keywords:
          '${displayTitle.toLowerCase()}, ${kind.toLowerCase()}, $place, $district, local business, OneDistrict',
    );
  }

  static ({String title, String description, String keywords}) categoryDetail(
    String category,
  ) {
    final cat = category.trim().isEmpty ? 'Local Services' : category.trim();
    return (
      title: 'Best $cat in Balrampur - Contact & Prices | OneDistrict',
      description:
          'Find and contact the best $cat in $district district. Browse verified listings with reviews and prices for $cat near you on OneDistrict.',
      keywords:
          '$cat Balrampur, best $cat near me, $cat services, ${cat.toLowerCase()}, local $cat, $district, OneDistrict',
    );
  }

  static const String allCategoriesTitle =
      'All Categories - Local Services & Businesses in Balrampur | OneDistrict';
  static String get allCategoriesDescription =>
      'Browse every category on OneDistrict - restaurants, sweet shops, hotels, electricians, plumbers, carpenters, travel and more across $district district.';
  static String get allCategoriesKeywords =>
      'all categories, local services, local business, $categoryKeywords';

  static const String otherCategoriesTitle =
      'More Categories in Balrampur | OneDistrict';
  static const String otherCategoriesDescription =
      'Explore additional business and service categories across Balrampur district on OneDistrict.';
  static const String otherCategoriesKeywords =
      'more categories, other services, Balrampur business, OneDistrict';

  static String get weddingTitle =>
      'Wedding Services in Balrampur - ${weddingEventCategoryNames.join(', ')} | OneDistrict';
  static String get weddingDescription =>
      'Plan your wedding in Balrampur with OneDistrict: book ${weddingEventCategoryNames.join(', ')} and more wedding vendors online.';
  static const String weddingKeywords =
      'wedding services Balrampur, marriage services, wedding planner, catering, decoration, banquet hall, DJ, OneDistrict';
}
