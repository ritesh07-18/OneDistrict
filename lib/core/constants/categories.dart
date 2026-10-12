import 'package:flutter/material.dart';

import 'package:onedistrict/core/models/category_item.dart';

/// The shipped catalogue of business categories for the district.
///
/// Ordering is the order tiles appear on the home screen and in the category
/// picker. Adding an entry here makes it selectable everywhere and needs no
/// database change, because `listings.category` stores the
/// [CategoryItem.name] string.
///
/// The type is declared as `List<CategoryItem>` rather than a bare list
/// literal so the elements are not inferred as an anonymous subtype of
/// [CategoryItem] - that inference is what previously made
/// `core/constants/categories.dart` impossible to import from a typed context.
const List<CategoryItem> allCategories = [
  CategoryItem(name: 'Properties', icon: Icons.home_work, color: Color(0xFF2E7D32), type: 'Property'),
  CategoryItem(name: 'Vehicles', icon: Icons.directions_car, color: Color(0xFF1565C0), type: 'Vehicle'),
  CategoryItem(name: 'Business', icon: Icons.business, color: Color(0xFF6A1B9A), type: 'Business'),
  CategoryItem(name: 'Restaurant', icon: Icons.restaurant_menu, color: Color(0xFFE53935), keywords: ['restaurant', 'resturant', 'dhaba', 'food corner']),
  CategoryItem(name: 'Sweet Shop', icon: Icons.cake, color: Color(0xFFD81B60), keywords: ['sweet shop', 'mithai', 'sweet']),
  CategoryItem(name: 'Bakery', icon: Icons.bakery_dining, color: Color(0xFF8D6E63), keywords: ['bakery', 'baker']),
  CategoryItem(name: 'Catering', icon: Icons.room_service, color: Color(0xFFF4511E), keywords: ['catering', 'caterer']),
  CategoryItem(name: 'Decoration', icon: Icons.celebration, color: Color(0xFFAD1457), keywords: ['decoration', 'decorator', 'decor']),
  CategoryItem(name: 'Event Planner', icon: Icons.event_available, color: Color(0xFF3949AB), keywords: ['event planner', 'event', 'function']),
  CategoryItem(name: 'Tent House', icon: Icons.holiday_village, color: Color(0xFF00838F), keywords: ['tent house', 'tent', 'shamiyana']),
  CategoryItem(name: 'Banquet Hall', icon: Icons.castle, color: Color(0xFF43A047), keywords: ['banquet hall', 'banquet', 'function hall', 'lawn', 'garden']),
  CategoryItem(name: 'Makeup', icon: Icons.brush, color: Color(0xFFF06292), keywords: ['makeup', 'make-up', 'makeup artist', 'bridal makeup']),
  CategoryItem(name: 'Fireworks', icon: Icons.auto_awesome, color: Color(0xFFF57C00), keywords: ['fireworks', 'firework', 'crackers', 'patakha']),
  CategoryItem(name: 'Pandit Ji', icon: Icons.self_improvement, color: Color(0xFF8E24AA), keywords: ['pandit', 'pandit ji', 'purohit', 'pooja', 'puja', 'priest']),
  CategoryItem(name: 'DJ & Sound', icon: Icons.music_note, color: Color(0xFF7B1FA2), keywords: ['dj', 'sound', 'dj & sound']),
  CategoryItem(name: 'Travels & Taxi', icon: Icons.airport_shuttle, color: Color(0xFF1E88E5), keywords: ['travels', 'travel', 'taxi', 'cab']),
  CategoryItem(name: 'Pharmacy & Medical', icon: Icons.local_pharmacy, color: Color(0xFF26A69A), keywords: ['medical', 'pharmacy', 'medicine', 'pathology', 'clinic']),
  CategoryItem(name: 'Hardware Shop', icon: Icons.hardware, color: Color(0xFF78909C), keywords: ['hardware']),
  CategoryItem(name: 'Grocery & Kirana', icon: Icons.storefront, color: Color(0xFFFB8C00), keywords: ['grocery', 'kirana', 'provision']),
  CategoryItem(name: 'Clothing & Fashion', icon: Icons.shopping_bag, color: Color(0xFF5E35B1), keywords: ['clothing', 'garment', 'fashion', 'dress']),
  CategoryItem(name: 'Hotel & Lodge', icon: Icons.hotel, color: Color(0xFF6D4C41), keywords: ['hotel', 'lodge', 'guest house']),
  CategoryItem(name: 'Electronics Shop', icon: Icons.tv, color: Color(0xFF00ACC1), keywords: ['electronics', 'electronic shop', 'tv shop']),
  CategoryItem(name: 'Gym & Fitness', icon: Icons.fitness_center, color: Color(0xFF455A64), keywords: ['gym', 'fitness']),
  CategoryItem(name: 'Electrician', icon: Icons.electrical_services, color: Color(0xFFF9A825), keywords: ['electrician', 'electric', 'wireman', 'bijli']),
  CategoryItem(name: 'Plumber', icon: Icons.plumbing, color: Color(0xFF00838F), keywords: ['plumber', 'plumbing', 'nalka']),
  CategoryItem(name: 'Carpenter', icon: Icons.chair, color: Color(0xFF8D6E63), keywords: ['carpenter', 'badhai', 'furniture']),
  CategoryItem(name: 'Driver', icon: Icons.drive_eta, color: Color(0xFF3949AB), keywords: ['driver']),
  CategoryItem(name: 'POP Worker', icon: Icons.home_repair_service, color: Color(0xFFAD1457), keywords: ['pop worker', 'popworker', 'pop contractor', 'pop design', 'pop ceiling', 'pop work', 'gypsum', 'false ceiling', 'pvc']),
  CategoryItem(name: 'Metal Worker', icon: Icons.iron, color: Color(0xFF546E7A), keywords: ['metal', 'loha', 'iron', 'fabrication', 'aluminium', 'aluminum', 'steel', 'railing']),
  CategoryItem(name: 'Painter', icon: Icons.format_paint, color: Color(0xFFD81B60), keywords: ['painter', 'painting', 'paint', 'rangi']),
  CategoryItem(name: 'Mason', icon: Icons.house_siding, color: Color(0xFF7CB342), keywords: ['mason', 'mistri']),
  CategoryItem(name: 'Welder', icon: Icons.local_fire_department, color: Color(0xFFE53935), keywords: ['welder', 'welding']),
  CategoryItem(name: 'AC Repair', icon: Icons.ac_unit, color: Color(0xFF00ACC1), keywords: ['ac repair', 'a/c repair', 'air conditioner', 'cooler', 'ac & ro']),
  CategoryItem(name: 'Mobile Repair', icon: Icons.smartphone, color: Color(0xFF5E35B1), keywords: ['mobile repair', 'mobile', 'phone repair']),
  CategoryItem(name: 'Tailor', icon: Icons.checkroom, color: Color(0xFFFB8C00), keywords: ['tailor', 'darzi', 'stitching']),
  CategoryItem(name: 'Mechanic', icon: Icons.build, color: Color(0xFF455A64), keywords: ['mechanic', 'workshop', 'servicing', 'bike repair', 'car repair', 'car repairing', 'vehicle repair', 'auto repair', 'auto garage', 'garage', 'motorcycle repair', 'scooter repair']),
  CategoryItem(name: 'Daily Worker', icon: Icons.construction, color: Color(0xFF616161), keywords: ['daily worker', 'daily labour', 'daily labor', 'mazdoor']),
  CategoryItem(name: 'CCTV & Security', icon: Icons.security, color: Color(0xFF37474F), keywords: ['cctv', 'cctv installation', 'security service']),
  CategoryItem(name: 'RO & Appliance Repair', icon: Icons.water_drop, color: Color(0xFF0277BD), keywords: ['ro filter', 'r.o', 'ro service', 'gas stove', 'mixer repair', 'appliance repair']),
  CategoryItem(name: 'Solar', icon: Icons.solar_power, color: Color(0xFFF9A825), keywords: ['solar', 'solar panel']),
  CategoryItem(name: 'Interior Designer', icon: Icons.chair_alt, color: Color(0xFF6D4C41), keywords: ['interior', 'interior designer', 'architect']),
  CategoryItem(name: 'TV Technician', icon: Icons.live_tv, color: Color(0xFFC62828), keywords: ['tv technician', 'tv repair']),
  CategoryItem(name: 'Beautician', icon: Icons.face_retouching_natural, color: Color(0xFFEC407A), keywords: ['beautician', 'salon', 'parlour', 'parlor', 'makeup']),
  CategoryItem(name: 'Cook', icon: Icons.restaurant, color: Color(0xFFFF7043), keywords: ['cook', 'khansama', 'chef']),
  CategoryItem(name: 'Tutor', icon: Icons.school, color: Color(0xFF1E88E5), keywords: ['tutor', 'tuition', 'tution', 'teacher', 'coaching']),
  CategoryItem(name: 'Photographer', icon: Icons.photo_camera, color: Color(0xFF6D4C41), keywords: ['photographer', 'photo', 'videographer']),
];

