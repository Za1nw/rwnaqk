import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/product_details_header_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildCard() {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: ProductDetailsHeaderCard(
                  images: const [],
                  title: 'ساعة نسائية ذهبية فاخرة',
                  shortDescription: 'تصميم عصري أنيق يناسب جميع المناسبات',
                  description: 'وصف تفصيلي للمنتج مع خامات عالية الجودة.',
                  brand: 'Cartier',
                  priceText: '32,300 ر.ي',
                  oldPriceText: '38,000 ر.ي',
                  discountText: '-15%',
                  rating: 4.8,
                  reviewsCount: 12,
                  infoText: 'متوفر في المخزون',
                  quantity: 1,
                  totalPriceText: '32,300 ر.ي',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
    'ProductDetailsHeaderCard switches to split 2-column layout on tablet and 1-column on phone without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildCard());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('product_details_split_header')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('product_details_split_header')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
