import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/free_shipping_meter.dart';

CartDeliveryOptionModel _makeOption({
  required int id,
  required String name,
  required double threshold,
  required String discountType,
  double? discountValue,
  bool offerApplied = false,
}) {
  return CartDeliveryOptionModel(
    deliveryTypeId: id,
    logisticId: id,
    logisticName: name,
    code: 'code_$id',
    displayName: name,
    pricingType: 'flat',
    minDuration: 30,
    maxDuration: 60,
    durationUnit: 'minutes',
    isOfferEligible: true,
    offerMinGrossSubtotal: threshold,
    offerDiscountType: discountType,
    offerDiscountValue: discountValue,
    offerApplied: offerApplied,
    shippingFeeOriginal: 1500,
    shippingDiscountAmount: 0,
    shippingFeeFinal: 1500,
    currencyCode: 'YER',
    currencySymbol: 'ر.ي',
  );
}

void main() {
  Widget wrapWithApp(Widget child) {
    return MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }

  testWidgets(
    'compact card hides chip wrap and opens bottom sheet with all tiers',
    (tester) async {
      final options = [
        _makeOption(
          id: 1,
          name: 'توصيل اقتصادي',
          threshold: 5000,
          discountType: 'flat',
          discountValue: 500,
          offerApplied: true,
        ),
        _makeOption(
          id: 2,
          name: 'توصيل عادي',
          threshold: 10000,
          discountType: 'percentage',
          discountValue: 50,
        ),
        _makeOption(
          id: 3,
          name: 'توصيل سريع',
          threshold: 15000,
          discountType: 'percentage',
          discountValue: 75,
        ),
        _makeOption(
          id: 4,
          name: 'توصيل VIP',
          threshold: 20000,
          discountType: 'free_shipping',
        ),
        _makeOption(
          id: 5,
          name: 'مندوب خاص',
          threshold: 25000,
          discountType: 'free_shipping',
        ),
        _makeOption(
          id: 6,
          name: 'شحن مبرد',
          threshold: 30000,
          discountType: 'free_shipping',
        ),
      ];

      await tester.pumpWidget(
        wrapWithApp(
          FreeShippingMeter(
            netSubtotal: 7500,
            offerThreshold: 5000,
            deliveryOptions: options,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Wrap), findsNothing);
      expect(find.text('عرض العروض (6)'), findsOneWidget);
      expect(find.text('تم فتح 1 من 6 عروض توصيل'), findsOneWidget);

      await tester.tap(find.text('عرض العروض (6)'));
      await tester.pumpAndSettle();

      expect(find.text('عروض خصم التوصيل'), findsOneWidget);
      expect(find.text('توصيل اقتصادي'), findsOneWidget);
      expect(find.text('مفتوح'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('شحن مبرد'),
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('شحن مبرد'), findsOneWidget);
    },
  );

  testWidgets(
    'all unlocked state shows congratulations without offers button for single tier',
    (tester) async {
      final options = [
        _makeOption(
          id: 1,
          name: 'توصيل مجاني',
          threshold: 10000,
          discountType: 'free_shipping',
          offerApplied: true,
        ),
      ];

      await tester.pumpWidget(
        wrapWithApp(
          FreeShippingMeter(
            netSubtotal: 12000,
            offerThreshold: 10000,
            deliveryOptions: options,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مبروك، تأهلت للتوصيل المجاني'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.textContaining('عرض العروض'), findsNothing);
    },
  );

  testWidgets('skeleton renders loading state', (tester) async {
    await tester.pumpWidget(wrapWithApp(const FreeShippingMeterSkeleton()));
    expect(
      find.text('جاري التحقق من عروض التوصيل المتاحة لسلتك...'),
      findsOneWidget,
    );
  });
}