const otherCategory = CategoryItem(name: 'Other', icon: Icons.more_horiz, color: Color(0xFF757575));

const weddingEventsCategory = CategoryItem(name: 'Wedding & Events', icon: Icons.diamond, color: Color(0xFFE91E63));

const weddingEventCategoryNames = [
  'Catering',
  'Decoration',
  'Event Planner',
  'Tent House',
  'Banquet Hall',
  'DJ & Sound',
  'Photographer',
  'Makeup',
  'Fireworks',
  'Pandit Ji',
];

final weddingEventCategories = [
  for (final name in weddingEventCategoryNames)
    allCategories.firstWhere((c) => c.name == name),
];

const _homeCategoryNames = [
  'Properties',
  'Vehicles',
  'Business',
  'Restaurant',
  'Sweet Shop',
  'Electrician',
  'Plumber',
  'Carpenter',
  'Driver',
  'Grocery & Kirana',
];

final homeCategories = [
  for (final name in _homeCategoryNames)
    allCategories.firstWhere((c) => c.name == name),
];

CategoryItem categoryItemByName(String? name) {
  if (name == null || name.isEmpty) return const CategoryItem(name: 'Business', icon: Icons.business, color: Color(0xFF6A1B9A), type: 'Business');
  for (final cat in allCategories) {
    if (cat.name.toLowerCase() == name.toLowerCase()) return cat;
  }
  return CategoryItem(name: name, icon: Icons.category, color: const Color(0xFF009688));
}

String categoryToType(String category) {
  final item = categoryItemByName(category);
  return item.type;
}

Set<String> get predefinedCategoryNames =>
    allCategories.map((c) => c.name).toSet();

/// Builds a Supabase `.or(...)` filter string that matches a category:
/// type-based for Properties/Vehicles/Business/Services, plus the category
/// column and keyword matches on the title (for older "shyam-plumber" style
/// listings that never set the category column).
String categoryOrFilter(String categoryName) {
  final item = categoryItemByName(categoryName);
  final parts = <String>[];
  switch (item.name) {
    case 'Properties':
      parts.add('type.eq.Property');
      break;
    case 'Vehicles':
      parts.add('type.eq.Vehicle');
      break;
    case 'Business':
      parts.add('type.eq.Business');
      break;
    case 'Services':
      parts.add('type.eq.Service');
      break;
  }
  parts.add('category.eq."${item.name}"');
  parts.addAll(item.keywords.map((kw) => 'title.ilike."%$kw%"'));
  return parts.join(',');
}
