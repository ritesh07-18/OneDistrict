import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';

class TestHomeMockData {
  TestHomeMockData._();

  static const List<String> searchPlaceholders = [
    'Search for Electrician',
    'Search for AC Service',
    'Search for Home Cleaning',
    'Search for Plumber',
    'Search for Salon Services',
  ];

  /// Exactly 16 main categories as required
  static final List<TestCategoryItem> categories = [
    TestCategoryItem(
      id: 'cat_1',
      name: 'Electrician',
      illustrationUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400&auto=format&fit=crop&q=80',
      description: 'Fan repair, wiring, switchboards, MCB, inverter & light fittings.',
      keywords: ['electrician', 'wiring', 'switch', 'light', 'mcb', 'inverter', 'fan'],
    ),
    TestCategoryItem(
      id: 'cat_2',
      name: 'Plumbing',
      illustrationUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=400&auto=format&fit=crop&q=80',
      description: 'Tap leakage, pipe fitting, water tank, toilet repair & basin installation.',
      keywords: ['plumbing', 'plumber', 'pipe', 'tap', 'leak', 'tank', 'toilet', 'drain'],
    ),
    TestCategoryItem(
      id: 'cat_3',
      name: 'Carpentry',
      illustrationUrl: 'https://images.unsplash.com/photo-1533090161767-e6ffed986c88?w=400&auto=format&fit=crop&q=80',
      description: 'Furniture assembly, lock repair, door hinges & custom woodwork.',
      keywords: ['carpenter', 'carpentry', 'wood', 'furniture', 'door', 'lock', 'bed'],
    ),
    TestCategoryItem(
      id: 'cat_4',
      name: 'RO / Water Purifier Service',
      illustrationUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=400&auto=format&fit=crop&q=80',
      description: 'RO filter replacement, leak repair, installation & deep cleaning.',
      keywords: ['ro', 'water', 'purifier', 'filter', 'kent', 'aquaguard'],
    ),
    TestCategoryItem(
      id: 'cat_5',
      name: "Women's Salon & Beauty",
      illustrationUrl: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?w=400&auto=format&fit=crop&q=80',
      description: 'Facials, waxing, manicure, pedicure, hair spa & threading at home.',
      keywords: ['salon', 'beauty', 'facial', 'waxing', 'threading', 'hair', 'woman'],
    ),
    TestCategoryItem(
      id: 'cat_6',
      name: 'Makeup Services',
      illustrationUrl: 'https://images.unsplash.com/photo-1487412720507-e7ab37603c6f?w=400&auto=format&fit=crop&q=80',
      description: 'Bridal makeup, party makeover, HD makeup & hairstyling.',
      keywords: ['makeup', 'bridal', 'party', 'makeover', 'wedding', 'artist'],
    ),
    TestCategoryItem(
      id: 'cat_7',
      name: 'CCTV / Security Installation',
      illustrationUrl: 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?w=400&auto=format&fit=crop&q=80',
      description: 'IP camera setup, DVR configuration, wiring & security maintenance.',
      keywords: ['cctv', 'camera', 'security', 'dvr', 'installation', 'surveillance'],
    ),
    TestCategoryItem(
      id: 'cat_8',
      name: 'Cooking Assistance',
      illustrationUrl: 'https://images.unsplash.com/photo-1556910103-1c02745aae4d?w=400&auto=format&fit=crop&q=80',
      description: 'Experienced cooks for home meals, party catering & meal prep.',
      keywords: ['cook', 'cooking', 'chef', 'meal', 'food', 'kitchen', 'party'],
    ),
    TestCategoryItem(
      id: 'cat_9',
      name: 'AC & Appliance Repair',
      illustrationUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=400&auto=format&fit=crop&q=80',
      description: 'AC foam jet service, gas refill, fridge repair, washing machine & microwave.',
      keywords: ['ac', 'air conditioner', 'appliance', 'fridge', 'washing machine', 'repair'],
    ),
    TestCategoryItem(
      id: 'cat_10',
      name: 'Home Cleaning',
      illustrationUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=400&auto=format&fit=crop&q=80',
      description: 'Full house deep cleaning, bathroom sanitization, kitchen & sofa cleaning.',
      keywords: ['cleaning', 'clean', 'deep clean', 'bathroom', 'kitchen', 'sofa', 'carpet'],
    ),
    TestCategoryItem(
      id: 'cat_11',
      name: 'Pest Control',
      illustrationUrl: 'https://images.unsplash.com/photo-1611284446314-60a58ac0deb9?w=400&auto=format&fit=crop&q=80',
      description: 'Cockroach gel treatment, termite protection, bed bug & mosquito control.',
      keywords: ['pest', 'pest control', 'cockroach', 'termite', 'bedbug', 'mosquito'],
    ),
    TestCategoryItem(
      id: 'cat_12',
      name: 'Home Painting',
      illustrationUrl: 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?w=400&auto=format&fit=crop&q=80',
      description: 'Full home interior & exterior painting, texture wall & waterproofing.',
      keywords: ['painting', 'paint', 'wall', 'painter', 'waterproofing', 'color'],
    ),
    TestCategoryItem(
      id: 'cat_13',
      name: 'Home Improvement',
      illustrationUrl: 'https://images.unsplash.com/photo-1503387762-592deb58ef4e?w=400&auto=format&fit=crop&q=80',
      description: 'POP false ceiling, tile repair, glass installation & balcony renovation.',
      keywords: ['renovation', 'home improvement', 'pop', 'ceiling', 'tiles', 'glass'],
    ),
    TestCategoryItem(
      id: 'cat_14',
      name: "Men's Grooming",
      illustrationUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?w=400&auto=format&fit=crop&q=80',
      description: 'Haircut, beard styling, head massage, facial & detan treatments at home.',
      keywords: ['men', 'grooming', 'haircut', 'beard', 'shave', 'salon for men'],
    ),
    TestCategoryItem(
      id: 'cat_15',
      name: 'Massage & Spa',
      illustrationUrl: 'https://images.unsplash.com/photo-1544161515-4ab6ce6db874?w=400&auto=format&fit=crop&q=80',
      description: 'Therapeutic full body massage, stress relief & pain management at home.',
      keywords: ['massage', 'spa', 'body massage', 'relax', 'wellness', 'therapy'],
    ),
    TestCategoryItem(
      id: 'cat_16',
      name: 'Household Help',
      illustrationUrl: 'https://images.unsplash.com/photo-1527515637462-cff94eecc1ac?w=400&auto=format&fit=crop&q=80',
      description: 'Maids, babysitters, elder care assistants & daily domestic helpers.',
      keywords: ['help', 'household', 'maid', 'babysitter', 'elder care', 'domestic'],
    ),
  ];

