import 'package:flutter/material.dart';
import 'package:onedistrict/features/test_home/data/test_home_store.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';

class TestAllServicesScreen extends StatefulWidget {
  const TestAllServicesScreen({super.key});

  @override
  State<TestAllServicesScreen> createState() => _TestAllServicesScreenState();
}

class _TestAllServicesScreenState extends State<TestAllServicesScreen> {
  String _searchQuery = '';
  String _selectedFilter = 'All';

  final List<String> _filterChips = [
    'All',
    'Cleaning & Pest',
    'Electric & Plumbing',
    'Beauty & Wellness',
    'Home Maintenance',
    'Domestic Help',
  ];

  List<TestCategoryItem> _getFilteredCategories(List<TestCategoryItem> activeCategories) {
    return activeCategories.where((cat) {
      final matchesQuery = _searchQuery.isEmpty ||
          cat.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          cat.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          cat.keywords.any((kw) => kw.contains(_searchQuery.toLowerCase()));

      if (!matchesQuery) return false;

      switch (_selectedFilter) {
        case 'Cleaning & Pest':
          return cat.name == 'Home Cleaning' || cat.name == 'Pest Control';
        case 'Electric & Plumbing':
          return cat.name == 'Electrician' ||
              cat.name == 'Plumbing' ||
              cat.name == 'AC & Appliance Repair' ||
              cat.name == 'RO / Water Purifier Service';
        case 'Beauty & Wellness':
          return cat.name == "Women's Salon & Beauty" ||
              cat.name == 'Makeup Services' ||
              cat.name == "Men's Grooming" ||
              cat.name == 'Massage & Spa';
        case 'Home Maintenance':
          return cat.name == 'Carpentry' ||
              cat.name == 'CCTV / Security Installation' ||
              cat.name == 'Home Painting' ||
              cat.name == 'Home Improvement';
        case 'Domestic Help':
          return cat.name == 'Cooking Assistance' ||
              cat.name == 'Household Help';
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: TestHomeStore.instance,
      builder: (context, _) {
        final activeCategories = TestHomeStore.instance.categories.where((c) => c.isEnabled).toList();
        final displayList = _getFilteredCategories(activeCategories);

        return Scaffold(
          backgroundColor: TestColors.background,
          appBar: AppBar(
            backgroundColor: TestColors.navy,
            elevation: 0,
            centerTitle: false,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'All Home Services (${activeCategories.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const Text(
                  'Select a category to view instant booking options',
                  style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              // Header Search Container
              Container(
                color: TestColors.navy,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: TextField(
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search active categories...',
                    hintStyle: const TextStyle(color: TestColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: TestColors.navy),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),

              // Filter Chips Row
              SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  itemCount: _filterChips.length,
                  itemBuilder: (context, index) {
                    final chip = _filterChips[index];
                    final isSelected = _selectedFilter == chip;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(chip),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedFilter = chip;
                            });
                          }
                        },
                        selectedColor: TestColors.navy,
                        backgroundColor: TestColors.white,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : TestColors.black,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 12,
                        ),
                        side: BorderSide(
                          color: isSelected ? TestColors.navy : TestColors.cardBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Category List
              Expanded(
                child: displayList.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching active categories found',
                          style: TextStyle(color: TestColors.textMuted),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: displayList.length,
                        itemBuilder: (context, index) {
                          final cat = displayList[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: TestColors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: TestColors.cardBorder, width: 1),
                              boxShadow: TestDecorations.cardShadow,
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(12),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TestCategoryDetailScreen(
                                      categoryName: cat.name,
                                    ),
                                  ),
                                );
                              },
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  cat.illustrationUrl,
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, _) => Container(
                                    width: 60,
                                    height: 60,
                                    color: TestColors.navy.withValues(alpha: 0.1),
                                    child: const Icon(
                                      Icons.home_repair_service_rounded,
                                      color: TestColors.navy,
                                    ),
                                  ),
                                ),
                              ),
                              title: Text(
                                cat.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: TestColors.black,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  cat.description,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: TestColors.textMuted,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                              trailing: ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TestCategoryDetailScreen(
                                        categoryName: cat.name,
                                      ),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: TestColors.navy,
                                  foregroundColor: TestColors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text(
                                  'Explore',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
