import 'dart:convert';

import 'package:image_picker/image_picker.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_receipt_upload_sheet.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/translations/maps/account_translations.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/payment_methods_model.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/repositories/payment_methods_repository.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository_impl.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/views/order_details_view.dart';
import 'package:rwnaqk_frontend/modules/orders/views/order_tracking_view.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_items_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_skeleton.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  @override
  AuthSessionState build() => const AuthSessionState(
    status: AuthSessionStatus.authenticated,
    token: 'test-token',
    sessionGeneration: 1,
  );
}

class _StubPaymentMethodsRepository implements IPaymentMethodsRepository {
  int uploadCallCount = 0;
  String? lastUploadedPath;
  bool shouldThrowOnUpload = false;
  Completer<ReceiptUploadResult>? pendingUpload;

  @override
  Future<PaymentMethodsPayload> fetchPaymentMethods({
    CancelToken? cancelToken,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<ReceiptUploadResult> uploadReceipt({
    required String filePath,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    uploadCallCount++;
    lastUploadedPath = filePath;
    if (shouldThrowOnUpload) {
      throw const NetworkException(message: 'انقطع الاتصال أثناء رفع الإيصال');
    }
    onSendProgress?.call(50, 100);
    if (pendingUpload != null) return pendingUpload!.future;
    return const ReceiptUploadResult(
      uploadId: '01JTESTRECEIPTUPLOADID9999',
      url: 'https://cdn.example.com/receipts/new_receipt.jpg',
      recordId: 77,
    );
  }

  @override
  Future<void> deleteUnconsumedReceipt(String ulid) async {}
}

class _FakeOrdersRepo implements IOrdersRepository {
  _FakeOrdersRepo({
    List<OrderModel>? initialOrders,
    Map<String, OrderDetailsModel>? detailsById,
  }) : _orders = List<OrderModel>.from(initialOrders ?? const []),
       _detailsById = Map<String, OrderDetailsModel>.from(detailsById ?? {});

  final List<OrderModel> _orders;
  final Map<String, OrderDetailsModel> _detailsById;

  int getOrderDetailsCallCount = 0;
  int cancelOrderCallCount = 0;
  int acceptCustomDeliveryCallCount = 0;
  int reuploadReceiptCallCount = 0;
  bool shouldThrowOnAcceptCustomDelivery = false;
  bool shouldThrowOnReuploadReceipt = false;
  bool shouldThrowOnGetDetails = false;
  Completer<OrderDetailsModel>? pendingDetailsCompleter;
  String? lastCancelledOrderId;
  String? lastAcceptedOrderId;
  String? lastReuploadedOrderId;
  String? lastReceiptUploadId;
  String? lastReceiptImageUrl;

  @override
  Future<List<OrderModel>> getOrders() async => List<OrderModel>.from(_orders);

  @override
  Future<OrderModel?> getOrderById(String orderId) async {
    return _orders
        .where((o) => o.id == orderId || o.apiOrderId == orderId)
        .firstOrNull;
  }

  @override
  Future<OrderDetailsModel> getOrderDetails(OrderModel order) async {
    getOrderDetailsCallCount++;
    if (pendingDetailsCompleter != null) {
      return pendingDetailsCompleter!.future;
    }
    if (shouldThrowOnGetDetails) {
      throw Exception('فشل الاتصال بالخادم');
    }
    return _detailsById[order.id] ??
        _detailsById[order.apiOrderId] ??
        order.details ??
        OrderDetailsModel(
          orderId: order.orderId,
          orderGroupId: order.orderGroupId,
          orderCode: order.orderCode,
          deliveryStatus: order.status,
          totalAmount: order.total,
          subtotal: order.total,
          shippingFee: 0,
          discountAmount: 0,
          shippingMethodKey: 'standard',
          paymentMethodKey: order.paymentMethod ?? 'cash_on_delivery',
          deliveryName: order.deliveryName ?? 'عميل',
          deliveryPhone: order.deliveryPhone ?? '777000111',
          addressLine: order.addressLine ?? 'صنعاء',
          items: const [],
        );
  }

  @override
  Future<OrderModel> cancelOrder(String orderId) async {
    cancelOrderCallCount++;
    lastCancelledOrderId = orderId;
    final idx = _orders.indexWhere(
      (o) => o.id == orderId || o.apiOrderId == orderId,
    );
    final base = idx >= 0
        ? _orders[idx]
        : OrderModel(
            id: orderId,
            orderId: int.tryParse(orderId) ?? 101,
            orderCode: 'ORD-101',
            status: 'order_placed',
            itemsCount: 1,
            total: 1000,
            createdAt: DateTime.utc(2026, 12, 1),
          );
    final updated = base.copyWith(
      status: 'cancelled',
      details: base.details == null
          ? null
          : OrderDetailsModel.fromJson({
              ..._sampleLaravelDetailsJson(status: 'cancelled'),
            }),
    );
    if (idx >= 0) _orders[idx] = updated;
    return updated;
  }

  @override
  Future<OrderModel> acceptCustomDelivery(String orderId) async {
    acceptCustomDeliveryCallCount++;
    lastAcceptedOrderId = orderId;
    if (shouldThrowOnAcceptCustomDelivery) {
      throw Exception('انتهت مهلة قبول رسوم التوصيل');
    }
    final idx = _orders.indexWhere(
      (o) => o.id == orderId || o.apiOrderId == orderId,
    );
    final base = idx >= 0
        ? _orders[idx]
        : OrderModel(
            id: orderId,
            orderId: int.tryParse(orderId) ?? 101,
            orderCode: 'ORD-101',
            status: 'pending_coordination',
            itemsCount: 1,
            total: 1500,
            createdAt: DateTime.utc(2026, 12, 1),
          );
    final updatedDetails = OrderDetailsModel.fromJson({
      ..._sampleLaravelDetailsJson(
        status: 'order_placed',
        coordinationStatus: 'accepted',
      ),
      'agreed_custom_shipping_fee': 300,
      'shipping_fee': 300,
      'total_amount': 1500,
    });
    final updated = base.copyWith(
      status: 'order_placed',
      total: 1500,
      details: updatedDetails,
    );
    if (idx >= 0) _orders[idx] = updated;
    _detailsById[updated.id] = updatedDetails;
    return updated;
  }

  @override
  Future<OrderModel> reuploadReceipt(
    String orderId, {
    String? receiptUploadId,
    String? receiptImageUrl,
    Map<String, dynamic>? walletAccount,
  }) async {
    reuploadReceiptCallCount++;
    lastReuploadedOrderId = orderId;
    lastReceiptUploadId = receiptUploadId;
    lastReceiptImageUrl = receiptImageUrl;
    if (shouldThrowOnReuploadReceipt) {
      throw Exception('تم تجاوز الحد الأقصى لمحاولات رفع الإيصال');
    }
    final idx = _orders.indexWhere(
      (o) => o.id == orderId || o.apiOrderId == orderId,
    );
    final base = idx >= 0
        ? _orders[idx]
        : OrderModel(
            id: orderId,
            orderId: int.tryParse(orderId) ?? 101,
            orderCode: 'ORD-101',
            status: 'order_placed',
            itemsCount: 1,
            total: 1000,
            createdAt: DateTime.utc(2026, 12, 1),
          );
    final updatedDetails = OrderDetailsModel.fromJson(
      _sampleLaravelDetailsJson(
        status: base.status,
        receiptStatus: 'pending_review',
        attempts: 2,
      ),
    );
    final updated = base.copyWith(details: updatedDetails);
    if (idx >= 0) _orders[idx] = updated;
    _detailsById[updated.id] = updatedDetails;
    return updated;
  }

  @override
  Future<OrderModel> createOrder(OrderModel order) async => order;

  @override
  Future<OrderModel> submitCheckout({
    required int addressId,
    required List<Map<String, dynamic>> items,
    required String paymentMethod,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
    double? expectedGrandTotal,
    Map<String, dynamic>? walletAccount,
    String? receiptUploadId,
    String? receiptImageUrl,
    String? notes,
    String? idempotencyKey,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> clearLocalCache() async {}
}

Map<String, dynamic> _sampleLaravelDetailsJson({
  String status = 'order_placed',
  String? coordinationStatus,
  double? proposedFee,
  String? receiptStatus,
  String? rejectionReason,
  int attempts = 0,
  int maxAttempts = 3,
}) {
  return {
    'id': 501,
    'order_id': 501,
    'order_group_id': 88,
    'order_code': 'RW-2026-0501',
    'status': status,
    'delivery_status': status,
    'payment_status': 'pending',
    'payment_method': 'wallet',
    'shipping_method': 'custom',
    'logistic_name': 'التوصيل المخصص',
    'delivery_name': 'سارة محمد',
    'delivery_phone': '777123456',
    'address_line': 'صنعاء - شارع حدة',
    'subtotal': 29500,
    'shipping_fee': 500,
    'discount_amount': 0,
    'total_amount': 30000,
    'created_at': '2026-12-01T10:00:00Z',
    'delivery_coordination_status': coordinationStatus,
    'proposed_custom_shipping_fee': proposedFee,
    'price_acceptance_expires_at': '2026-12-02T10:00:00Z',
    'receipt_status': receiptStatus,
    'receipt_rejection_reason': rejectionReason,
    'receipt_submission_attempts': attempts,
    'max_receipt_upload_attempts': maxAttempts,
    'receipt_upload_expires_at': '2026-12-02T12:00:00Z',
    'items': [
      {
        'id': 1,
        'product_id': 10,
        'product_variation_id': 101,
        'product_name': 'بنطال جينز رجالي - XL',
        'quantity': 1,
        'unit_price': 14500,
        'total_price': 14500,
      },
      {
        'id': 2,
        'product_id': 10,
        'product_variation_id': 102,
        'product_name': 'بنطال جينز رجالي - M',
        'quantity': 1,
        'unit_price': 15000,
        'total_price': 15000,
      },
    ],
    'timeline': [
      {
        'id': 1,
        'status_to': 'pending_coordination',
        'note': 'تم استلام طلبك وجارٍ تسعير التوصيل',
        'created_at': '2026-12-01T10:00:00Z',
      },
      {
        'id': 2,
        'status_to': 'order_placed',
        'note': 'تم تأكيد رسوم التوصيل',
        'created_at': '2026-12-01T10:15:00Z',
      },
    ],
  };
}

Widget _wrapWithRouter({
  required Widget child,
  required OrderModel argument,
  required List<dynamic> overrides,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides.cast(),
    child: MaterialApp(
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        settings: RouteSettings(arguments: argument),
        builder: (_) => child,
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'receipt selection requires confirmation and preserves preview after upload failure',
    (tester) async {
      final order = OrderModel.fromJson(
        _sampleLaravelDetailsJson(receiptStatus: 'rejected'),
      );
      final payment = _StubPaymentMethodsRepository()
        ..pendingUpload = Completer<ReceiptUploadResult>();
      await tester.pumpWidget(
        _wrapWithRouter(
          child: Scaffold(
            body: OrderReceiptUploadSheet(
              order: order,
              pickImage: () async => XFile.fromData(
                base64Decode(
                  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
                ),
                path: 'receipt.png',
                name: 'receipt.png',
              ),
            ),
          ),
          argument: order,
          overrides: [
            authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
            ordersRepositoryProvider.overrideWithValue(
              _FakeOrdersRepo(initialOrders: [order]),
            ),
            paymentMethodsRepositoryProvider.overrideWithValue(payment),
          ],
        ),
      );
      await tester.tap(find.text('اختيار صورة الإيصال'));
      await tester.pumpAndSettle();
      expect(find.text('receipt.png'), findsOneWidget);
      expect(payment.uploadCallCount, 0);
      await tester.tap(find.text('موافقة ورفع الإيصال'));
      await tester.pump();
      expect(payment.uploadCallCount, 1);
      expect(find.text('جارٍ رفع الإيصال 50٪'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      payment.pendingUpload!.completeError(
        const NetworkException(message: 'انقطع الاتصال أثناء رفع الإيصال'),
      );
      await tester.pumpAndSettle();
      expect(find.text('انقطع الاتصال أثناء رفع الإيصال'), findsOneWidget);
      expect(find.text('receipt.png'), findsOneWidget);
      expect(find.text('إعادة محاولة الرفع'), findsOneWidget);
      payment.pendingUpload = Completer<ReceiptUploadResult>();
      await tester.tap(find.text('إعادة محاولة الرفع'));
      await tester.pump();
      expect(payment.uploadCallCount, 2);
      payment.pendingUpload!.completeError(
        const NetworkException(message: 'انقطع الاتصال أثناء رفع الإيصال'),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('list card shows receipt rejection without fetching details', (
    tester,
  ) async {
    final order = OrderModel.fromJson({
      'id': 'ORD-1',
      'status': 'order_placed',
      'total': 100,
      'receipt_status': 'rejected',
      'receipt_rejection_reason': 'الصورة غير واضحة',
    });
    expect(order.details, isNull);
    await tester.pumpWidget(
      _wrapWithRouter(
        child: Scaffold(
          body: OrderCard(order: order, onTap: () {}),
        ),
        overrides: [],
        argument: order,
      ),
    );
    expect(find.text('تم رفض إيصال التحويل'), findsOneWidget);
    expect(find.text('سبب الرفض: الصورة غير واضحة'), findsOneWidget);
  });

  testWidgets('tracking shows rejection reason and upload action', (
    tester,
  ) async {
    final order = OrderModel.fromJson(
      _sampleLaravelDetailsJson(
        receiptStatus: 'rejected',
        rejectionReason: 'الصورة غير واضحة',
      ),
    );
    await tester.pumpWidget(
      _wrapWithRouter(
        child: const OrderTrackingScreen(),
        argument: order,
        overrides: [
          authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
          ordersRepositoryProvider.overrideWithValue(
            _FakeOrdersRepo(initialOrders: [order]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('سبب الرفض: الصورة غير واضحة'), findsOneWidget);
    expect(find.text('إعادة رفع الإيصال'), findsOneWidget);
  });

  group('Phase 4 — Task 4.3 Orders Lifecycle Integration', () {
    test('1. AppOrderUtils unifies Laravel 9 statuses, legacy aliases, and canCancel rules', () {
      expect(AppOrderUtils.normalizeStatus('pending'), 'order_placed');
      expect(AppOrderUtils.normalizeStatus('canceled'), 'cancelled');
      expect(
        AppOrderUtils.normalizeStatus('pending_coordination'),
        'pending_coordination',
      );

      for (final cancellable in const [
        'pending_coordination',
        'order_placed',
        'confirmed',
        'processing',
        'pending',
      ]) {
        expect(
          AppOrderUtils.canCancel(cancellable),
          isTrue,
          reason: cancellable,
        );
      }

      for (final nonCancellable in const [
        'packed',
        'shipped',
        'delivered',
        'cancelled',
        'canceled',
        'returned',
      ]) {
        expect(
          AppOrderUtils.canCancel(nonCancellable),
          isFalse,
          reason: nonCancellable,
        );
      }

      expect(
        AppOrderUtils.isStepDone(currentStatus: 'packed', key: 'processing'),
        isTrue,
      );
      expect(
        AppOrderUtils.isStepDone(currentStatus: 'packed', key: 'shipped'),
        isFalse,
      );
      expect(
        AppOrderUtils.statusLabel('pending_coordination'),
        Tk.ordersStatusPendingCoordination,
      );

      for (final status in const [
        'pending_coordination',
        'order_placed',
        'confirmed',
        'processing',
        'packed',
        'shipped',
        'delivered',
        'cancelled',
        'returned',
      ]) {
        final key = AppOrderUtils.statusLabel(status);
        expect(
          enAccountTranslations[key],
          isNotNull,
          reason: 'en missing for $status',
        );
        expect(
          arAccountTranslations[key],
          isNotNull,
          reason: 'ar missing for $status',
        );
        expect(
          enAccountTranslations[key],
          isNot(status),
          reason: 'raw en for $status',
        );
        expect(
          arAccountTranslations[key],
          isNot(status),
          reason: 'raw ar for $status',
        );
      }

      for (final payStatus in const [
        'pending',
        'paid',
        'failed',
        'refunded',
        'awaiting_review',
      ]) {
        final key = AppOrderUtils.paymentStatusLabel(payStatus);
        expect(
          enAccountTranslations[key],
          isNotNull,
          reason: 'en missing for $payStatus',
        );
        expect(
          arAccountTranslations[key],
          isNotNull,
          reason: 'ar missing for $payStatus',
        );
      }
    });

    test('2. OrderModel and OrderDetailsModel parse multi-item orders, timeline, coordination, and receipt fields', () {
      final json = _sampleLaravelDetailsJson(
        status: 'pending_coordination',
        coordinationStatus: 'fee_proposed',
        proposedFee: 750,
        receiptStatus: 'rejected',
        rejectionReason: 'صورة الإيصال غير واضحة',
        attempts: 1,
        maxAttempts: 3,
      );

      final order = OrderModel.fromJson(json);
      final details = order.details!;

      expect(order.orderId, 501);
      expect(order.orderGroupId, 88);
      expect(order.orderCode, 'RW-2026-0501');
      expect(order.apiOrderId, '501');
      expect(details.items.length, 2);
      expect(details.timeline.length, 2);
      expect(details.timeline.first.statusTo, 'pending_coordination');
      expect(details.timeline.last.statusTo, 'order_placed');
      expect(details.isFeeProposed, isTrue);
      expect(details.proposedCustomShippingFee, 750);
      expect(details.isReceiptRejected, isTrue);
      expect(details.receiptRejectionReason, 'صورة الإيصال غير واضحة');
      expect(details.remainingReceiptAttempts, 2);
      expect(details.canUploadOrReuploadReceipt, isTrue);

      final exhausted = OrderDetailsModel.fromJson(
        _sampleLaravelDetailsJson(
          status: 'order_placed',
          receiptStatus: 'rejected',
          attempts: 3,
          maxAttempts: 3,
        ),
      );
      expect(exhausted.remainingReceiptAttempts, 0);
      expect(exhausted.canUploadOrReuploadReceipt, isFalse);
    });

    test('3. OrdersRepositoryImpl calls exact Laravel endpoints and payloads via Dio', () async {
      final api = ApiClient(baseUrl: 'https://api.example.com');
      final recordedRequests = <RequestOptions>[];

      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            recordedRequests.add(options);
            if (options.path.endsWith('/accept-custom-delivery')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'data': _sampleLaravelDetailsJson(
                      status: 'order_placed',
                      coordinationStatus: 'accepted',
                    ),
                  },
                ),
              );
            }
            if (options.path.endsWith('/receipt')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'data': _sampleLaravelDetailsJson(
                      receiptStatus: 'pending_review',
                      attempts: 2,
                    ),
                  },
                ),
              );
            }
            return handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {'data': _sampleLaravelDetailsJson()},
              ),
            );
          },
        ),
      );

      final repo = OrdersRepositoryImpl(apiClient: api);
      final baseOrder = OrderModel.fromJson(_sampleLaravelDetailsJson());

      final details = await repo.getOrderDetails(baseOrder);
      expect(details.orderCode, 'RW-2026-0501');
      expect(recordedRequests.last.method, 'GET');
      expect(recordedRequests.last.path, '/api/v1/customer/orders/501');

      final accepted = await repo.acceptCustomDelivery('501');
      expect(accepted.status, 'order_placed');
      expect(recordedRequests.last.method, 'POST');
      expect(
        recordedRequests.last.path,
        '/api/v1/customer/orders/501/accept-custom-delivery',
      );

      final reuploaded = await repo.reuploadReceipt(
        '501',
        receiptUploadId: '01JTESTRECEIPTUPLOADID9999',
        receiptImageUrl: 'https://cdn.example.com/receipts/new_receipt.jpg',
      );
      expect(reuploaded.details?.receiptStatus, 'pending_review');
      expect(recordedRequests.last.method, 'POST');
      expect(recordedRequests.last.path, '/api/v1/customer/orders/501/receipt');
      expect(recordedRequests.last.data, {
        'receipt_upload_id': '01JTESTRECEIPTUPLOADID9999',
        'receipt_image_url': 'https://cdn.example.com/receipts/new_receipt.jpg',
      });
    });

    test('4. OrdersNotifier chains uploadReceipt into reuploadReceipt and updates state on accept/cancel', () async {
      final initialOrder = OrderModel.fromJson(
        _sampleLaravelDetailsJson(
          status: 'pending_coordination',
          coordinationStatus: 'fee_proposed',
          proposedFee: 500,
          receiptStatus: 'rejected',
          rejectionReason: 'غير واضح',
          attempts: 1,
        ),
      );
      final fakeOrdersRepo = _FakeOrdersRepo(initialOrders: [initialOrder]);
      final stubPaymentRepo = _StubPaymentMethodsRepository();

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
          ordersRepositoryProvider.overrideWithValue(fakeOrdersRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(stubPaymentRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(ordersProvider.notifier).loadOrders();

      final acceptedOk = await container
          .read(ordersProvider.notifier)
          .acceptCustomDelivery(initialOrder);
      expect(acceptedOk, isTrue);
      expect(fakeOrdersRepo.acceptCustomDeliveryCallCount, 1);
      expect(
        container.read(ordersProvider).orders.first.status,
        'order_placed',
      );

      final progress = <int>[];
      var saving = false;
      final reuploadOk = await container
          .read(ordersProvider.notifier)
          .reuploadReceipt(
            initialOrder,
            filePath: '/tmp/receipt.jpg',
            onSendProgress: (sent, total) => progress.add(sent),
            onSaving: () => saving = true,
          );
      expect(progress, [50]);
      expect(saving, isTrue);
      expect(reuploadOk, isTrue);
      expect(stubPaymentRepo.uploadCallCount, 1);
      expect(fakeOrdersRepo.reuploadReceiptCallCount, 1);
      expect(fakeOrdersRepo.lastReceiptUploadId, '01JTESTRECEIPTUPLOADID9999');
      expect(
        container.read(ordersProvider).orders.first.details?.receiptStatus,
        'pending_review',
      );

      final cancelOk = await container
          .read(ordersProvider.notifier)
          .cancelOrder('501');
      expect(cancelOk, isTrue);
      expect(fakeOrdersRepo.cancelOrderCallCount, 1);
      expect(container.read(ordersProvider).orders.first.status, 'cancelled');
    });

    test('4b. OrdersNotifier preserves local state and sets errorMessage when acceptCustomDelivery or reuploadReceipt fails', () async {
      final initialOrder = OrderModel.fromJson(
        _sampleLaravelDetailsJson(
          status: 'pending_coordination',
          coordinationStatus: 'fee_proposed',
          proposedFee: 500,
          receiptStatus: 'rejected',
          rejectionReason: 'صورة غير واضحة',
          attempts: 1,
        ),
      );
      final fakeOrdersRepo = _FakeOrdersRepo(initialOrders: [initialOrder]);
      final stubPaymentRepo = _StubPaymentMethodsRepository();

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
          ordersRepositoryProvider.overrideWithValue(fakeOrdersRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(stubPaymentRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(ordersProvider.notifier).loadOrders();

      // 1) Failure in acceptCustomDelivery must NOT mark order as agreed/order_placed.
      fakeOrdersRepo.shouldThrowOnAcceptCustomDelivery = true;
      final acceptFailed = await container
          .read(ordersProvider.notifier)
          .acceptCustomDelivery(initialOrder);
      expect(acceptFailed, isFalse);
      expect(container.read(ordersProvider).errorMessage, isNotEmpty);
      expect(
        container.read(ordersProvider).orders.first.status,
        'pending_coordination',
      );
      expect(
        container.read(ordersProvider).orders.first.details?.isFeeProposed,
        isTrue,
      );

      // 2) Failure in uploadReceipt must NOT call reuploadReceipt or change receipt status.
      stubPaymentRepo.shouldThrowOnUpload = true;
      final uploadFailed = await container
          .read(ordersProvider.notifier)
          .reuploadReceipt(initialOrder, filePath: '/tmp/receipt_local.jpg');
      expect(uploadFailed, isFalse);
      expect(fakeOrdersRepo.reuploadReceiptCallCount, 0);
      expect(
        container.read(ordersProvider).orders.first.details?.receiptStatus,
        'rejected',
      );

      // 3) Failure in ordersRepository.reuploadReceipt must NOT change receipt status.
      stubPaymentRepo.shouldThrowOnUpload = false;
      fakeOrdersRepo.shouldThrowOnReuploadReceipt = true;
      final linkFailed = await container
          .read(ordersProvider.notifier)
          .reuploadReceipt(initialOrder, filePath: '/tmp/receipt_local.jpg');
      expect(linkFailed, isFalse);
      expect(fakeOrdersRepo.reuploadReceiptCallCount, 1);
      expect(container.read(ordersProvider).errorMessage, isNotEmpty);
      expect(
        container.read(ordersProvider).orders.first.details?.receiptStatus,
        'rejected',
      );
    });

    testWidgets(
      '5. OrderTrackingScreen shows real timeline, hides fake courier, enforces cancel visibility, and cancels order',
      (tester) async {
        final orderPlaced = OrderModel.fromJson(
          _sampleLaravelDetailsJson(status: 'order_placed'),
        );
        final fakeOrdersRepo = _FakeOrdersRepo(initialOrders: [orderPlaced]);

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderTrackingScreen(),
            argument: orderPlaced,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(fakeOrdersRepo),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(
          fakeOrdersRepo.getOrderDetailsCallCount,
          greaterThanOrEqualTo(1),
        );
        expect(find.text('وليد الصبري'), findsNothing);
        // Internal admin timeline notes & raw status keys must be hidden from customers.
        expect(find.text('تم تأكيد رسوم التوصيل'), findsNothing);
        expect(find.text('order_placed'), findsNothing);
        expect(find.text('مشاركة التتبع 🔗'), findsNothing);
        // Customer-facing 4 stages must be visible in OrderTimeline.
        expect(find.text('تم استلام الطلب'), findsOneWidget);
        expect(find.text('تجهيز الطلب'), findsWidgets);
        expect(find.text('في الطريق'), findsWidgets);
        expect(find.text('تم التسليم'), findsWidgets);

        final cancelBtn = find.text(Tk.ordersActionCancel.tr);
        await tester.scrollUntilVisible(
          cancelBtn,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(cancelBtn, findsOneWidget);

        await tester.tap(cancelBtn);
        await tester.pumpAndSettle();

        expect(fakeOrdersRepo.cancelOrderCallCount, 1);
        expect(fakeOrdersRepo.lastCancelledOrderId, '501');

        // Packed order must hide cancel button.
        final packedOrder = OrderModel.fromJson(
          _sampleLaravelDetailsJson(status: 'packed'),
        );
        final packedRepo = _FakeOrdersRepo(initialOrders: [packedOrder]);

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderTrackingScreen(),
            argument: packedOrder,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(packedRepo),
            ],
          ),
        );
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(find.text(Tk.ordersActionCancel.tr), findsNothing);
      },
    );

    testWidgets(
      '6. OrderDetailsScreen renders custom delivery fee card and receipt rejection card with attempt limits',
      (tester) async {
        final orderWithActions = OrderModel.fromJson(
          _sampleLaravelDetailsJson(
            status: 'pending_coordination',
            coordinationStatus: 'fee_proposed',
            proposedFee: 750,
            receiptStatus: 'rejected',
            rejectionReason: 'الصورة مقصوصة',
            attempts: 1,
            maxAttempts: 3,
          ),
        );
        final fakeRepo = _FakeOrdersRepo(initialOrders: [orderWithActions]);

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderDetailsScreen(),
            argument: orderWithActions,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(fakeRepo),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('رسوم التوصيل الخاص المقترحة'), findsOneWidget);
        expect(find.text('الموافقة على الرسوم'), findsOneWidget);
        expect(find.text('تم رفض إيصال التحويل'), findsOneWidget);
        expect(find.text('سبب الرفض: الصورة مقصوصة'), findsOneWidget);
        expect(find.text('المحاولات المتبقية: 2 من 3'), findsOneWidget);
        expect(find.text('إعادة رفع الإيصال'), findsOneWidget);

        await tester.ensureVisible(find.text('الموافقة على الرسوم'));
        await tester.tap(find.text('الموافقة على الرسوم'));
        await tester.pumpAndSettle();

        expect(fakeRepo.acceptCustomDeliveryCallCount, 1);
        expect(fakeRepo.lastAcceptedOrderId, '501');

        // Exhausted attempts hides upload button and displays limit message.
        final exhaustedOrder = OrderModel.fromJson(
          _sampleLaravelDetailsJson(
            status: 'order_placed',
            receiptStatus: 'rejected',
            rejectionReason: 'محاولة ثالثة مرفوضة',
            attempts: 3,
            maxAttempts: 3,
          ),
        );
        final exhaustedRepo = _FakeOrdersRepo(initialOrders: [exhaustedOrder]);

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderDetailsScreen(),
            argument: exhaustedOrder,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(exhaustedRepo),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('إعادة رفع الإيصال'), findsNothing);
        expect(
          find.text('تم بلوغ الحد الأقصى لمحاولات رفع الإيصال.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '7. OrderDetailsItem and OrderDetailsItemsCard render image, selected attributes, and before/after discount prices',
      (tester) async {
        final item = OrderDetailsItem.fromJson({
          'id': '11',
          'product_id': 99,
          'title': 'فستان سهرة فاخر',
          'subtitle': 'SKU-99',
          'image_url': 'https://cdn.example.com/products/dress.jpg',
          'attributes': [
            {'name': 'اللون', 'value': 'عنابي'},
            {'name': 'المقاس', 'value': 'M'},
          ],
          'quantity': 2,
          'original_unit_price': 1500.0,
          'unit_price': 1200.0,
          'total_price': 2400.0,
        });

        expect(item.imageUrl, 'https://cdn.example.com/products/dress.jpg');
        expect(item.attributes.length, 2);
        expect(item.hasDiscount, isTrue);
        expect(item.effectiveOriginalUnitPrice, 1500.0);
        expect(item.effectiveOriginalLineTotal, 3000.0);

        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: OrderDetailsItemsCard(items: [item]),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(AppNetworkImage), findsOneWidget);
        expect(find.text('فستان سهرة فاخر'), findsOneWidget);
        expect(find.text('اللون: عنابي'), findsOneWidget);
        expect(find.text('المقاس: M'), findsOneWidget);
        expect(find.text('SKU-99'), findsNothing);
        expect(find.textContaining('1,500'), findsWidgets);
        expect(find.textContaining('1,200'), findsWidgets);
        expect(find.textContaining('3,000'), findsWidgets);
        expect(find.textContaining('2,400'), findsWidgets);
      },
    );

    testWidgets(
      '8. OrderDetailsScreen shows skeleton while loading, error/retry on failure, and never shows mock fallback data',
      (tester) async {
        final summaryOnlyOrder = OrderModel(
          id: 'ORD-777',
          orderId: 777,
          orderCode: 'ORD-777',
          createdAt: DateTime(2026, 12, 12),
          total: 2500,
          itemsCount: 1,
          status: 'order_placed',
        );

        final completer = Completer<OrderDetailsModel>();
        final fakeRepo = _FakeOrdersRepo(initialOrders: [summaryOnlyOrder])
          ..pendingDetailsCompleter = completer;

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderDetailsScreen(),
            argument: summaryOnlyOrder,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(fakeRepo),
            ],
          ),
        );
        await tester.pump();

        // While loading, skeleton must show and mock fallback title must never appear.
        expect(find.byType(OrderDetailsSkeleton), findsOneWidget);
        expect(find.text('طلب رقم ORD-777'), findsNothing);

        // Complete with error -> must show error/retry state, not mock fallback.
        fakeRepo.pendingDetailsCompleter = null;
        fakeRepo.shouldThrowOnGetDetails = true;
        completer.completeError(Exception('Network down'));
        await tester.pumpAndSettle();

        expect(find.byType(OrderDetailsSkeleton), findsNothing);
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('تعذر تحميل تفاصيل الطلب'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        expect(find.text('طلب رقم ORD-777'), findsNothing);

        // Tap retry with success -> must render real details.
        fakeRepo.shouldThrowOnGetDetails = false;
        fakeRepo._detailsById['ORD-777'] = OrderDetailsModel.fromJson(
          _sampleLaravelDetailsJson(),
        );
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsNothing);
        expect(find.text('بنطال جينز رجالي - XL'), findsOneWidget);
      },
    );

    testWidgets(
      '9. OrderTrackingScreen shows skeleton while loading and error/retry on failure',
      (tester) async {
        final summaryOnlyOrder = OrderModel(
          id: 'ORD-888',
          orderId: 888,
          orderCode: 'ORD-888',
          createdAt: DateTime(2026, 12, 12),
          total: 1800,
          itemsCount: 1,
          status: 'order_placed',
        );

        final completer = Completer<OrderDetailsModel>();
        final fakeRepo = _FakeOrdersRepo(initialOrders: [summaryOnlyOrder])
          ..pendingDetailsCompleter = completer;

        await tester.pumpWidget(
          _wrapWithRouter(
            child: const OrderTrackingScreen(),
            argument: summaryOnlyOrder,
            overrides: [
              authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
              ordersRepositoryProvider.overrideWithValue(fakeRepo),
            ],
          ),
        );
        await tester.pump();

        expect(find.byType(OrderTrackingSkeleton), findsOneWidget);
        expect(find.text('مسار الشحنة المباشر'), findsNothing);

        fakeRepo.pendingDetailsCompleter = null;
        fakeRepo.shouldThrowOnGetDetails = true;
        completer.completeError(Exception('Network down'));
        await tester.pumpAndSettle();

        expect(find.byType(OrderTrackingSkeleton), findsNothing);
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('تعذر تحميل بيانات تتبع الطلب'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);

        fakeRepo.shouldThrowOnGetDetails = false;
        fakeRepo._detailsById['ORD-888'] = OrderDetailsModel.fromJson(
          _sampleLaravelDetailsJson(),
        );
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorState), findsNothing);
        expect(find.text('مسار الشحنة المباشر'), findsOneWidget);
        expect(find.text('تم استلام الطلب'), findsOneWidget);
      },
    );
  });
}
