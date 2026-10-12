import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/utils/image_utils.dart';

void main() {
  group('parseImageUrls', () {
    test('returns every comma-separated photo', () {
      const raw = 'https://x.supabase.co/storage/v1/object/public/listings/a.jpg,'
          'https://x.supabase.co/storage/v1/object/public/listings/b.jpg,'
          'https://x.supabase.co/storage/v1/object/public/listings/c.jpg';
      expect(parseImageUrls(raw).length, 3);
      expect(imageCount(raw), 3);
    });

    test('trims blanks and drops empty entries', () {
      expect(parseImageUrls(' a.jpg , , b.jpg '), ['a.jpg', 'b.jpg']);
    });

    test('handles null and empty values', () {
      expect(parseImageUrls(null), isEmpty);
      expect(parseImageUrls(''), isEmpty);
      expect(imageCount(null), 0);
      expect(thumbnailUrl(null), '');
    });
  });

  group('thumbnailUrlAt', () {
    const raw = 'https://x.supabase.co/storage/v1/object/public/listings/a.jpg,'
        'https://x.supabase.co/storage/v1/object/public/listings/b.jpg';

    test('resolves each photo to its own distinct URL', () {
      final first = thumbnailUrlAt(raw, 0);
      final second = thumbnailUrlAt(raw, 1);
      expect(first, isNotEmpty);
      expect(second, isNotEmpty);
      expect(first, isNot(second));
      expect(first, contains('/listings/a.jpg'));
      expect(second, contains('/listings/b.jpg'));
    });

    test('routes through the image render service', () {
      expect(
        thumbnailUrlAt(raw, 1),
        contains('/storage/v1/render/image/public/listings/b.jpg'),
      );
    });

    test('returns empty string for out-of-range indexes', () {
      expect(thumbnailUrlAt(raw, 2), '');
      expect(thumbnailUrlAt(raw, -1), '');
    });
  });

  group('imageRequestUrl', () {
    const object =
        'https://x.supabase.co/storage/v1/object/public/listings/a.jpg';

    test('optimised form routes through the render service', () {
      final url = imageRequestUrl(object, width: 320, height: 420, quality: 65);
      expect(url, contains('/storage/v1/render/image/public/listings/a.jpg'));
      expect(url, contains('width=320'));
      expect(url, contains('height=420'));
      expect(url, contains('quality=65'));
      expect(url, contains('resize=cover'));
    });

    test('untransformed form is the URL getPublicUrl produced', () {
      // This is the fallback used on projects without Image Transformations,
      // where the render endpoint answers 403.
      expect(imageRequestUrl(object, transform: false), object);
    });

    test('appends with & when the URL already carries a query', () {
      final signed = '$object?token=abc123';
      final url = imageRequestUrl(signed, width: 400);
      expect(
        url,
        'https://x.supabase.co/storage/v1/render/image/public/listings/a.jpg'
        '?token=abc123&width=400&height=300&resize=cover&quality=70',
      );
      expect('?'.allMatches(url).length, 1);
    });

    test('leaves non-Supabase URLs untouched', () {
      expect(imageRequestUrl('https://cdn.example.com/a.png'), 'https://cdn.example.com/a.png');
      expect(imageRequestUrl('https://cdn.example.com/a.png', transform: false), 'https://cdn.example.com/a.png');
    });

    test('handles an empty URL', () {
      expect(imageRequestUrl(''), '');
    });
  });

  group('rawImageUrl', () {
    test('reverses the render rewrite', () {
      const render =
          'https://x.supabase.co/storage/v1/render/image/public/listings/a.jpg';
      expect(
        rawImageUrl(render),
        'https://x.supabase.co/storage/v1/object/public/listings/a.jpg',
      );
    });

    test('is a no-op on an already plain URL', () {
      const object =
          'https://x.supabase.co/storage/v1/object/public/listings/a.jpg';
      expect(rawImageUrl(object), object);
    });
  });
}