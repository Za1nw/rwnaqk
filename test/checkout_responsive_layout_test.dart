import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/checkout/views/order_success_view.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleOrder = OrderModel(
    id: 'ORD-202601',
    orderId: 202601,
    createdAt: DateTime(2026, 12, 16),
    total: 52500,
    itemsCount: 2,
    status: 'order_placed',
    addressLine: 'صنعاء - شارع حدة',
    deliveryName: 'سارة أحمد',
    deliveryPhone: '777123456',
    details: const OrderDetailsModel(
      items: [],
      subtotal: 51000,
      shippingFee: 1500,
      shippingMethodKey: 'توصيل سريع',
      paymentMethodKey: 'cash_on_delivery',
      deliveryName: 'سارة أحمد',
      deliveryPhone: '777123456',
      addressLine: 'صنعاء - شارع حدة',
    ),
  );

  testWidgets(
    'OrderSuccessScreen constrains width and stacks cards on tablet (1024px)',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: RouteSettings(arguments: sampleOrder),
            builder: (_) => const OrderSuccessScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('order_success_wide_actions')),
        findsOneWidget,
      );
      expect(find.text('ORD-202601'), findsOneWidget);
      expect(find.text('الدفع عند الاستلام'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('OrderSuccessScreen uses stacked layout on phone (390px)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(arguments: sampleOrder),
          builder: (_) => const OrderSuccessScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('order_success_wide_layout')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('order_success_wide_actions')),
      findsNothing,
    );
    expect(find.text('ORD-202601'), findsOneWidget);
    expect(find.text('الدفع عند الاستلام'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
