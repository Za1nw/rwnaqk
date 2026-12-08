import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/flash_sale_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/flash_sale_view.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FlashSaleScreen UI & Timer Removal Tests', () {
    testWidgets('Renders top bar and banner without any timer or alarm clock', (
      tester,
    ) async {
      final fakeItems = [
        const HomeProductItem(
          id: '1',
          title: 'فستان مخفض',
          imageUrl: '',
          price: 200,
          discountPercent: 30,
          brand: 'رونق',
          images: [],
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            flashSaleProvider.overrideWith(
              () => _TestFlashSaleNotifier(
                FlashSaleState(products: fakeItems, isLoading: false),
              ),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FlashSaleScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // 1. تأكيد إزالة المؤقت وعدم وجود أيقونة منبه أو صناديق عد تنازلي
      expect(find.byIcon(Icons.alarm), findsNothing);
      expect(find.text('00'), findsNothing);

      // 2. التحقق من وجود زر الرجوع في الشريط العلوي
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is AppActionIconButton &&
              (w.icon == Icons.arrow_back_rounded ||
                  w.icon == Icons.arrow_forward_rounded),
        ),
        findsOneWidget,
      );

      // 3. التحقق من ظهور البانر الترويجي الفاخر
      expect(find.text(Tk.flashSaleTitle.tr), findsOneWidget);
      expect(find.text(Tk.flashSaleSubtitle.tr), findsOneWidget);

      // 4. التحقق من ظهور شريط نسب الخصم
      expect(find.text('خصم 30%+'), findsOneWidget);
    });

    testWidgets('Shows empty state when no products match with reset button', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            flashSaleProvider.overrideWith(
              () => _TestFlashSaleNotifier(
                const FlashSaleState(
                  products: [],
                  isLoading: false,
                  selectedDiscount: 50,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: FlashSaleScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // تأكيد ظهور الحالة الفارغة وخيار إعادة التعيين
      expect(find.byIcon(Icons.local_offer_outlined), findsOneWidget);
      expect(find.byIcon(Icons.restart_alt_rounded), findsOneWidget);
    });

    test(
      'FlashSaleService filterByDiscount excludes items without any discount',
      () {
        final service = FlashSaleService();
        final items = [
          const HomeProductItem(
            id: '1',
            title: 'منتج عليه خصم 20%',
            imageUrl: '',
            price: 100,
            discountPercent: 20,
          ),
          const HomeProductItem(
            id: '2',
            title: 'منتج بدون خصم',
            imageUrl: '',
            price: 150,
            discountPercent: null,
          ),
          const HomeProductItem(
            id: '3',
            title: 'منتج خصمه صفر',
            imageUrl: '',
            price: 200,
            discountPercent: 0,
          ),
        ];

        // كل التخفيضات (selectedDiscount == 0) يجب ألا تعيد سوى المنتجات التي عليها خصم فعلي
        final allDiscounts = service.filterByDiscount(items, 0);
        expect(allDiscounts.length, equals(1));
        expect(allDiscounts.first.id, equals('1'));

        // عند اختيار 20%
        final twentyPercent = service.filterByDiscount(items, 20);
        expect(twentyPercent.length, equals(1));
        expect(twentyPercent.first.id, equals('1'));

        // عند اختيار 30%
        final thirtyPercent = service.filterByDiscount(items, 30);
        expect(thirtyPercent, isEmpty);
      },
    );

    test(
      'FlashSaleService filterByDiscount excludes items without any discount',
      () {
        final service = FlashSaleService();
        final items = [
          const HomeProductItem(
            id: '1',
            title: 'منتج عليه خصم 20%',
            imageUrl: '',
            price: 100,
            discountPercent: 20,
          ),
          const HomeProductItem(
            id: '2',
            title: 'منتج بدون خصم',
            imageUrl: '',
            price: 150,
            discountPercent: null,
          ),
          const HomeProductItem(
            id: '3',
            title: 'منتج خصمه صفر',
            imageUrl: '',
            price: 200,
            discountPercent: 0,
          ),
        ];

        // كل التخفيضات (selectedDiscount == 0) يجب ألا تعيد سوى المنتجات التي عليها خصم فعلي
        final allDiscounts = service.filterByDiscount(items, 0);
        expect(allDiscounts.length, equals(1));
        expect(allDiscounts.first.id, equals('1'));

        // عند اختيار 20%
        final twentyPercent = service.filterByDiscount(items, 20);
        expect(twentyPercent.length, equals(1));
        expect(twentyPercent.first.id, equals('1'));

        // عند اختيار 30%
        final thirtyPercent = service.filterByDiscount(items, 30);
        expect(thirtyPercent, isEmpty);
      },
    );
  });
}

class _TestFlashSaleNotifier extends FlashSaleNotifier {
  final FlashSaleState _initial;

  _TestFlashSaleNotifier(this._initial);

  @override
  FlashSaleState build() => _initial;

  @override
  Future<void> refresh({bool forceRefresh = false}) async {}
}
