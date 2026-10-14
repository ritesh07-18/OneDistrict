import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/constants/categories.dart';
import 'package:onedistrict/features/categories/screens/category_listings_screen.dart';
import 'package:onedistrict/app/app_router.dart';
import 'package:onedistrict/core/widgets/responsive_content.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class WeddingEventsScreen extends StatefulWidget {
  const WeddingEventsScreen({super.key});

  @override
  State<WeddingEventsScreen> createState() => _WeddingEventsScreenState();
}

class _WeddingEventsScreenState extends State<WeddingEventsScreen> {
  @override
  void initState() {
    super.initState();
    seo.set(
      title: PageSeo.weddingTitle,
      description: PageSeo.weddingDescription,
      keywords: PageSeo.weddingKeywords,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(Provider.of<LanguageProvider>(context).tr('wedding_events')),
        backgroundColor: const Color(0xFFE91E63),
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
        itemCount: weddingEventCategories.length,
        itemBuilder: (context, index) {
          final cat = weddingEventCategories[index];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              odPush(context, CategoryListingsScreen(category: cat.name),
                  location: OdRoutes.categoryDetail(cat.name));
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.transparent,
                  child: Icon(cat.icon, color: cat.color, size: 28),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    Provider.of<LanguageProvider>(context).trCategory(cat.name),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      ),
    );
  }
}
