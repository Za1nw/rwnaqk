import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

void main() {
  group('AppEnv.productDetailsMaxStack', () {
    test('defaults to 5 when omitted or empty', () {
      dotenv.loadFromString(envString: 'APP_NAME=Test');
      expect(AppEnv.productDetailsMaxStack, 5);

      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=');
      expect(AppEnv.productDetailsMaxStack, 5);
    });

    test('parses valid positive integers including 1', () {
      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=1');
      expect(AppEnv.productDetailsMaxStack, 1);

      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK= 8 ');
      expect(AppEnv.productDetailsMaxStack, 8);
    });

    test('falls back to 5 for zero, negative, or non-numeric values', () {
      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=0');
      expect(AppEnv.productDetailsMaxStack, 5);

      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=-3');
      expect(AppEnv.productDetailsMaxStack, 5);

      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=invalid');
      expect(AppEnv.productDetailsMaxStack, 5);
    });
  });

  group('AppNav product details stack limit', () {
    setUp(() {
      AppNav.routeObserver.reset();
    });

    Widget buildTestApp() {
      return MaterialApp(
        navigatorKey: AppNav.navigatorKey,
        navigatorObservers: [AppNav.routeObserver],
        initialRoute: AppRoutes.home,
        onGenerateRoute: (settings) {
          return MaterialPageRoute<dynamic>(
            settings: settings,
            builder: (_) => Scaffold(
              body: Text('${settings.name}:${settings.arguments ?? ''}'),
            ),
          );
        },
      );
    }

    testWidgets('caps product details stack at default 5 and replaces top', (
      tester,
    ) async {
      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=5');
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      for (var i = 1; i <= 5; i++) {
        unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p$i'));
        await tester.pumpAndSettle();
      }

      expect(
        AppNav.routeObserver.productDetailsCountFor(
          AppNav.navigatorKey.currentState,
        ),
        5,
      );
      expect(find.text('${AppRoutes.product}:p5'), findsOneWidget);

      // Opening a 6th product replaces p5 instead of growing the stack.
      unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p6'));
      await tester.pumpAndSettle();

      expect(
        AppNav.routeObserver.productDetailsCountFor(
          AppNav.navigatorKey.currentState,
        ),
        5,
      );
      expect(find.text('${AppRoutes.product}:p6'), findsOneWidget);

      // Back navigation skips replaced p5 and visits p4 -> p3 -> p2 -> p1 -> home.
      for (final expected in ['p4', 'p3', 'p2', 'p1']) {
        AppNav.back();
        await tester.pumpAndSettle();
        expect(find.text('${AppRoutes.product}:$expected'), findsOneWidget);
      }

      AppNav.back();
      await tester.pumpAndSettle();
      expect(find.text('${AppRoutes.home}:'), findsOneWidget);
      expect(
        AppNav.routeObserver.productDetailsCountFor(
          AppNav.navigatorKey.currentState,
        ),
        0,
      );
    });

    testWidgets('respects PRODUCT_DETAILS_MAX_STACK=1', (tester) async {
      dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=1');
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p1'));
      await tester.pumpAndSettle();
      expect(find.text('${AppRoutes.product}:p1'), findsOneWidget);

      unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p2'));
      await tester.pumpAndSettle();
      expect(find.text('${AppRoutes.product}:p2'), findsOneWidget);
      expect(
        AppNav.routeObserver.productDetailsCountFor(
          AppNav.navigatorKey.currentState,
        ),
        1,
      );

      AppNav.back();
      await tester.pumpAndSettle();
      expect(find.text('${AppRoutes.home}:'), findsOneWidget);
    });

    testWidgets(
      'removes oldest product route when at limit behind another route',
      (tester) async {
        dotenv.loadFromString(envString: 'PRODUCT_DETAILS_MAX_STACK=2');
        await tester.pumpWidget(buildTestApp());
        await tester.pumpAndSettle();

        unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p1'));
        await tester.pumpAndSettle();
        unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p2'));
        await tester.pumpAndSettle();
        unawaited(AppNav.toNamed(AppRoutes.reviews, arguments: 'r1'));
        await tester.pumpAndSettle();

        unawaited(AppNav.toNamed(AppRoutes.product, arguments: 'p3'));
        await tester.pumpAndSettle();

        expect(
          AppNav.routeObserver.productDetailsCountFor(
            AppNav.navigatorKey.currentState,
          ),
          2,
        );
        expect(find.text('${AppRoutes.product}:p3'), findsOneWidget);

        AppNav.back();
        await tester.pumpAndSettle();
        expect(find.text('${AppRoutes.reviews}:r1'), findsOneWidget);

        AppNav.back();
        await tester.pumpAndSettle();
        expect(find.text('${AppRoutes.product}:p2'), findsOneWidget);

        // p1 was evicted so backing out of p2 returns directly to home.
        AppNav.back();
        await tester.pumpAndSettle();
        expect(find.text('${AppRoutes.home}:'), findsOneWidget);
      },
    );
  });
}
