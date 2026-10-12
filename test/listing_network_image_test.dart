import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/utils/image_utils.dart';
import 'package:onedistrict/core/widgets/listing_network_image.dart';

const storageUrl =
    'https://demo.supabase.co/storage/v1/object/public/listings/photo.jpg';

const renderUrl =
    'https://demo.supabase.co/storage/v1/render/image/public/listings/photo.jpg';

void main() {
  tearDown(ImageUrlResolver.reset);

  group('ImageUrlResolver', () {
    test('asks for the optimised URL while transforms are believed to work', () {
      expect(ImageUrlResolver.transformUsable, isTrue);
      expect(
        ImageUrlResolver.resolve(storageUrl),
        startsWith(renderUrl),
      );
      expect(ImageUrlResolver.resolve(storageUrl), contains('width=400'));
    });

    test('a rejection flips transforms off and hands back the raw URL', () {
      final failing = ImageUrlResolver.resolve(storageUrl);

      expect(ImageUrlResolver.retryAfterFailure(failing), storageUrl);
      expect(ImageUrlResolver.transformUsable, isFalse);
    });

    test('later photos skip the doomed request', () {
      ImageUrlResolver.retryAfterFailure(ImageUrlResolver.resolve(storageUrl));

      // No render call at all, and no query string on the object URL.
      expect(ImageUrlResolver.resolve(storageUrl), storageUrl);
    });

    test('a failure on the raw URL yields no retry', () {
      expect(ImageUrlResolver.retryAfterFailure(storageUrl), isNull);
    });

    test('an explicit transform overrides the remembered verdict', () {
      ImageUrlResolver.retryAfterFailure(ImageUrlResolver.resolve(storageUrl));

      expect(ImageUrlResolver.resolve(storageUrl, transform: true),
          startsWith(renderUrl));
      expect(ImageUrlResolver.resolve(storageUrl, transform: false),
          storageUrl);
    });

    test('non-Supabase URLs are never rewritten or retried', () {
      const cdn = 'https://cdn.example.com/a.png';
      expect(ImageUrlResolver.resolve(cdn), cdn);
      expect(ImageUrlResolver.retryAfterFailure(cdn), isNull);
      expect(ImageUrlResolver.transformUsable, isTrue);
    });

    test('passes sizing hints through', () {
      final url = ImageUrlResolver.resolve(
        storageUrl,
        width: 320,
        height: 420,
        quality: 65,
        resize: 'contain',
      );
      expect(url, contains('width=320'));
      expect(url, contains('height=420'));
      expect(url, contains('quality=65'));
      expect(url, contains('resize=contain'));
    });

    test('reset restores the optimistic default', () {
      ImageUrlResolver.retryAfterFailure(ImageUrlResolver.resolve(storageUrl));
      expect(ImageUrlResolver.transformUsable, isFalse);

      ImageUrlResolver.reset();
      expect(ImageUrlResolver.transformUsable, isTrue);
      expect(ImageUrlResolver.resolve(storageUrl), startsWith(renderUrl));
    });
  });

  group('ListingNetworkImage', () {
    testWidgets('shows the placeholder while the photo is still loading',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListingNetworkImage(
              imageUrl: storageUrl,
              placeholderIcon: Icons.hourglass_empty,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.hourglass_empty), findsOneWidget);
      expect(find.byType(ListingNetworkImage), findsOneWidget);
    });

    testWidgets('an empty URL still builds a usable placeholder',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ListingNetworkImage(imageUrl: '')),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(ListingNetworkImage), findsOneWidget);
    });

    testWidgets('passes size hints through to the loader', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListingNetworkImage(
              imageUrl: storageUrl,
              width: 120,
              height: 90,
            ),
          ),
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.width, 120);
      expect(image.height, 90);
    });
  });
}
