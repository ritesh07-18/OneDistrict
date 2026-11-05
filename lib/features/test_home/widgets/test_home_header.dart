import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/features/location/providers/user_location_provider.dart';
import 'package:onedistrict/features/location/widgets/location_selector.dart';
import 'package:onedistrict/features/test_home/data/test_home_mock_data.dart';
import 'package:onedistrict/features/test_home/models/test_service_models.dart';
import 'package:onedistrict/features/test_home/screens/test_category_detail_screen.dart';
import 'package:onedistrict/features/test_home/theme/test_home_theme.dart';
import 'package:onedistrict/features/test_home/widgets/test_service_booking_sheet.dart';

class TestHomeHeader extends StatefulWidget {
  final ValueChanged<TestCategoryItem>? onCategorySelected;
  final VoidCallback? onProfileTap;

  const TestHomeHeader({
    super.key,
    this.onCategorySelected,
    this.onProfileTap,
  });

  @override
  State<TestHomeHeader> createState() => _TestHomeHeaderState();
}

class _TestHomeHeaderState extends State<TestHomeHeader>
    with SingleTickerProviderStateMixin {
  int _placeholderIndex = 0;
  Timer? _rotationTimer;

  @override
  void initState() {
    super.initState();
    _startPlaceholderRotation();
  }

  void _startPlaceholderRotation() {
    _rotationTimer?.cancel();
    _rotationTimer = Timer.periodic(const Duration(milliseconds: 2600), (timer) {
      if (mounted) {
        setState(() {
          _placeholderIndex =
              (_placeholderIndex + 1) % TestHomeMockData.searchPlaceholders.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _rotationTimer?.cancel();
    super.dispose();
  }

  void _openLocationSelector(BuildContext context) {
    showLocationSelector(context);
  }

  void _openSearchModal(BuildContext context) {
    showSearch(
      context: context,
      delegate: _TestServiceSearchDelegate(
        onCategorySelected: widget.onCategorySelected,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<UserLocationProvider>(context);
    final locationLabel = locationProvider.hasLocation
        ? locationProvider.label
        : 'Select City / Locality';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: TestColors.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        left: 20,
        right: 20,
        bottom: 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Brand & Actions
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.home_repair_service_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('OneDistrict', style: TestTypography.headerLogo),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Har Samasya Ka Ek Samadhan',
                      style: TestTypography.headerTagline,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Profile Icon
              GestureDetector(
                onTap: widget.onProfileTap,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Location Selector Bar
          GestureDetector(
            onTap: () => _openLocationSelector(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      locationLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      color: Colors.white, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // White Search Bar with dynamic rotating placeholder
          GestureDetector(
            onTap: () => _openSearchModal(context),
            child: Container(
              width: double.infinity,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: TestColors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1F000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      color: TestColors.navy, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder:
                          (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.0, 0.3),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Text(
                        TestHomeMockData.searchPlaceholders[_placeholderIndex],
                        key: ValueKey<int>(_placeholderIndex),
                        style: const TextStyle(
                          color: TestColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: TestColors.navy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: TestColors.navy,
                      size: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestServiceSearchDelegate extends SearchDelegate<String> {
  final ValueChanged<TestCategoryItem>? onCategorySelected;

  _TestServiceSearchDelegate({this.onCategorySelected});

  @override
  String get searchFieldLabel => 'Search all home services...';

  @override
  ThemeData appBarTheme(BuildContext context) {
    return ThemeData(
      scaffoldBackgroundColor: TestColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: TestColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        hintStyle: TextStyle(color: Color(0xFFCBD5E1)),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear, color: Colors.white),
          onPressed: () {
            query = '';
          },
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back, color: Colors.white),
      onPressed: () {
        close(context, '');
      },
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    return _buildFilteredResults(context);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    return _buildFilteredResults(context);
  }

  Widget _buildFilteredResults(BuildContext context) {
    final cleanQuery = query.toLowerCase().trim();
    final matchingCategories = TestHomeMockData.categories.where((cat) {
      if (!cat.isEnabled) return false;
      if (cleanQuery.isEmpty) return true;
      return cat.name.toLowerCase().contains(cleanQuery) ||
          cat.description.toLowerCase().contains(cleanQuery) ||
          cat.keywords.any((kw) => kw.contains(cleanQuery));
    }).toList();

    final matchingPopular = TestHomeMockData.popularServices.where((ps) {
      if (cleanQuery.isEmpty) return true;
      return ps.name.toLowerCase().contains(cleanQuery) ||
          ps.categoryName.toLowerCase().contains(cleanQuery) ||
          ps.description.toLowerCase().contains(cleanQuery);
    }).toList();

    if (matchingCategories.isEmpty && matchingPopular.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off_rounded,
                size: 64, color: TestColors.textMuted),
            const SizedBox(height: 16),
            Text(
              'No services found for "$query"',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: TestColors.black,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Try searching for Electrician, AC Service, Cleaning, or Plumbing',
              style: TextStyle(fontSize: 13, color: TestColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (matchingCategories.isNotEmpty) ...[
          const Text(
            'Service Categories',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: TestColors.black,
            ),
          ),
          const SizedBox(height: 12),
          ...matchingCategories.map(
            (cat) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: TestColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: TestColors.cardBorder),
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    cat.illustrationUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                ),
                title: Text(
                  cat.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: TestColors.black,
                  ),
                ),
                subtitle: Text(
                  cat.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12, color: TestColors.textMuted),
                ),
                trailing: const Icon(Icons.chevron_right,
                    color: TestColors.navy),
                onTap: () {
                  close(context, cat.name);
                  if (onCategorySelected != null) {
                    onCategorySelected!(cat);
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TestCategoryDetailScreen(
                          categoryName: cat.name,
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (matchingPopular.isNotEmpty) ...[
          const Text(
            'Popular Packages & Repairs',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: TestColors.black,
            ),
          ),
          const SizedBox(height: 12),
          ...matchingPopular.map(
            (ps) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: TestColors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: TestColors.cardBorder),
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    ps.imageUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                  ),
                ),
                title: Text(
                  ps.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: TestColors.black,
                  ),
                ),
                subtitle: Text(
                  'Starting at ₹${ps.startingPrice.toStringAsFixed(0)} • ★ ${ps.rating}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: TestColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: ElevatedButton(
                  onPressed: () {
                    close(context, ps.name);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TestCategoryDetailScreen(
                          categoryName: ps.categoryName,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: TestColors.navy,
                    foregroundColor: TestColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Book'),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
