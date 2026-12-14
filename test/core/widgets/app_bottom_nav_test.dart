import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_bottom_nav.dart';

void main() {
  testWidgets('renders all 5 tabs and triggers onChanged when tapped', (
    tester,
  ) async {
    int? tappedIndex;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(
            currentIndex: 0,
            onChanged: (index) => tappedIndex = index,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(Tk.navHome.tr), findsOneWidget);
    expect(find.text(Tk.navWishlist.tr), findsOneWidget);
    expect(find.text(Tk.navOrders.tr), findsOneWidget);
    expect(find.text(Tk.cartTitle.tr), findsOneWidget);
    expect(find.text(Tk.navAccount.tr), findsOneWidget);

    await tester.tap(find.text(Tk.navOrders.tr));
    await tester.pumpAndSettle();
    expect(tappedIndex, 2);

    // Tapping the already-selected tab should not trigger onChanged.
    tappedIndex = null;
    await tester.tap(find.text(Tk.navHome.tr));
    await tester.pumpAndSettle();
    expect(tappedIndex, isNull);
  });

  testWidgets('renders without overflow under 1.8x text scaling', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 1,
              wishlistBadgeCount: 3,
              cartBadgeCount: 12,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(Tk.navWishlist.tr), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('exposes selected state and badge count in semantics', (
    tester,
  ) async {
    final semanticsHandle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AppBottomNav(
              currentIndex: 3,
              wishlistBadgeCount: 2,
              cartBadgeCount: 5,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final homeSemantics = tester.getSemantics(
        find.bySemanticsLabel(Tk.navHome.tr),
      );
      expect(homeSemantics.flagsCollection.isSelected, Tristate.isFalse);
      expect(homeSemantics.flagsCollection.isButton, isTrue);

      final wishlistSemantics = tester.getSemantics(
        find.bySemanticsLabel('${Tk.navWishlist.tr} (2)'),
      );
      expect(wishlistSemantics.flagsCollection.isSelected, Tristate.isFalse);
      expect(wishlistSemantics.flagsCollection.isButton, isTrue);

      final cartSemantics = tester.getSemantics(
        find.bySemanticsLabel('${Tk.cartTitle.tr} (5)'),
      );
      expect(cartSemantics.flagsCollection.isSelected, Tristate.isTrue);
      expect(cartSemantics.flagsCollection.isButton, isTrue);
    } finally {
      semanticsHandle.dispose();
    }
  });
}
