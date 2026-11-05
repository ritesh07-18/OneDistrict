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

  /// Banners list
  static final List<TestBannerItem> banners = [
    const TestBannerItem(
      id: 'b_1',
      title: 'AC Jet Servicing @ ₹599',
      subtitle: 'High-pressure foam cleaning for max cooling',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Book Now',
      targetCategory: 'AC & Appliance Repair',
    ),
    const TestBannerItem(
      id: 'b_2',
      title: 'Full Home Deep Cleaning',
      subtitle: 'Single-disc floor scrubbing & sanitization',
      imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Explore Packages',
      targetCategory: 'Home Cleaning',
    ),
    const TestBannerItem(
      id: 'b_3',
      title: 'Bridal Makeover Reservation',
      subtitle: 'Reserve wedding dates up to 12 months in advance',
      imageUrl: 'https://images.unsplash.com/photo-1487412720507-e7ab37603c6f?w=800&auto=format&fit=crop&q=80',
      ctaText: 'Reserve Date',
      targetCategory: 'Makeup Services',
    ),
  ];

  /// Spotlight items
  static final List<TestSpotlightItem> spotlightItems = [
    const TestSpotlightItem(
      id: 'sp_1',
      title: 'Certified Electrician Visit',
      description: 'Quick fault diagnostics & switchboard repair within 60 mins',
      imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=500&auto=format&fit=crop&q=80',
      categoryName: 'Electrician',
    ),
    const TestSpotlightItem(
      id: 'sp_2',
      title: 'RO Water Purifier Servicing',
      description: 'Filter check, TDS calibration & leak repair in one visit',
      imageUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=500&auto=format&fit=crop&q=80',
      categoryName: 'RO / Water Purifier Service',
    ),
    const TestSpotlightItem(
      id: 'sp_3',
      title: 'CCTV Security Setup',
      description: 'Vendor brings all cameras, DVR, wiring & mobile live view',
      imageUrl: 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?w=500&auto=format&fit=crop&q=80',
      categoryName: 'CCTV / Security Installation',
    ),
  ];

  /// Trust items
  static final List<TestTrustItem> trustItems = [
    const TestTrustItem(
      title: 'Verified Professionals',
      subtitle: 'Professionals are checked before joining OneDistrict.',
      icon: Icons.verified_user_rounded,
    ),
    const TestTrustItem(
      title: 'Quality Service',
      subtitle: 'We focus on providing a good service experience.',
      icon: Icons.thumb_up_rounded,
    ),
    const TestTrustItem(
      title: 'Trusted Support',
      subtitle: 'We are here to help if you face any issues.',
      icon: Icons.support_agent_rounded,
    ),
    const TestTrustItem(
      title: 'Transparent Rates',
      subtitle: 'Clear rates with no hidden charges.',
      icon: Icons.receipt_long_rounded,
    ),
  ];

  /// Initial bookings mock array for fallback
  static final List<TestBookingItem> initialBookings = [];

  /// Main categories list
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
      isEnabled: false,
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
      isEnabled: false,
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
      description: 'Daily domestic maid, cleaning assistant, utensil washing & domestic chores.',
      keywords: ['maid', 'cleaning assistant', 'help', 'domestic', 'utensils'],
    ),
  ];

  static final List<TestPopularService> popularServices = [
    const TestPopularService(
      id: 'pop_1',
      name: 'AC Foam Jet Servicing',
      categoryName: 'AC & Appliance Repair',
      imageUrl: 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?w=400&auto=format&fit=crop&q=80',
      startingPrice: 599.0,
      rating: 4.8,
      ratingCount: 1240,
      duration: '45 mins',
      description: 'High-pressure foam jet cleaning for indoor & outdoor AC units.',
    ),
    const TestPopularService(
      id: 'pop_2',
      name: 'Switchboard Repair & Fitting',
      categoryName: 'Electrician',
      imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?w=400&auto=format&fit=crop&q=80',
      startingPrice: 149.0,
      rating: 4.9,
      ratingCount: 980,
      duration: '30 mins',
      description: 'Fixing loose wiring, damaged switches & burnt sockets.',
    ),
    const TestPopularService(
      id: 'pop_3',
      name: 'Tap Leakage & Washer Repair',
      categoryName: 'Plumbing',
      imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?w=400&auto=format&fit=crop&q=80',
      startingPrice: 149.0,
      rating: 4.7,
      ratingCount: 850,
      duration: '30 mins',
      description: 'Fixing dripping taps, replacing broken washers & internal spindles.',
    ),
    const TestPopularService(
      id: 'pop_4',
      name: 'RO Purifier Filter Replacement',
      categoryName: 'RO / Water Purifier Service',
      imageUrl: 'https://images.unsplash.com/photo-1548839140-29a749e1cf4e?w=400&auto=format&fit=crop&q=80',
      startingPrice: 499.0,
      rating: 4.8,
      ratingCount: 620,
      duration: '45 mins',
      description: 'Complete RO servicing, filter change & TDS level check.',
    ),
    const TestPopularService(
      id: 'pop_5',
      name: 'Full House Deep Cleaning',
      categoryName: 'Home Cleaning',
      imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?w=400&auto=format&fit=crop&q=80',
      startingPrice: 1999.0,
      rating: 4.9,
      ratingCount: 1150,
      duration: '4 hrs',
      description: '360° deep cleaning of bedrooms, living area, kitchen & bathrooms.',
    ),
  ];
}
