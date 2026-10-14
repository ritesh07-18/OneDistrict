import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/utils/seo_tags.dart';
import 'package:onedistrict/core/utils/page_seo.dart';

class OtherCategoriesScreen extends StatelessWidget {
  const OtherCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    seo.set(
      title: PageSeo.otherCategoriesTitle,
      description: PageSeo.otherCategoriesDescription,
      keywords: PageSeo.otherCategoriesKeywords,
    );
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(tr('other')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.storefront_outlined, size: 60, color: Colors.grey),
            const SizedBox(height: 12),
            Text(tr('no_listings_now'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              tr('check_later'),
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
