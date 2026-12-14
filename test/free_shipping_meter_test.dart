import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/cart/models/cart_quote_state.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/free_shipping_meter.dart';

CartDeliveryOptionModel _option({
  required String code,
  String displayName = 'توصيل',
  required bool isOfferEligible,
  double? threshold,
  String? discountType,
  double? discountValue,
  bool offerApplied = false,
}) {
  return CartDeliveryOptionModel(
    deliveryTypeId: 1,
    logisticId: 1,
    logisticName: 'Carrier',
    code: code,
    displayName: displayName,
    pricingType: 'fixed',
    minDuration: 1,
    maxDuration: 2,
    durationUnit: 'days',
    isOfferEligible: isOfferEligible,
    offerMinGrossSubtotal: threshold,
    offerDiscountType: discountType,
    offerDiscountValue: discountValue,
    offerApplied: offerApplied,
    shippingFeeOriginal: 1000,
    shippingDiscountAmount: 0,
    shippingFeeFinal: 1000,
    currencyCode: 'YER',
    currencySymbol: 'ر.ي',
  );
}

void main() {
  testWidgets(
    'FreeShippingMeter computes remaining amount from netSubtotal (after product discount)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FreeShippingMeter(
              netSubtotal: 14000,
              offerThreshold: 20000,
              isOfferApplied: false,
            ),
          ),
        ),
      );

      expect(
        find.text('أضف بـ ${AppMoneyUtils.riyal(6000)} للحصول على خصم التوصيل'),
        findsOneWidget,
      );
      expect(find.text('70%'), findsOneWidget);
    },
  );

  testWidgets(
    'FreeShippingMeter entices upgrade from unlocked discount tier to higher free_shipping tier',
    (tester) async {
      final options = [
        _option(
          code: 'eco',
          displayName: 'اقتصادي',
          isOfferEligible: true,
          threshold: 10000,
          discountType: 'percentage',
          discountValue: 50,
          offerApplied: true,
        ),
        _option(
          code: 'express',
          displayName: 'توصيل سريع',
          isOfferEligible: true,
          threshold: 20000,
          discountType: 'free_shipping',
          offerApplied: false,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FreeShippingMeter(
              netSubtotal: 14000,
              deliveryOptions: options,
            ),
          ),
        ),
      );

      expect(find.text('✓ تم فتح خصم 50% على التوصيل'), findsOneWidget);
      expect(
        find.text(
          'أضف بـ ${AppMoneyUtils.riyal(6000)} للترقية إلى توصيل مجاني!',
        ),
        findsOneWidget,
      );
      expect(find.text('70%'), findsOneWidget);
    },
  );

  testWidgets(
    'FreeShippingMeter shows unlocked message when all eligible tiers are reached',
    (tester) async {
      final options = [
        _option(
          code: 'eco',
          displayName: 'اقتصادي',
          isOfferEligible: true,
          threshold: 10000,
          discountType: 'percentage',
          discountValue: 50,
          offerApplied: true,
        ),
        _option(
          code: 'express',
          displayName: 'توصيل سريع',
          isOfferEligible: true,
          threshold: 20000,
          discountType: 'free_shipping',
          offerApplied: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FreeShippingMeter(
              netSubtotal: 20000,
              deliveryOptions: options,
            ),
          ),
        ),
      );

      expect(find.text('مبروك! تأهلت للتوصيل المجاني'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
    },
  );

  test(
    'CartQuoteState.lowestOfferThresholdOption picks lowest eligible threshold',
    () {
      final state = CartQuoteState(
        status: CartQuoteStatus.valid,
        quote: CartQuoteModel(
          currency: 'YER',
          currencySymbol: 'ر.ي',
          isServiceable: true,
          items: const [],
          subtotal: 14000,
          productDiscountTotal: 0,
          netSubtotal: 14000,
          couponDiscountTotal: 0,
          shippingFee: 1000,
          grandTotal: 15000,
          deliveryOptions: [
            _option(code: 'no_offer', isOfferEligible: false, threshold: 5000),
            _option(code: 'high', isOfferEligible: true, threshold: 30000),
            _option(code: 'low', isOfferEligible: true, threshold: 15000),
          ],
          shippingOptions: const [],
        ),
      );

      expect(state.lowestOfferThresholdOption?.code, 'low');

      final noOffersState = CartQuoteState(
        status: CartQuoteStatus.valid,
        quote: CartQuoteModel(
          currency: 'YER',
          currencySymbol: 'ر.ي',
          isServiceable: true,
          items: const [],
          subtotal: 14000,
          productDiscountTotal: 0,
          netSubtotal: 14000,
          couponDiscountTotal: 0,
          shippingFee: 1000,
          grandTotal: 15000,
          deliveryOptions: [_option(code: 'no_offer', isOfferEligible: false)],
          shippingOptions: const [],
        ),
      );

      expect(noOffersState.lowestOfferThresholdOption, isNull);
    },
  );

  testWidgets(
    'FreeShippingMeterSkeleton renders loading indicator immediately before quote arrives',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FreeShippingMeterSkeleton())),
      );

      expect(
        find.text('جاري التحقق من عروض التوصيل المتاحة لسلتك...'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    },
  );

  test('CartQuoteState uses cachedDeliveryOptions while loading before quote is valid', () {
    final cached = [
      _option(
        code: 'cached_offer',
        isOfferEligible: true,
        threshold: 18000,
        discountType: 'free_shipping',
      ),
    ];
    final loadingState = CartQuoteState(
      status: CartQuoteStatus.loading,
      cachedDeliveryOptions: cached,
    );

    expect(loadingState.effectiveDeliveryOptions, hasLength(1));
    expect(loadingState.lowestOfferThresholdOption?.code, 'cached_offer');
  });

  testWidgets(
    'FreeShippingMeterSkeleton renders loading indicator immediately before quote arrives',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FreeShippingMeterSkeleton())),
      );

      expect(
        find.text('جاري التحقق من عروض التوصيل المتاحة لسلتك...'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    },
  );

  test('CartQuoteState uses cachedDeliveryOptions while loading before quote is valid', () {
    final cached = [
      _option(
        code: 'cached_offer',
        isOfferEligible: true,
        threshold: 18000,
        discountType: 'free_shipping',
      ),
    ];
    final loadingState = CartQuoteState(
      status: CartQuoteStatus.loading,
      cachedDeliveryOptions: cached,
    );

    expect(loadingState.effectiveDeliveryOptions, hasLength(1));
    expect(loadingState.lowestOfferThresholdOption?.code, 'cached_offer');
  });
}
