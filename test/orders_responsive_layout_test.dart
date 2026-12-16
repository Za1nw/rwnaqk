import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/views/order_details_view.dart';
import 'package:rwnaqk_frontend/modules/orders/views/order_tracking_view.dart';
import 'package:rwnaqk_frontend/modules/orders/views/orders_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleDetails = OrderDetailsModel(
    items: const [
      OrderDetailsItem(
        productId: '1',
        title: 'ساعة يد ذهبية كلاسيكية',
        subtitle: 'ساعات نسائية',
        quantity: 1,
        unitPrice: 32000,
      ),
    ],
    subtotal: 32000,
    shippingFee: 1500,
    shippingMethodKey: 'توصيل سريع',
    paymentMethodKey: 'الدفع عند الاستلام',
    deliveryName: 'سارة أحمد',
    deliveryPhone: '777123456',
    addressLine: 'صنعاء - شارع حدة',
  );

  final sampleOrders = [
    OrderModel(
      id: 'ORD-1001',
      orderId: 1001,
      createdAt: DateTime(2026, 12, 10),
      total: 33500,
      itemsCount: 1,
      status: 'processing',
      addressLine: 'صنعاء - شارع حدة',
      deliveryName: 'سارة أحمد',
      deliveryPhone: '777123456',
      details: sampleDetails,
    ),
    OrderModel(
      id: 'ORD-1002',
      orderId: 1002,
      createdAt: DateTime(2026, 12, 12),
      total: 45000,
      itemsCount: 2,
      status: 'delivered',
      addressLine: 'عدن - المنصورة',
      deliveryName: 'ريم علي',
      deliveryPhone: '777654321',
      details: sampleDetails,
    ),
  ];

  testWidgets('OrdersScreen uses multi-column rows on tablet (1024px)', (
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
        overrides: [
          authSessionProvider.overrideWith(
            () => _StubAuthSessionNotifier(
              const AuthSessionState(
                status: AuthSessionStatus.authenticated,
                token: 'test-token',
              ),
            ),
          ),
          ordersProvider.overrideWith(
            () => _StubOrdersNotifier(
              OrdersState(orders: sampleOrders, status: OrdersStatus.loaded),
            ),
          ),
        ],
        child: const MaterialApp(home: OrdersScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('orders_grid_rows')), findsOneWidget);
    expect(find.byKey(const ValueKey('orders_list')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OrderDetailsScreen uses 2-column layout on tablet (1024px)', (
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
          ordersProvider.overrideWith(
            () => _StubOrdersNotifier(
              OrdersState(orders: sampleOrders, status: OrdersStatus.loaded),
            ),
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: RouteSettings(arguments: sampleOrders.first),
            builder: (_) => const OrderDetailsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('order_details_wide_layout')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('OrderTrackingScreen uses 2-column layout on tablet (1024px)', (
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
          ordersProvider.overrideWith(
            () => _StubOrdersNotifier(
              OrdersState(orders: sampleOrders, status: OrdersStatus.loaded),
            ),
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: RouteSettings(arguments: sampleOrders.first),
            builder: (_) => const OrderTrackingScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('order_tracking_wide_layout')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _StubAuthSessionNotifier extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _StubAuthSessionNotifier(this._initial);

  @override
  AuthSessionState build() => _initial;
}

class _StubOrdersNotifier extends OrdersNotifier {
  final OrdersState _initial;
  _StubOrdersNotifier(this._initial);

  @override
  OrdersState build() => _initial;

  @override
  Future<void> loadOrders({bool refresh = false}) async {}

  @override
  Future<OrderDetailsModel?> loadOrderDetails(OrderModel order) async =>
      order.details;
}