  static const List<TestBannerItem> banners = [
    TestBannerItem(
      id: 'b1',
      title: 'Trusted Home Services in Your City',
      subtitle: 'Verified & Background Checked Professionals at Your Doorstep',
      imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Book Now',
      targetCategory: 'Home Cleaning',
    ),
    TestBannerItem(
      id: 'b2',
      title: 'Book Electricians & Plumbers',
      subtitle: 'Fast 30-Min Arrival • Transparent Upfront Pricing',
      imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Get Expert Help',
      targetCategory: 'Electrician',
    ),
    TestBannerItem(
      id: 'b3',
      title: 'Professional Home Cleaning Services',
      subtitle: 'Deep Cleaning & Sanitization For Your Entire Home',
      imageUrl: 'https://images.unsplash.com/photo-1527515637462-cff94eecc1ac?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Explore Cleaning',
      targetCategory: 'Home Cleaning',
    ),
    TestBannerItem(
      id: 'b4',
      title: 'Expert AC & Appliance Repair',
      subtitle: 'Seasonal Servicing, Gas Refill & General Repair',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Service AC',
      targetCategory: 'AC & Appliance Repair',
    ),
  ];

  static const List<TestSpotlightItem> spotlightItems = [
    TestSpotlightItem(
      id: 'sp_1',
      title: 'AC & Appliance Service',
      description: 'Complete AC foam jet cleaning & multi-point safety inspection.',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=600&auto=format&fit=crop&q=80',
      categoryName: 'AC & Appliance Repair',
    ),
    TestSpotlightItem(
      id: 'sp_2',
      title: 'Deep Home Cleaning',
      description: 'Complete 360° sanitization of rooms, kitchen, balcony & bathrooms.',
      imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=600&auto=format&fit=crop&q=80',
      categoryName: 'Home Cleaning',
    ),
    TestSpotlightItem(
      id: 'sp_3',
      title: 'Salon at Home',
      description: 'Hygienic single-use kits & experienced female beauty specialists.',
      imageUrl: 'https://images.unsplash.com/photo-1560066984-138dadb4c035?w=600&auto=format&fit=crop&q=80',
      categoryName: "Women's Salon & Beauty",
    ),
    TestSpotlightItem(
      id: 'sp_4',
      title: 'Pest Control',
      description: 'Odorless, pet-safe gel treatments with 6-month warranty.',
      imageUrl: 'https://images.unsplash.com/photo-1611284446314-60a58ac0deb9?w=600&auto=format&fit=crop&q=80',
      categoryName: 'Pest Control',
    ),
  ];

