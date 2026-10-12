import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/core/constants/categories.dart';

class HomeSection {
  final int id;
  final String title;
  final String sectionType;
  final String sectionValue;
  final bool enabled;
  final int sortOrder;

  const HomeSection({
    required this.id,
    required this.title,
    required this.sectionType,
    required this.sectionValue,
    required this.enabled,
    required this.sortOrder,
  });

  factory HomeSection.fromRow(Map<String, dynamic> row) {
    return HomeSection(
      id: (row['id'] as num).toInt(),
      title: row['title']?.toString() ?? '',
      sectionType: row['section_type']?.toString() ?? 'category',
      sectionValue: row['section_value']?.toString() ?? '',
      enabled: row['enabled'] ?? true,
      sortOrder: (row['sort_order'] ?? 0) as int,
    );
  }
}

class HomeSectionService {
  static Future<List<HomeSection>> getEnabledSections() async {
    final data = await Supabase.instance.client
        .from('home_sections')
        .select()
        .eq('enabled', true)
        .order('sort_order', ascending: true);
    return data.map((e) => HomeSection.fromRow(Map<String, dynamic>.from(e))).toList();
  }

  static Future<List<HomeSection>> getAllSections() async {
    final data = await Supabase.instance.client
        .from('home_sections')
        .select()
        .order('sort_order', ascending: true);
    return data.map((e) => HomeSection.fromRow(Map<String, dynamic>.from(e))).toList();
  }

  /// Makes sure every category in `allCategories` has a row in `home_sections`
  /// (new categories start disabled). Called by the admin panel on load so the
  /// full list is always shown.
  static Future<void> ensureCategorySections() async {
    final existing = await Supabase.instance.client
        .from('home_sections')
        .select('section_type, section_value');
    final existingKeys = existing
        .map((e) => '${e['section_type']}|${e['section_value']}')
        .toSet();

    for (int i = 0; i < allCategories.length; i++) {
      final name = allCategories[i].name;
      if (existingKeys.contains('category|$name')) continue;
      await Supabase.instance.client.from('home_sections').insert({
        'title': name,
        'section_type': 'category',
        'section_value': name,
        'enabled': false,
        'sort_order': 100 + i,
      });
    }
  }

  static Future<void> toggleEnabled(int id, bool enabled) async {
    await Supabase.instance.client.from('home_sections').update({'enabled': enabled}).eq('id', id);
  }

  static Future<void> updateOrder(int id, int sortOrder) async {
    await Supabase.instance.client.from('home_sections').update({'sort_order': sortOrder}).eq('id', id);
  }
}
