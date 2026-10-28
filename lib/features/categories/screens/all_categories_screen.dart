import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/core/models/category_item.dart';
import 'package:onedistrict/features/categories/screens/category_listings_screen.dart';
import 'package:onedistrict/features/categories/screens/other_categories_screen.dart';
import 'package:onedistrict/features/categories/screens/wedding_events_screen.dart';
import 'package:onedistrict/features/properties/screens/properties_screen.dart';
import 'package:onedistrict/features/vehicles/screens/vehicles_screen.dart';
import 'package:onedistrict/features/businesses/screens/businesses_screen.dart';
import 'package:onedistrict/features/services/screens/services_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class AllCategoriesScreen extends StatelessWidget {
  const AllCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    seo.set(
      title: PageSeo.allCategoriesTitle,
      description: PageSeo.allCategoriesDescription,
      keywords: PageSeo.allCategoriesKeywords,
    );
    final tiles = <CategoryItem>[
      ...allCategories,
      otherCategory,
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(Provider.of<LanguageProvider>(context).tr('all_categories')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: ResponsiveContent(
        maxWidth: 1200,
        child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemCount: tiles.length,
        itemBuilder: (context, index) {
          final cat = tiles[index];
          return _CategoryCard(
            item: cat,
            onTap: () {
              if (cat.name == otherCategory.name) {
                odPush(context, const OtherCategoriesScreen(),
                    location: OdRoutes.otherCategories);
              } else if (cat.name == weddingEventsCategory.name) {
                odPush(context, const WeddingEventsScreen(),
                    location: OdRoutes.weddingEvents);
              } else if (cat.name == 'Properties') {
                odPush(context, const PropertiesScreen(),
                    location: OdRoutes.properties);
              } else if (cat.name == 'Vehicles') {
                odPush(context, const VehiclesScreen(),
                    location: OdRoutes.vehicles);
              } else if (cat.name == 'Business') {
                odPush(context, const BusinessesScreen(),
                    location: OdRoutes.businesses);
              } else if (cat.name == 'Services') {
                odPush(context, const ServicesScreen(),
                    location: OdRoutes.services);
              } else {
                odPush(context, CategoryListingsScreen(category: cat.name),
                    location: OdRoutes.categoryDetail(cat.name));
              }
            },
          );
        },
      ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final CategoryItem item;
  final VoidCallback onTap;

  const _CategoryCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: Colors.transparent,
            child: Icon(item.icon, color: item.color, size: 28),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              Provider.of<LanguageProvider>(context).trCategory(item.name),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