  static const List<TestPopularService> popularServices = [
    TestPopularService(
      id: 'ps_1',
      name: 'AC Foam Jet Servicing',
      categoryName: 'AC & Appliance Repair',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=500&auto=format&fit=crop&q=80',
      startingPrice: 599.0,
      rating: 4.8,
      ratingCount: 1420,
      duration: '45 mins',
      description: 'Deep high-pressure foam jet cleaning for indoor & outdoor units.',
    ),
    TestPopularService(
      id: 'ps_2',
      name: 'Switch & Socket Replacement',
      categoryName: 'Electrician',
      imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&auto=format&fit=crop&q=80',
      startingPrice: 149.0,
      rating: 4.9,
      ratingCount: 890,
      duration: '30 mins',
      description: 'Safe replacement of burned or faulty electrical switches and sockets.',
    ),
    TestPopularService(
      id: 'ps_3',
      name: 'Bathroom Deep Cleaning',
      categoryName: 'Home Cleaning',
      imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=500&auto=format&fit=crop&q=80',
      startingPrice: 399.0,
      rating: 4.7,
      ratingCount: 2150,
      duration: '60 mins',
      description: 'Hard water stain removal, tile scrub & mirror sanitization.',
    ),
    TestPopularService(
      id: 'ps_4',
      name: 'Tap & Leak Repair',
      categoryName: 'Plumbing',
      imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=500&auto=format&fit=crop&q=80',
      startingPrice: 199.0,
      rating: 4.8,
      ratingCount: 640,
      duration: '30 mins',
      description: 'Fixing water leaks, washer change & tap replacement.',
    ),
    TestPopularService(
      id: 'ps_5',
      name: 'Glow & Hydrate Facial',
      categoryName: "Women's Salon & Beauty",
      imageUrl: 'https://images.unsplash.com/photo-1570172619644-dfd03ed5d881?w=500&auto=format&fit=crop&q=80',
      startingPrice: 799.0,
      rating: 4.9,
      ratingCount: 3100,
      duration: '60 mins',
      description: 'Herbal exfoliation, face massage, mask & deep hydration.',
    ),
    TestPopularService(
      id: 'ps_6',
      name: 'RO Service & Filter Change',
      categoryName: 'RO / Water Purifier Service',
      imageUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=500&auto=format&fit=crop&q=80',
      startingPrice: 499.0,
      rating: 4.8,
      ratingCount: 980,
      duration: '45 mins',
      description: 'Sediment filter replacement, TDS check & membrane wash.',
    ),
  ];

  static const List<TestTrustItem> trustItems = [
    TestTrustItem(
      title: 'Verified Professionals',
      subtitle: 'Rigorous background check & ID verification',
      icon: Icons.verified_user_rounded,
    ),
    TestTrustItem(
      title: 'Trained Service Providers',
      subtitle: 'Skill-certified specialists with top tools',
      icon: Icons.workspace_premium_rounded,
    ),
    TestTrustItem(
      title: 'Reliable Service',
      subtitle: 'On-time arrival or re-service guarantee',
      icon: Icons.schedule_rounded,
    ),
    TestTrustItem(
      title: 'Transparent Pricing',
      subtitle: 'Upfront rates with no hidden costs',
      icon: Icons.payments_rounded,
    ),
  ];

  static final List<TestBookingItem> initialBookings = [
    TestBookingItem(
      id: 'BK-1092',
      serviceName: 'AC Foam Jet Servicing',
      categoryName: 'AC & Appliance Repair',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=400&auto=format&fit=crop&q=80',
      bookingDate: DateTime.now().add(const Duration(days: 1)),
      timeSlot: '10:00 AM - 11:30 AM',
      address: 'Civil Lines, Main Road, Block A',
      price: 599.0,
      status: 'Upcoming',
    ),
    TestBookingItem(
      id: 'BK-1088',
      serviceName: 'Bathroom Deep Cleaning',
      categoryName: 'Home Cleaning',
      imageUrl: 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?w=400&auto=format&fit=crop&q=80',
      bookingDate: DateTime.now().subtract(const Duration(days: 3)),
      timeSlot: '02:00 PM - 03:00 PM',
      address: 'Civil Lines, Main Road, Block A',
      price: 399.0,
      status: 'Completed',
    ),
  ];
}
