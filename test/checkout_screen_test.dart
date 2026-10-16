import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/grocery/models/grocery_models.dart';
import 'package:onedistrict/features/grocery/providers/grocery_cart_provider.dart';
import 'package:onedistrict/features/grocery/screens/checkout_screen.dart';

/// Regression: the checkout must render even when neither `--dart-define` config
/// nor a loaded `.env` is present.
///
/// `RazorpayService.isConfigured` (read from `initState`) resolves the key via
/// `String.fromEnvironment`, falling back to `dotenv.env`. `dotenv.env` throws
/// `NotInitializedError` when `.env` was never loaded — which is always the case
/// on the web build — so a missing key used to crash the whole screen to blank.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'https://example.supabase.co',
        anonKey: 'anon',
      );
    } catch (_) {}
  });

  const store = GroceryStore(
    id: 1,
    name: 'Test Store',
    imageUrl: '',
    location: 'Balrampur',
    phone: '',
    description: '',
    isActive: true,
    minimumOrderValue: 199,
  );

  const product = GroceryProduct(
    id: 1,
    storeId: 1,
    name: 'Test Product',
    imageUrl: '',
    price: 120,
    mrp: 125,
    unit: '1kg',
    description: '',
    brand: '',
    isAvailable: true,
    isHidden: false,
    inStock: true,
    sortOrder: 0,
  );

  Widget wrap() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LanguageProvider>(
            create: (_) => LanguageProvider()),
        ChangeNotifierProvider<GroceryCartProvider>(
          create: (_) {
            final c = GroceryCartProvider();
            c.add(product, qty: 2);
            return c;
          },
        ),
      ],
      child: const MaterialApp(home: CheckoutScreen(store: store)),
    );
  }

  testWidgets('renders fully without a loaded dotenv or dart-define config',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap());
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.text('Checkout'), findsWidgets);
    expect(find.text('Order summary'), findsWidgets);
    expect(find.text('Price details'), findsWidgets);
    expect(find.text('Place Order'), findsWidgets);
  });

  testWidgets('renders fully on a narrow phone viewport', (tester) async {
    tester.view.physicalSize = const Size(380, 820);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap());
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.text('Order summary'), findsWidgets);
    expect(find.text('Place Order'), findsWidgets);
  });
}
