import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/modules/cart/data/repositories/cart_repository.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/repositories/payment_methods_repository.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/orders/controllers/orders_service.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository_impl.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  @override
  AuthSessionState build() => const AuthSessionState(
        status: AuthSessionStatus.authenticated,
        token: 'phase5-token',
        sessionGeneration: 1,
      );
}

Map<String, dynamic> _laravelCartQuotePayload() => {
      'status': 'success',
      'data': {
        'subtotal': 14500,
        'gross_subtotal': 16500,
        'discount': 2000,
        'shipping_fee': 500,
        'grand_total': 15000,
        'free_shipping_threshold': 20000,
        'delivery_coverage_type': 'standard',
        'is_serviceable': true,
        'selected_delivery_type': {
          'delivery_type_id': 1,
          'code': 'standard',
          'name': 'توصيل قياسي',
          'shipping_fee_final': 500,
        },
        'delivery_options': [
          {
            'delivery_type_id': 1,
            'code': 'standard',
            'name': 'توصيل قياسي',
            'shipping_fee_final': 500,
          },
        ],
        'payment_policy': {
          'cash_on_delivery_allowed': false,
          'reason_code': 'first_time_customer_cod_disabled',
          'message': 'الدفع عند الاستلام غير متاح للطلبات الأولى.',
        },
      },
    };

Map<String, dynamic> _laravelPaymentMethodsPayload() => {
      'status': 'success',
      'data': {
        'methods': [
          {
            'code': 'cash_on_delivery',
            'type': 'cod',
            'label': 'الدفع عند الاستلام',
            'is_manual': false,
            'is_enabled': false,
            'disabled_reason': 'الدفع عند الاستلام غير متاح للطلبات الأولى.',
            'reason_code': 'first_time_customer_cod_disabled',
          },
          {
            'code': 'wallet',
            'type': 'manual_wallet',
            'label': 'التحويل عبر المحافظ الإلكترونية',
            'is_manual': true,
            'is_enabled': true,
          },
        ],
        'wallet_accounts': [
          {
            'id': 1,
            'code': 'jib',
            'company_name': 'جيب',
            'receiver_name': 'متجر رونقك',
            'account_number': '777001122',
            'instructions': 'يرجى إرسال رقم المرجع',
          },
        ],
      },
    };

