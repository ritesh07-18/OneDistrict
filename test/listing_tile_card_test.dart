import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/widgets/listing_image_view.dart';
import 'package:onedistrict/core/widgets/listing_tile_card.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:provider/provider.dart';

Widget _wrap(Widget child, {required Size size}) {
  return ChangeNotifierProvider<LanguageProvider>(
    create: (_) => LanguageProvider(),
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(
          body: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

final Map<String, dynamic> listing = <String, dynamic>{
  'title': '3BHK Flat for Rent',
  'image_url': '',
  'location': 'Balrampur',
  'district': 'Balrampur',
  'type': 'Rent',
  'price': '12000',
  'rating_count': 2,
  'avg_rating': 4.5,
  'featured': true,
};

void main() {
  const phone = Size(400, 800);
  const laptop = Size(1400, 900);

  testWidgets('photo fills the full height and takes 30% of the width',
      (tester) async {
    await tester.pumpWidget(_wrap(
      ListingTileCard(listing: listing, onTap: () {}),
      size: phone,
    ));

    final row = tester.getSize(
      find.descendant(
        of: find.byType(ListingTileCard),
        matching: find.byType(Row),
      ).first,
    );
    final photo = tester.getSize(find.byType(ListingImageView));

    // The photo is the left panel: it stretches the full tile height...
    expect(photo.height, row.height);
    // ...and claims 3/10 of the row, i.e. the 30% split.
    expect(photo.width / row.width, closeTo(0.3, 0.01));
  });

  testWidgets('laptop tile is taller than the phone tile', (tester) async {
    await tester.pumpWidget(_wrap(
      ListingTileCard(listing: listing, onTap: () {}),
      size: phone,
    ));
    final phoneHeight = tester.getSize(find.byType(ListingImageView)).height;

    await tester.pumpWidget(_wrap(
      ListingTileCard(listing: listing, onTap: () {}),
      size: laptop,
    ));
    final laptopHeight = tester.getSize(find.byType(ListingImageView)).height;

    expect(laptopHeight, greaterThan(phoneHeight));
  });

  testWidgets('title, location and price render inside one row', (tester) async {
    await tester.pumpWidget(_wrap(
      ListingTileCard(listing: listing, onTap: () {}),
      size: laptop,
    ));

    expect(find.text('3BHK Flat for Rent'), findsOneWidget);
    expect(find.textContaining('Balrampur'), findsOneWidget);
    expect(find.text('\u20B912000'), findsOneWidget);
  });

  testWidgets('a listing without a price falls back to the label', (tester) async {
    await tester.pumpWidget(_wrap(
      ListingTileCard(
        listing: <String, dynamic>{'title': 'No price', 'location': 'Tulsipur'},
        onTap: () {},
      ),
      size: laptop,
    ));

    expect(find.text('Contact for Pricing'), findsOneWidget);
  });
}