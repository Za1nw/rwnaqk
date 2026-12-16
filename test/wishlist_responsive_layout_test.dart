import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/wishlist/models/wishlist_state.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/wishlist_tab_animated_body.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sampleItems = [
    HomeProductItem(
      id: '1',
      title: 'عطر عود فاخر',
      price: 25000,
      imageUrl: '',
      brand: 'رونقك',
    ),
    HomeProductItem(
      id: '2',
      title: 'حقيبة جلد كلاسيكية فاخرة بتصميم عصري واسع ومميز للاستخدام اليومي',
      price: 42000,
      discountPercent: 15,
      imageUrl: '',
      brand: 'رونقك',
    ),
    HomeProductItem(
      id: '3',
      title: 'ساعة يد ذهبية',
      price: 68000,
      imageUrl: '',
      brand: 'رونقك',
    ),
  ];

  testWidgets('WishlistTabAnimatedBody uses ListView on phone (390px)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wishlistProvider.overrideWith(
            () => _StubWishlistNotifier(
              const WishlistState(items: sampleItems, hasLoaded: true),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: WishlistTabAnimatedBody(isWishlist: true)),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('wishlist_list')), findsOneWidget);
    expect(find.byKey(const ValueKey('wishlist_grid')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WishlistTabAnimatedBody uses GridView on tablet (1024px)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          wishlistProvider.overrideWith(
            () => _StubWishlistNotifier(
              const WishlistState(items: sampleItems, hasLoaded: true),
            ),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: WishlistTabAnimatedBody(isWishlist: true)),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('wishlist_grid')), findsOneWidget);
    expect(find.byKey(const ValueKey('wishlist_list')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _StubWishlistNotifier extends WishlistNotifier {
  final WishlistState _initial;
  _StubWishlistNotifier(this._initial);

  @override
  WishlistState build() => _initial;
}