Map<String, dynamic> _laravelOrderDetailsPayload({
  String status = 'pending_coordination',
  String coordinationStatus = 'price_proposed',
  double? proposedFee = 1500,
  String receiptStatus = 'awaiting_upload',
  String? rejectionReason,
  int attempts = 0,
}) =>
    {
      'status': 'success',
      'data': {
        'id': 901,
        'order_id': 901,
        'order_group_id': 45,
        'order_code': 'RW-2026-0901',
        'status': status,
        'delivery_status': status,
        'payment_status': 'unpaid',
        'payment_method': 'wallet',
        'shipping_method': 'custom',
        'logistic_name': 'التوصيل المخصص',
        'delivery_name': 'عميل حقيقي',
        'delivery_phone': '777112233',
        'address_line': 'صنعاء - شارع تعز',
        'subtotal': 14500,
        'shipping_fee': proposedFee ?? 0,
        'discount_amount': 0,
        'total_amount': 14500 + (proposedFee ?? 0),
        'created_at': '2026-12-03T01:00:00Z',
        'delivery_coordination_status': coordinationStatus,
        'proposed_custom_shipping_fee': proposedFee,
        'price_acceptance_expires_at': '2026-12-04T01:00:00Z',
        'receipt_status': receiptStatus,
        'receipt_rejection_reason': rejectionReason,
        'receipt_submission_attempts': attempts,
        'max_receipt_upload_attempts': 3,
        'receipt_upload_expires_at': '2026-12-04T01:00:00Z',
        'items': [
          {
            'id': 1,
            'product_id': 10,
            'product_variation_id': 101,
            'product_name': 'بنطال جينز - XL',
            'quantity': 1,
            'unit_price': 14500,
            'total_price': 14500,
          },
        ],
        'timeline': [
          {
            'id': 1,
            'status_to': status,
            'note': 'تحديث من الخادم',
            'created_at': '2026-12-03T01:00:00Z',
          },
        ],
      },
    };

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 5 — Flutter Client Integration & API Contract Tests', () {
    test(
      '1. verifies full client API contract cycle (Quote -> PaymentMethods -> Checkout -> OrderDetails -> AcceptDelivery -> ReuploadReceipt -> Cancel)',
      () async {
        final api = ApiClient(baseUrl: 'https://api.example.com');
        final recorded = <RequestOptions>[];

        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              recorded.add(options);
              if (options.path.endsWith('/customer/cart/quote')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: _laravelCartQuotePayload(),
                  ),
                );
              }
              if (options.path.endsWith('/customer/payment-methods')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: _laravelPaymentMethodsPayload(),
                  ),
                );
              }
              if (options.path.endsWith('/customer/orders')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 201,
                    data: _laravelOrderDetailsPayload(
                      status: 'pending_coordination',
                      coordinationStatus: 'price_proposed',
                    ),
                  ),
                );
              }
              if (options.path.endsWith('/accept-custom-delivery')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: _laravelOrderDetailsPayload(
                      status: 'order_placed',
                      coordinationStatus: 'agreed',
                      receiptStatus: 'awaiting_upload',
                    ),
                  ),
                );
              }
              if (options.path.endsWith('/receipt')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: _laravelOrderDetailsPayload(
                      status: 'order_placed',
                      coordinationStatus: 'agreed',
                      receiptStatus: 'pending_review',
                      attempts: 1,
                    ),
                  ),
                );
              }
              if (options.path.endsWith('/cancel')) {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: _laravelOrderDetailsPayload(
                      status: 'cancelled',
                      coordinationStatus: 'agreed',
                      receiptStatus: 'pending_review',
                      attempts: 1,
                    ),
                  ),
                );
              }
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: _laravelOrderDetailsPayload(),
                ),
              );
            },
          ),
        );

        final cartRepo = CartRepositoryImpl(apiClient: api);
        final paymentRepo = PaymentMethodsRepositoryImpl(apiClient: api);
        final ordersRepo = OrdersRepositoryImpl(apiClient: api);

        // A. Quote contract
        final quote = await cartRepo.requestCartQuote(
          addressId: 12,
          items: const [
            {'product_variation_id': 101, 'qty': 1},
          ],
          deliveryTypeCode: 'standard',
        );
        expect(quote, isNotNull);
        expect(quote!.grossSubtotal, 16500);
        expect(quote.grandTotal, 15000);
        expect(quote.deliveryCoverageType, 'standard');
        expect(quote.paymentPolicy?.cashOnDeliveryAllowed, isFalse);

        // B. PaymentMethods contract
        final pm = await paymentRepo.fetchPaymentMethods();
        expect(pm.methods.length, 2);
        expect(pm.methods.first.isEnabled, isFalse);
        expect(pm.walletAccounts.length, 1);
        expect(pm.walletAccounts.first.code, 'jib');

        // C. Checkout contract with X-Idempotency-Key
        final createdOrder = await ordersRepo.submitCheckout(
          addressId: 12,
          items: const [
            {'product_variation_id': 101, 'qty': 1},
          ],
          paymentMethod: 'wallet',
          deliveryTypeCode: 'custom',
          walletAccount: {'id': 1, 'code': 'jib'},
          idempotencyKey: 'p5-idem-001',
        );
        expect(createdOrder.orderId, 901);
        expect(createdOrder.orderCode, 'RW-2026-0901');
        expect(createdOrder.status, 'pending_coordination');
        final checkoutReq = recorded.last;
        expect(checkoutReq.headers['X-Idempotency-Key'], 'p5-idem-001');

        // D. Details + Accept Custom Delivery + Reupload Receipt + Cancel contracts
        final fetchedDetails = await ordersRepo.getOrderDetails(createdOrder);
        expect(fetchedDetails.proposedCustomShippingFee, 1500);

        final accepted = await ordersRepo.acceptCustomDelivery('901');
        expect(accepted.status, 'order_placed');

        final reuploaded = await ordersRepo.reuploadReceipt(
          '901',
          receiptUploadId: '01JP5UPLOADID0001',
        );
        expect(reuploaded.details?.receiptStatus, 'pending_review');

        final cancelled = await ordersRepo.cancelOrder('901');
        expect(cancelled.status, 'cancelled');
      },
    );

    test(
      '2. handles 422 validation errors, 403 policy blocks, 401 auth errors, timeouts, and malformed payloads without fake local success',
      () async {
        final api = ApiClient(baseUrl: 'https://api.example.com');
        var scenario = '422';

        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (scenario == '422') {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: options,
                      statusCode: 422,
                      data: {'message': 'بيانات الطلب غير صالحة.'},
                    ),
                  ),
                );
              }
              if (scenario == '403') {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: options,
                      statusCode: 403,
                      data: {'message': 'غير مصرح بتنفيذ هذا الإجراء.'},
                    ),
                  ),
                );
              }
              if (scenario == '401') {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.badResponse,
                    response: Response(
                      requestOptions: options,
                      statusCode: 401,
                      data: {'message': 'انتهت جلسة المصادقة.'},
                    ),
                  ),
                );
              }
              if (scenario == 'timeout') {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.connectionTimeout,
                    message: 'Connection timed out',
                  ),
                );
              }
              if (scenario == 'malformed') {
                return handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: 'unexpected-non-map-payload',
                  ),
                );
              }
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: _laravelOrderDetailsPayload(
                    status: 'pending_coordination',
                  ),
                ),
              );
            },
          ),
        );

        final ordersRepo = OrdersRepositoryImpl(apiClient: api);
        final cartRepo = CartRepositoryImpl(apiClient: api);
        final seedOrder = OrderModel.fromJson(
          _laravelOrderDetailsPayload(
            status: 'pending_coordination',
            coordinationStatus: 'price_proposed',
          )['data'] as Map<String, dynamic>,
        );

        final container = ProviderContainer(
          overrides: [
            authSessionProvider.overrideWith(_TestAuthSessionNotifier.new),
            ordersRepositoryProvider.overrideWithValue(ordersRepo),
            paymentMethodsRepositoryProvider.overrideWithValue(
              PaymentMethodsRepositoryImpl(apiClient: api),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Load initial valid order
        scenario = 'ok';
        await container.read(ordersProvider.notifier).loadOrders();

        // 422 on acceptCustomDelivery -> returns false, sets errorMessage, keeps pending_coordination
        scenario = '422';
        final r422 = await container
            .read(ordersProvider.notifier)
            .acceptCustomDelivery(seedOrder);
        expect(r422, isFalse);
        expect(container.read(ordersProvider).errorMessage, isNotEmpty);

        // 403 on cancelOrder -> returns false, keeps state unchanged
        scenario = '403';
        final r403 =
            await container.read(ordersProvider.notifier).cancelOrder('901');
        expect(r403, isFalse);
        expect(container.read(ordersProvider).errorMessage, isNotEmpty);

        // 401 on requestCartQuote -> throws AppException / Auth failure cleanly
        scenario = '401';
        await expectLater(
          () => cartRepo.requestCartQuote(
            addressId: 1,
            items: const [
              {'product_variation_id': 101, 'qty': 1},
            ],
          ),
          throwsA(isA<ApiException>()),
        );

        // Timeout on acceptCustomDelivery -> returns false, sets errorMessage
        scenario = 'timeout';
        final rTimeout = await container
            .read(ordersProvider.notifier)
            .acceptCustomDelivery(seedOrder);
        expect(rTimeout, isFalse);
        expect(container.read(ordersProvider).errorMessage, isNotEmpty);

        // Malformed 200 payload on quote -> fails closed with ApiException, never fake data
        scenario = 'malformed';
        await expectLater(
          () => cartRepo.requestCartQuote(
            addressId: 1,
            items: const [
              {'product_variation_id': 101, 'qty': 1},
            ],
          ),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test(
      '3. ensures OrdersService never injects fake contact info or fake courier when API data is absent',
      () {
        final emptyOrder = OrderModel.fromJson({
          'id': 902,
          'order_id': 902,
          'order_code': 'RW-2026-0902',
          'status': 'order_placed',
          'total_amount': 5000,
          'created_at': '2026-12-03T01:00:00Z',
          'items': const [],
          'timeline': const [],
        });

        final service = OrdersService();
        final details = service.buildOrderDetails(emptyOrder);

        expect(details.deliveryName, isNot('أحمد الحكيمي'));
        expect(details.deliveryPhone, isNot('+967 770 245 819'));
        expect(details.addressLine, isNot('صنعاء، اليمن'));
      },
    );

    test(
      '4. OrderDetailsModel.isFeeProposed supports both price_proposed and fee_proposed',
      () {
        final priceProposed = OrderDetailsModel.fromJson(
          _laravelOrderDetailsPayload(
            coordinationStatus: 'price_proposed',
            proposedFee: 1500,
          )['data'] as Map<String, dynamic>,
        );
        final legacyFeeProposed = OrderDetailsModel.fromJson(
          _laravelOrderDetailsPayload(
            coordinationStatus: 'fee_proposed',
            proposedFee: 1500,
          )['data'] as Map<String, dynamic>,
        );
        final noProposedFee = OrderDetailsModel.fromJson(
          _laravelOrderDetailsPayload(
            coordinationStatus: 'price_proposed',
            proposedFee: null,
          )['data'] as Map<String, dynamic>,
        );

        expect(priceProposed.isFeeProposed, isTrue);
        expect(legacyFeeProposed.isFeeProposed, isTrue);
        expect(noProposedFee.isFeeProposed, isFalse);
      },
    );

    test(
      '5. OrdersRepositoryImpl.getOrderDetails uses order.apiOrderId instead of order.id',
      () async {
        String? capturedPath;
        final api = ApiClient(baseUrl: 'https://example.test');
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              capturedPath = options.path;
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: _laravelOrderDetailsPayload(),
                ),
              );
            },
          ),
        );

        final ordersRepo = OrdersRepositoryImpl(apiClient: api);
        final order = OrderModel(
          id: 'RW-2026-0901',
          orderId: 901,
          orderCode: 'RW-2026-0901',
          createdAt: DateTime(2026, 12, 3),
          total: 15000,
          itemsCount: 1,
          status: 'order_placed',
        );

        await ordersRepo.getOrderDetails(order);
        expect(capturedPath, '/api/v1/customer/orders/901');
      },
    );

    test(
      '6. CartRepositoryImpl rethrows ApiException and cancelled DioException without wrapping in 500 NetworkException',
      () async {
        final api = ApiClient(baseUrl: 'https://example.test');
        var mode = '401';
        api.dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (mode == 'cancel') {
                return handler.reject(
                  DioException.requestCancelled(
                    requestOptions: options,
                    reason: 'User cancelled',
                  ),
                );
              }
              return handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 401,
                    data: {'message': 'Unauthenticated'},
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
            },
          ),
        );

        final cartRepo = CartRepositoryImpl(apiClient: api);

        // requestCartQuote: 401 -> UnauthorizedException (not NetworkException(500))
        mode = '401';
        await expectLater(
          () => cartRepo.requestCartQuote(
            addressId: 1,
            items: const [
              {'product_variation_id': 1, 'qty': 1},
            ],
          ),
          throwsA(isA<UnauthorizedException>()),
        );

        // validateCoupon: 401 -> UnauthorizedException (not NetworkException(500))
        await expectLater(
          () => cartRepo.validateCoupon(couponCode: 'SAVE10', subtotal: 100),
          throwsA(isA<UnauthorizedException>()),
        );

        // requestCartQuote: cancelled -> DioException with CancelToken.isCancel == true
        mode = 'cancel';
        await expectLater(
          () => cartRepo.requestCartQuote(
            addressId: 1,
            items: const [
              {'product_variation_id': 1, 'qty': 1},
            ],
          ),
          throwsA(
            isA<DioException>().having(CancelToken.isCancel, 'isCancel', isTrue),
          ),
        );

        // validateCoupon: cancelled -> DioException with CancelToken.isCancel == true
        await expectLater(
          () => cartRepo.validateCoupon(couponCode: 'SAVE10', subtotal: 100),
          throwsA(
            isA<DioException>().having(CancelToken.isCancel, 'isCancel', isTrue),
          ),
        );
      },
    );
  });
}
