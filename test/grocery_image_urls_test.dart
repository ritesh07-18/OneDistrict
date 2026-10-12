import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';

/// Mirrors the exact shape `grocery_products.image_url` holds in production:
/// a single Supabase object URL, no query string.
const productUrl =
    'https://demo.supabase.co/storage/v1/object/public/grocery-products/35.jpg';

const productRenderUrl =
    'https://demo.supabase.co/storage/v1/render/image/public/grocery-products/35.jpg';

void main() {
  tearDown(ImageUrlResolver.reset);

  group('grocery product image URLs', () {
    test('a product column holds one whole URL, not a comma list', () {
      expect(firstImageUrl(productUrl), productUrl);
      expect(imageCount(productUrl), 1);
    });

    test('resolves to the optimised endpoint first', () {
      expect(
        ImageUrlResolver.resolve(productUrl, width: 200, height: 200, quality: 65),
        startsWith(productRenderUrl),
      );
    });

    test('falls back to the raw object URL when transforms are rejected', () {
      // The project has Image Transformations disabled, so the render path
      // answers 403 FeatureNotEnabled. Every grocery photo must still load.
      final failing =
          ImageUrlResolver.resolve(productUrl, width: 200, height: 200, quality: 65);

      expect(ImageUrlResolver.retryAfterFailure(failing), productUrl);
      expect(ImageUrlResolver.resolve(productUrl, width: 200, height: 200, quality: 65),
          productUrl);
    });

    test('an empty product image resolves to an empty URL', () {
      expect(firstImageUrl(''), isNull);
      expect(thumbnailUrl(''), isEmpty);
      expect(detailImageUrl(''), isEmpty);
    });

    test('a product detail request fits the hint it was given', () {
      final url = ImageUrlResolver.resolve(productUrl,
          width: 800, height: 800, resize: 'contain');
      expect(url, contains('resize=contain'));
      expect(url, contains('width=800'));
    });
  });

  group('grocery image widgets', () {
    testWidgets('a product photo survives the 403 fallback', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListingNetworkImage(imageUrl: productUrl),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ListingNetworkImage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty product image builds without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ListingNetworkImage(imageUrl: ''))),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(ListingNetworkImage), findsOneWidget);
    });
  });
}