import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_food/core/api/api_client.dart';
import 'package:market_food/core/api/token_store.dart';
import 'package:market_food/core/i18n/language.dart';
import 'package:market_food/core/providers.dart';
import 'package:market_food/core/theme.dart';
import 'package:market_food/features/auth/data/auth_repository.dart';
import 'package:market_food/features/cart/data/cart_models.dart';
import 'package:market_food/features/cart/ui/cart_providers.dart';
import 'package:market_food/features/catalogue/data/catalogue_models.dart';
import 'package:market_food/features/catalogue/data/catalogue_repository.dart';
import 'package:market_food/features/catalogue/ui/aisles_screen.dart';
import 'package:market_food/features/catalogue/ui/catalogue_providers.dart';
import 'package:market_food/features/catalogue/ui/widgets/product_card.dart';
import 'package:market_food/shared/cart_bar.dart';
import 'package:market_food/shared/money.dart';

/// The aisle rail, the stepper and the basket bar: the three things a buyer touches most, and
/// the three that are easiest to break from another screen.
void main() {
  setUpAll(() {
    Money.symbol = 'DH';
    // No network in a test; the fallback face is enough to lay text out.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('the rail lists every aisle and opens the first one', (
    tester,
  ) async {
    await pumpApp(tester, const AislesScreen());

    for (final name in ['Riz & céréales', 'Huiles', 'Conserves']) {
      expect(
        find.text(name),
        findsWidgets,
        reason: '$name should be in the rail',
      );
    }
    // The first aisle is open, so its name is in the rail and again in the header.
    expect(find.text('Riz & céréales'), findsNWidgets(2));
    expect(find.text('42 produits'), findsOneWidget);
    expect(find.byType(ProductCard), findsWidgets);
  });

  testWidgets('tapping another aisle changes the products beside it', (
    tester,
  ) async {
    await pumpApp(tester, const AislesScreen());

    await tester.tap(find.text('Huiles'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Named in the rail and in the header, with its own count.
    expect(find.text('Huiles'), findsNWidgets(2));
    expect(find.text('23 produits'), findsOneWidget);
    expect(find.text('Riz & céréales'), findsOneWidget); // rail only now
  });

  testWidgets('the search field says which aisle it looks in', (tester) async {
    await pumpApp(tester, const AislesScreen());
    expect(find.text('Chercher dans Riz & céréales'), findsOneWidget);
  });

  testWidgets('a product already in the basket gets a stepper', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            height: 290,
            child: ProductCard(product: fakeProducts().first, onTap: () {}),
          ),
        ),
      ),
    );

    // p0 is in the fixed basket, twenty of them.
    expect(find.text('20'), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('a product not in the basket gets a plus and no quantity', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            height: 290,
            // p2 is not in the fixed basket.
            child: ProductCard(product: fakeProducts()[2], onTap: () {}),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.byIcon(Icons.remove), findsNothing);
  });

  testWidgets('the basket bar carries the running total', (tester) async {
    await pumpApp(tester, const Scaffold(bottomNavigationBar: CartBar()));

    expect(find.text('2 articles'), findsOneWidget);
    expect(find.text(Money.of(2939)), findsOneWidget);
  });

  testWidgets('an empty basket has no bar', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(bottomNavigationBar: CartBar()),
      cart: const Cart.empty(),
    );

    expect(find.text('Mon panier'), findsNothing);
  });
}

// ---- the shop these tests run in ---------------------------------------------------------

const _aisles = [
  ('Riz & céréales', 'rice', 42),
  ('Huiles', 'oil', 23),
  ('Sucre', 'sugar', 11),
  ('Conserves', 'canned', 31),
  ('Détergents', 'cleaning', 38),
];

List<Category> fakeCategories() => [
  for (final (index, (name, icon, count)) in _aisles.indexed)
    Category(
      id: 'c$index',
      name: name,
      slug: name,
      icon: icon,
      productCount: count,
    ),
];

List<ProductSummary> fakeProducts() => [
  for (var i = 0; i < 6; i++)
    ProductSummary(
      id: 'p$i',
      name: 'Produit $i',
      slug: 'p$i',
      unit: 'sac',
      inStock: true,
      minOrderQuantity: 1,
      price: 100 + i.toDouble(),
    ),
];

class _FakeCatalogue extends CatalogueRepository {
  _FakeCatalogue() : super(ApiClient(tokens: TokenStore()));

  @override
  Future<List<Category>> categories() async => fakeCategories();

  @override
  Future<Paged<ProductSummary>> products({
    String? categoryId,
    String? query,
    ProductSort sort = ProductSort.newest,
    double? minPrice,
    double? maxPrice,
    bool inStockOnly = false,
    int page = 0,
    int size = 20,
  }) async => Paged(
    items: fakeProducts(),
    page: 0,
    totalElements: fakeProducts().length,
    last: true,
  );
}

const _basket = Cart(
  items: [
    CartItem(
      productId: 'p0',
      name: 'Produit 0',
      unit: 'sac',
      quantity: 20,
      effectiveUnitPrice: 109,
      lineTotal: 2180,
      availableStock: 90,
      priceChanged: false,
      stockIssue: false,
    ),
    CartItem(
      productId: 'p1',
      name: 'Produit 1',
      unit: 'bidon',
      quantity: 6,
      effectiveUnitPrice: 126.5,
      lineTotal: 759,
      availableStock: 40,
      priceChanged: false,
      stockIssue: false,
    ),
  ],
  subtotal: 2939,
  discountTotal: 0,
  deliveryFee: 0,
  total: 2939,
);

class _FixedCart extends CartNotifier {
  _FixedCart(this._cart);

  final Cart _cart;

  @override
  Future<Cart> build() async => _cart;
}

class _FixedSession extends SessionNotifier {
  @override
  Session build() => Session.of(
    SignedInUser.fromJson(const {
      'id': 'u1',
      'email': 'a@b.c',
      'fullName': 'Mehdi',
      'role': 'CUSTOMER',
      'clientTypeName': 'Épicier',
    }),
  );
}

Future<void> pumpApp(
  WidgetTester tester,
  Widget home, {
  Cart cart = _basket,
}) async {
  // google_fonts reports a failure for every face it cannot fetch, and there is no network
  // here; the layout is what these tests are about.
  final reportError = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.toString().contains('google_fonts')) return;
    reportError?.call(details);
  };
  addTearDown(() => FlutterError.onError = reportError);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        catalogueRepositoryProvider.overrideWithValue(_FakeCatalogue()),
        categoriesProvider.overrideWith((ref) async => fakeCategories()),
        cartProvider.overrideWith(() => _FixedCart(cart)),
        sessionProvider.overrideWith(_FixedSession.new),
        shopLanguagesProvider.overrideWith((ref) => ShopLanguages.shipped),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Locale('fr')),
        locale: const Locale('fr'),
        supportedLocales: supportedLanguages,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    ),
  );
  // The categories, then the first aisle's products.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}
