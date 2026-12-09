import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';
import 'package:rwnaqk_frontend/core/utils/app_checkout_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/views/cart_view.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/free_shipping_meter.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_method_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_receipt_upload_card.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/products_models.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/payment_methods_model.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/repositories/payment_methods_repository.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/checkout_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/checkout/views/payment_view.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_card.dart';
import 'package:rwnaqk_frontend/modules/wishlist/models/wishlist_state.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/contact_info_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/models/addresses_state.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository_impl.dart';

class _TestAppCheckService extends FirebaseAppCheckService {
  @override
  Future<String?> getToken({bool forceRefresh = false}) async =>
      'app-check-test-token';
}

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  _TestAuthSessionNotifier(this._initial);

  final AuthSessionState _initial;

  @override
  AuthSessionState build() => _initial;

  void setSession(AuthSessionState next) {
    state = next;
  }
}

class _TestAddressesNotifier extends AddressesNotifier {
  _TestAddressesNotifier(this._initial);

  final AddressesState _initial;

  @override
  AddressesState build() => _initial;

  @override
  void selectAddress(String addressId) {
    state = state.copyWith(selectedAddressId: addressId);
  }
}

class _TestWishlistNotifier extends WishlistNotifier {
  _TestWishlistNotifier(this._initial);

  final WishlistState _initial;

  @override
  WishlistState build() => _initial;
}

class _MockCartRepository implements ICartRepository {
  int quoteCalls = 0;
  int couponCalls = 0;
  Future<CartQuoteModel?> Function({
    required int addressId,
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
    CancelToken? cancelToken,
  })?
  onQuote;

  Future<Map<String, dynamic>> Function(String couponCode)? onValidateCoupon;

  @override
  Future<CartQuoteModel?> requestCartQuote({
    required int addressId,
    required List<Map<String, dynamic>> items,
    String? couponCode,
    String? shippingOptionId,
    String? deliveryTypeCode,
    int? deliveryTypeId,
    CancelToken? cancelToken,
  }) async {
    quoteCalls++;
    if (onQuote != null) {
      return onQuote!(
        addressId: addressId,
        items: items,
        couponCode: couponCode,
        shippingOptionId: shippingOptionId,
        deliveryTypeCode: deliveryTypeCode,
        deliveryTypeId: deliveryTypeId,
        cancelToken: cancelToken,
      );
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>> validateCoupon({
    required String couponCode,
    double subtotal = 0.0,
    CancelToken? cancelToken,
  }) async {
    couponCalls++;
    if (onValidateCoupon != null) {
      return onValidateCoupon!(couponCode);
    }
    return {
      'valid': false,
      'message': 'نظام الكوبونات وأكواد الخصم غير مفعّل حالياً.',
    };
  }
}

class _MockPaymentMethodsRepository implements IPaymentMethodsRepository {
  int fetchCalls = 0;
  int uploadCalls = 0;
  int deleteCalls = 0;
  Future<PaymentMethodsPayload> Function()? onFetch;
  Future<ReceiptUploadResult> Function(String filePath)? onUpload;

  @override
  Future<PaymentMethodsPayload> fetchPaymentMethods({
    CancelToken? cancelToken,
  }) async {
    fetchCalls++;
    if (onFetch != null) {
      return onFetch!();
    }
    return const PaymentMethodsPayload(
      methods: [
        PaymentMethodOption(
          code: 'cash_on_delivery',
          type: 'cod',
          label: 'الدفع عند الاستلام',
          isManual: false,
          isEnabled: true,
        ),
        PaymentMethodOption(
          code: 'wallet',
          type: 'manual_wallet',
          label: 'التحويل عبر المحافظ الإلكترونية',
          isManual: true,
          isEnabled: true,
        ),
      ],
      walletAccounts: [
        WalletTransferAccount(
          id: '10',
          accountId: 10,
          code: 'jawali',
          companyName: 'جوالي',
          receiverName: 'شركة رونقك',
          walletNumber: '777001122',
          instructions: 'يرجى إرسال رقم المرجع',
        ),
      ],
    );
  }

  @override
  Future<ReceiptUploadResult> uploadReceipt({
    required String filePath,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    uploadCalls++;
    if (onUpload != null) {
      return onUpload!(filePath);
    }
    return const ReceiptUploadResult(
      uploadId: '01JTESTRECEIPTULID000000001',
      url: '/api/v1/customer/receipts/01JTESTRECEIPTULID000000001',
      recordId: 55,
    );
  }

  @override
  Future<void> deleteUnconsumedReceipt(String ulid) async {
    deleteCalls++;
  }
}

class _MockOrdersRepository implements IOrdersRepository {
  final List<Map<String, dynamic>> submittedPayloads = [];
  Future<OrderModel> Function(Map<String, dynamic> payload)? onSubmit;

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
    final payload = <String, dynamic>{
      'address_id': addressId,
      'items': items,
      'payment_method': paymentMethod,
      'coupon_code': couponCode,
      'shipping_option_id': shippingOptionId,
      'delivery_type_code': deliveryTypeCode,
      'delivery_type_id': deliveryTypeId,
      'expected_grand_total': expectedGrandTotal,
      'wallet_account': walletAccount,
      'receipt_upload_id': receiptUploadId,
      'receipt_image_url': receiptImageUrl,
      'notes': notes,
      'idempotency_key': idempotencyKey,
    };
    submittedPayloads.add(payload);

    if (onSubmit != null) {
      return onSubmit!(payload);
    }

    return OrderModel(
      id: 'ORD-T42-001',
      createdAt: DateTime(2026, 12, 2),
      total: expectedGrandTotal ?? 0,
      itemsCount: items.length,
      status: deliveryTypeCode == null
          ? 'pending_coordination'
          : 'order_placed',
    );
  }

  @override
  Future<OrderModel> cancelOrder(String orderId) async =>
      throw UnimplementedError();

  @override
  Future<OrderModel> acceptCustomDelivery(String orderId) async =>
      throw UnimplementedError();

  @override
  Future<OrderModel> reuploadReceipt(
    String orderId, {
    String? receiptUploadId,
    String? receiptImageUrl,
    Map<String, dynamic>? walletAccount,
  }) async => throw UnimplementedError();

  @override
  Future<void> clearLocalCache() async {}

  @override
  Future<OrderModel> createOrder(OrderModel order) async =>
      throw UnimplementedError();

  @override
  Future<OrderModel?> getOrderById(String orderId) async => null;

  @override
  Future<OrderDetailsModel> getOrderDetails(OrderModel order) async =>
      throw UnimplementedError();

  @override
  Future<List<OrderModel>> getOrders() async => const [];
}

CartQuoteModel _buildQuote({
  required int addressId,
  String coverageType = 'standard',
  bool isServiceable = true,
  double grossSubtotal = 20000,
  double subtotal = 20000,
  double shippingFee = 1000,
  double grandTotal = 21000,
  bool codAllowed = true,
  String? codMessage,
  double? offerMinGrossSubtotal,
  String deliveryCode = 'standard_express',
  int deliveryId = 5,
  List<CartDeliveryOptionModel> extraDeliveryOptions = const [],
}) {
  final selectedOption = isServiceable
      ? CartDeliveryOptionModel(
          deliveryTypeId: deliveryId,
          logisticId: 1,
          logisticName: 'رونقك',
          code: deliveryCode,
          displayName: deliveryCode == 'vip_fast' ? 'توصيل سريع' : 'توصيل عادي',
          pricingType: 'fixed',
          minDuration: 1,
          maxDuration: 2,
          durationUnit: 'days',
          isOfferEligible: offerMinGrossSubtotal != null,
          offerMinGrossSubtotal: offerMinGrossSubtotal,
          offerDiscountType: offerMinGrossSubtotal != null
              ? 'free_shipping'
              : null,
          offerApplied:
              offerMinGrossSubtotal != null &&
              grossSubtotal >= offerMinGrossSubtotal,
          offerMessage:
              (offerMinGrossSubtotal != null &&
                  grossSubtotal >= offerMinGrossSubtotal)
              ? 'حصلت على شحن مجاني!'
              : null,
          shippingFeeOriginal: shippingFee,
          shippingDiscountAmount: 0,
          shippingFeeFinal: shippingFee,
          currencyCode: 'YER',
          currencySymbol: 'ر.ي',
        )
      : null;

  return CartQuoteModel(
    currency: 'YER',
    currencySymbol: 'ر.ي',
    isServiceable: isServiceable,
    deliveryCoverageType: coverageType,
    addressId: addressId,
    items: const [],
    grossSubtotal: grossSubtotal,
    subtotal: subtotal,
    productDiscountTotal: grossSubtotal - subtotal,
    netSubtotal: subtotal,
    couponCode: null,
    couponDiscountTotal: 0,
    shippingFee: shippingFee,
    grandTotal: grandTotal,
    deliveryOptions: [?selectedOption, ...extraDeliveryOptions],
    selectedDeliveryType: selectedOption,
    shippingOptions: const [],
    paymentPolicy: CartPaymentPolicyModel(
      cashOnDeliveryAllowed: codAllowed,
      reasonCode: codAllowed ? null : 'first_time_customer_cod_disabled',
      message: codMessage,
    ),
    message: isServiceable
        ? null
        : 'يتطلب هذا العنوان تنسيقاً خاصاً لتحديد رسوم التوصيل.',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const authCustomer1 = AuthSessionState(
    status: AuthSessionStatus.authenticated,
    token: 'tok-1',
    customer: CustomerModel(
      id: 7,
      fullName: 'أحمد علي',
      mobile: '777111222',
      email: 'ahmed@example.com',
    ),
  );

  const address1 = ShippingAddress(
    id: '211',
    country: 'اليمن',
    city: 'صنعاء',
    address: 'السبعين',
    postcode: '0000',
    isDefault: true,
    isServiceable: true,
  );

  const address2 = ShippingAddress(
    id: '212',
    country: 'اليمن',
    city: 'عدن',
    address: 'المنصورة',
    postcode: '0000',
    isServiceable: true,
  );

  const customAddress = ShippingAddress(
    id: '300',
    country: 'اليمن',
    city: 'تعز',
    address: 'الحوبان',
    postcode: '0000',
    isDefault: true,
    isServiceable: false,
    coverageStatus: 'out_of_coverage',
  );

  const sampleProduct = HomeProductItem(
    id: 'prod_11',
    title: 'عطر ملكي',
    price: 10000,
    imageUrl: '',
  );

  const sampleContact = ContactInfoModel(
    name: 'أحمد علي',
    phone: '777111222',
    email: 'ahmed@example.com',
  );

  late Directory tempDir;
  late File tempReceiptFile;

  setUpAll(() {
    dotenv.loadFromString(
      envString: 'APP_ENV=development\nENABLE_MOCK_DATA=false\nAPI_BASE_URL=http://127.0.0.1:8000/api/v1',
    );
    tempDir = Directory.systemTemp.createTempSync('rwnaqk_t42_');
    tempReceiptFile = File('${tempDir.path}/receipt.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Phase 4 — Task 4.2 Cart Quote, Wallets, Custom Delivery & Idempotency', () {
    test('1. Auto-refreshes quote on cart/qty/address/delivery changes and guards against stale responses', () async {
      final cartRepo = _MockCartRepository();
      final paymentRepo = _MockPaymentMethodsRepository();
      final ordersRepo = _MockOrdersRepository();

      final completerFirst = Completer<CartQuoteModel?>();
      var callIndex = 0;

      cartRepo.onQuote =
          ({
            required int addressId,
            required List<Map<String, dynamic>> items,
            String? couponCode,
            String? shippingOptionId,
            String? deliveryTypeCode,
            int? deliveryTypeId,
            CancelToken? cancelToken,
          }) async {
            callIndex++;
            final qty = items.first['qty'] as int;
            if (callIndex == 1) {
              // رد أبطأ من الجيل التالي لمحاكاة سباق الشبكة
              return completerFirst.future;
            }
            return _buildQuote(
              addressId: addressId,
              grossSubtotal: qty * 10000.0,
              subtotal: qty * 10000.0,
              shippingFee: deliveryTypeCode == 'vip_fast' ? 2000.0 : 1000.0,
              grandTotal:
                  (qty * 10000.0) +
                  (deliveryTypeCode == 'vip_fast' ? 2000.0 : 1000.0),
              deliveryCode: deliveryTypeCode ?? 'standard_express',
              deliveryId: deliveryTypeId ?? 5,
              extraDeliveryOptions: callIndex == 2
                  ? const [
                      CartDeliveryOptionModel(
                        deliveryTypeId: 9,
                        logisticId: 1,
                        logisticName: 'رونقك',
                        code: 'vip_fast',
                        displayName: 'توصيل سريع',
                        pricingType: 'fixed',
                        minDuration: 2,
                        maxDuration: 4,
                        durationUnit: 'hours',
                        shippingFeeOriginal: 2000,
                        shippingDiscountAmount: 0,
                        shippingFeeFinal: 2000,
                        currencyCode: 'YER',
                        currencySymbol: 'ر.ي',
                      ),
                    ]
                  : const [],
            );
          };

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          addressesProvider.overrideWith(
            () => _TestAddressesNotifier(
              const AddressesState(
                addresses: [address1, address2],
                selectedAddressId: '211',
              ),
            ),
          ),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
        ],
      );
      addTearDown(container.dispose);

      // تفعيل المستمع داخل cartQuoteProvider (كما يحدث في واجهات Riverpod 3 via ref.watch)
      final quoteSub = container.listen(cartQuoteProvider, (_, _) {});
      addTearDown(quoteSub.close);

      // أ) إضافة منتج تُطلق refreshQuote تلقائياً (الطلب البطيء رقم 1)
      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 1, productVariationId: 101);
      await Future<void>.delayed(Duration.zero);
      expect(callIndex, 1);

      // ب) تعديل الكمية قبل وصول الرد الأول تُطلق الجيل الأحدث
      container.read(cartProvider.notifier).updateQuantity('prod_11', 2);
      expect(container.read(cartQuoteProvider).status, CartQuoteStatus.stale);
      await Future<void>.delayed(Duration.zero);

      expect(callIndex, 2);
      expect(container.read(cartQuoteProvider).isValid, isTrue);
      expect(container.read(cartQuoteProvider).grandTotal, 21000.0);

      // ج) وصول الرد القديم المتأخر لا يلوّث الحالة الأحدث
      completerFirst.complete(
        _buildQuote(
          addressId: 211,
          grossSubtotal: 10000.0,
          subtotal: 10000.0,
          shippingFee: 999.0,
          grandTotal: 10999.0,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(container.read(cartQuoteProvider).grandTotal, 21000.0);

      // د) تبديل النوع يستخدم الأسعار المحمّلة ولا يرسل طلب تسعير جديداً.
      container
          .read(cartQuoteProvider.notifier)
          .selectDeliveryTypeLocally(
            container
                .read(cartQuoteProvider)
                .deliveryOptions
                .singleWhere((option) => option.code == 'vip_fast'),
          );
      expect(callIndex, 2);
      expect(container.read(cartQuoteProvider).deliveryTypeCode, 'vip_fast');
      expect(container.read(cartQuoteProvider).deliveryTypeId, 9);
      expect(container.read(cartQuoteProvider).grandTotal, 22000.0);

      // هـ) تغيير العنوان يعيد تسعير العرض للعنوان الجديد تلقائياً
      container.read(addressesProvider.notifier).selectAddress('212');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(cartQuoteProvider).addressId, 212);
      expect(
        container.read(cartQuoteProvider).deliveryTypeCode,
        'standard_express',
      );
    });

    test(
      '2. Removes RAWNAQ/local coupon bypass and respects server rejection',
      () async {
        final cartRepo = _MockCartRepository();
        final container = ProviderContainer(
          overrides: [
            authSessionProvider.overrideWith(
              () => _TestAuthSessionNotifier(authCustomer1),
            ),
            cartRepositoryProvider.overrideWithValue(cartRepo),
          ],
        );
        addTearDown(container.dispose);

        container
            .read(cartProvider.notifier)
            .addToCart(sampleProduct, quantity: 1, productVariationId: 101);

        final applied = await container
            .read(cartQuoteProvider.notifier)
            .applyCoupon(code: 'RAWNAQ', addressId: 211);

        expect(applied, isFalse);
        expect(cartRepo.couponCalls, 1);
        expect(container.read(cartQuoteProvider).couponCode, isNull);
        expect(
          container.read(cartQuoteProvider).errorMessage,
          contains('غير مفعّل'),
        );
      },
    );

    testWidgets(
      '3. FreeShippingMeter hides without server threshold and compares grossSubtotal vs server threshold',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FreeShippingMeter(
                grossSubtotal: 25000,
                offerThreshold: null,
              ),
            ),
          ),
        );
        expect(find.byType(Text), findsNothing);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FreeShippingMeter(
                grossSubtotal: 25000,
                offerThreshold: 30000,
              ),
            ),
          ),
        );
        expect(find.textContaining('5,000'), findsOneWidget);
      },
    );

    test('4. PaymentMethodsProvider keeps walletAccounts empty on error and enforces COD & wallet policy', () async {
      final paymentRepo = _MockPaymentMethodsRepository()
        ..onFetch = () async => throw Exception('Server down');
      final cartRepo = _MockCartRepository()
        ..onQuote =
            ({
              required int addressId,
              required List<Map<String, dynamic>> items,
              String? couponCode,
              String? shippingOptionId,
              String? deliveryTypeCode,
              int? deliveryTypeId,
              CancelToken? cancelToken,
            }) async => _buildQuote(
              addressId: addressId,
              codAllowed: false,
              codMessage: 'الدفع عند الاستلام متاح بعد إتمام أول طلب.',
            );
      final ordersRepo = _MockOrdersRepository();

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
        ],
      );
      addTearDown(container.dispose);

      // أ) فشل API المحافظ لا ينتج أي محافظ احتياطية وهمية
      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods();
      final pmFailState = container.read(paymentMethodsProvider);
      expect(pmFailState.hasError, isTrue);
      expect(pmFailState.walletAccounts, isEmpty);

      // ب) عودة قائمة طرق الدفع مع تعطيل COD وتفريغ المحافظ يمنع الإتمام بالمحفظة أو COD
      paymentRepo.onFetch = () async => const PaymentMethodsPayload(
        methods: [
          PaymentMethodOption(
            code: 'cash_on_delivery',
            type: 'cod',
            label: 'الدفع عند الاستلام',
            isManual: false,
            isEnabled: false,
            disabledReason: 'الدفع عند الاستلام متاح بعد إتمام أول طلب.',
          ),
          PaymentMethodOption(
            code: 'wallet',
            type: 'manual_wallet',
            label: 'التحويل عبر المحافظ الإلكترونية',
            isManual: true,
            isEnabled: false,
            disabledReason: 'لا توجد محافظ إلكترونية نشطة متاحة حالياً.',
          ),
        ],
        walletAccounts: [],
      );
      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods(forceRefresh: true);

      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 2, productVariationId: 101);
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);

      final blockedCod = await container
          .read(checkoutFlowProvider.notifier)
          .submitCheckout(
            cart: container.read(cartProvider),
            quote: container.read(cartQuoteProvider),
            address: address1,
            contact: sampleContact,
          );
      expect(blockedCod, isNull);
      expect(ordersRepo.submittedPayloads, isEmpty);

      container.read(checkoutFlowProvider.notifier).setPaymentMethod('wallet');
      final blockedEmptyWallet = await container
          .read(checkoutFlowProvider.notifier)
          .submitCheckout(
            cart: container.read(cartProvider),
            quote: container.read(cartQuoteProvider),
            address: address1,
            contact: sampleContact,
          );
      expect(blockedEmptyWallet, isNull);
      expect(ordersRepo.submittedPayloads, isEmpty);
    });

    testWidgets(
      '5. PaymentScreen disables COD when forbidden and hides receipt card in custom_coordination',
      (tester) async {
        final cartRepo = _MockCartRepository()
          ..onQuote =
              ({
                required int addressId,
                required List<Map<String, dynamic>> items,
                String? couponCode,
                String? shippingOptionId,
                String? deliveryTypeCode,
                int? deliveryTypeId,
                CancelToken? cancelToken,
              }) async => _buildQuote(
                addressId: addressId,
                coverageType: 'custom_coordination',
                isServiceable: false,
                shippingFee: 0,
                grandTotal: 10000,
                codAllowed: false,
                codMessage: 'الدفع عند الاستلام غير متاح لهذا الحساب.',
              );
        final paymentRepo = _MockPaymentMethodsRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(authCustomer1),
              ),
              addressesProvider.overrideWith(
                () => _TestAddressesNotifier(
                  const AddressesState(
                    addresses: [customAddress],
                    selectedAddressId: '300',
                  ),
                ),
              ),
              cartRepositoryProvider.overrideWithValue(cartRepo),
              paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
            ],
            child: const MaterialApp(
              locale: Locale('ar', 'YE'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: PaymentScreen(),
            ),
          ),
        );

        final ctx = tester.element(find.byType(PaymentScreen));
        final container = ProviderScope.containerOf(ctx);
        container
            .read(cartProvider.notifier)
            .addToCart(sampleProduct, quantity: 1, productVariationId: 101);

        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.text('التوصيل بالتنسيق الخاص'), findsOneWidget);
        expect(
          find.text('الدفع عند الاستلام غير متاح لهذا الحساب.'),
          findsOneWidget,
        );
        expect(find.byType(PaymentMethodSection), findsOneWidget);
        expect(find.byType(PaymentReceiptUploadCard), findsNothing);
      },
    );

    test('6. Standard wallet uses /customer/receipts + sends receipt_upload_id and prevents orphan uploads & duplicates on retry', () async {
      final recordedRequests = <String>[];
      final orderHeaders = <String?>[];
      final orderBodies = <Map<String, dynamic>>[];
      var failFirstReceipt = true;
      var failFirstOrder = true;
      var uploadHitCount = 0;
      var orderPostCount = 0;

      final testDio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      testDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            recordedRequests.add('${options.method} ${options.path}');

            if (options.path.endsWith('/customer/cart/quote')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'status': 'success',
                    'data': {
                      'currency': 'YER',
                      'currency_symbol': 'ر.ي',
                      'is_serviceable': true,
                      'delivery_coverage_type': 'standard',
                      'address_id': 211,
                      'items': const [],
                      'gross_subtotal': 20000.0,
                      'subtotal': 20000.0,
                      'product_discount_total': 0.0,
                      'net_subtotal': 20000.0,
                      'coupon_code': null,
                      'coupon_discount_total': 0.0,
                      'shipping_fee': 1500.0,
                      'grand_total': 21500.0,
                      'delivery_options': [
                        {
                          'delivery_type_id': 8,
                          'logistic_id': 1,
                          'logistic_name': 'رونقك',
                          'code': 'fast_courier',
                          'display_name': 'توصيل سريع',
                          'pricing_type': 'fixed',
                          'min_duration': 1,
                          'max_duration': 2,
                          'duration_unit': 'days',
                          'is_offer_eligible': false,
                          'offer_applied': false,
                          'shipping_fee_original': 1500.0,
                          'shipping_discount_amount': 0.0,
                          'shipping_fee_final': 1500.0,
                          'currency_code': 'YER',
                          'currency_symbol': 'ر.ي',
                        },
                      ],
                      'selected_delivery_type': {
                        'delivery_type_id': 8,
                        'logistic_id': 1,
                        'logistic_name': 'رونقك',
                        'code': 'fast_courier',
                        'display_name': 'توصيل سريع',
                        'pricing_type': 'fixed',
                        'min_duration': 1,
                        'max_duration': 2,
                        'duration_unit': 'days',
                        'is_offer_eligible': false,
                        'offer_applied': false,
                        'shipping_fee_original': 1500.0,
                        'shipping_discount_amount': 0.0,
                        'shipping_fee_final': 1500.0,
                        'currency_code': 'YER',
                        'currency_symbol': 'ر.ي',
                      },
                      'shipping_options': const [],
                      'payment_policy': {'cash_on_delivery_allowed': true},
                    },
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/payment-methods')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'status': 'success',
                    'data': {
                      'methods': [
                        {
                          'code': 'cash_on_delivery',
                          'type': 'cod',
                          'label': 'الدفع عند الاستلام',
                          'is_manual': false,
                          'is_enabled': true,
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
                          'id': 14,
                          'code': 'kuraimi',
                          'company_name': 'الكريمي',
                          'receiver_name': 'متجر رونقك',
                          'account_number': '1200450',
                          'instructions': 'تحويل مع كتابة الاسم',
                          'icon_key': 'bank',
                          'logo_url': null,
                          'sort_order': 1,
                        },
                      ],
                    },
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/receipts')) {
              uploadHitCount++;
              if (failFirstReceipt) {
                failFirstReceipt = false;
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    type: DioExceptionType.connectionError,
                    error: 'network drop',
                  ),
                );
              }
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'upload_id': '01JRETRYSAFEULID000000999',
                    'url':
                        '/api/v1/customer/receipts/01JRETRYSAFEULID000000999',
                    'id': 99,
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/orders') &&
                options.method == 'POST') {
              orderPostCount++;
              orderHeaders.add(
                options.headers['X-Idempotency-Key']?.toString(),
              );
              orderBodies.add(Map<String, dynamic>.from(options.data as Map));
              if (failFirstOrder) {
                failFirstOrder = false;
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    response: Response(
                      requestOptions: options,
                      statusCode: 500,
                      data: {'message': 'خطأ مؤقت في الخادم'},
                    ),
                  ),
                );
              }
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'status': 'success',
                    'data': {
                      'id': 'ORD-RETRY-99',
                      'order_code': 'ORD-RETRY-99',
                      'status': 'order_placed',
                      'total': 21500.0,
                      'items_count': 2,
                      'created_at': DateTime(2026, 12, 2).toIso8601String(),
                    },
                  },
                ),
              );
            }

            return handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
        dio: testDio,
        appCheckService: _TestAppCheckService(),
      );
      final cartRepo = CartRepositoryImpl(apiClient: apiClient);
      final paymentRepo = PaymentMethodsRepositoryImpl(apiClient: apiClient);
      final ordersRepo = OrdersRepositoryImpl(apiClient: apiClient);

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
          ordersRepositoryProvider.overrideWithValue(ordersRepo),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 2, productVariationId: 101);
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);
      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods();

      final checkoutNotifier = container.read(checkoutFlowProvider.notifier);
      checkoutNotifier.setPaymentMethod('wallet');
      checkoutNotifier.setReceiptImage(tempReceiptFile);

      // المحاولة 1: فشل رفع الإيصال -> يحفظ activeIdempotencyKey نفسه ولا ينشئ طلباً
      final attempt1 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt1, isNull);
      expect(uploadHitCount, 1);
      expect(orderPostCount, 0);
      final retainedKey = container
          .read(checkoutFlowProvider)
          .activeIdempotencyKey;
      expect(retainedKey, isNotNull);
      expect(container.read(checkoutFlowProvider).receiptUploadId, isNull);

      // المحاولة 2: الرفع ينجح (upload_id يثبت فوراً) ثم إنشاء الطلب يفشل بـ 500
      final attempt2 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt2, isNull);
      expect(uploadHitCount, 2);
      expect(orderPostCount, 1);
      expect(
        container.read(checkoutFlowProvider).activeIdempotencyKey,
        retainedKey,
      );
      expect(
        container.read(checkoutFlowProvider).receiptUploadId,
        '01JRETRYSAFEULID000000999',
      );

      // المحاولة 3: إعادة الإرسال لا تعيد رفع الإيصال إطلاقاً وتعيد استخدام نفس upload_id ونفس X-Idempotency-Key
      final attempt3 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt3, isNotNull);
      expect(attempt3!.id, 'ORD-RETRY-99');
      expect(uploadHitCount, 2); // لم يُرفع إيصال ثالث يتيم
      expect(orderPostCount, 2);
      expect(orderHeaders[0], retainedKey);
      expect(orderHeaders[1], retainedKey);
      expect(
        orderBodies.last['receipt_upload_id'],
        '01JRETRYSAFEULID000000999',
      );
      expect(orderBodies.last['delivery_type_code'], 'fast_courier');
      expect(orderBodies.last['delivery_type_id'], 8);
      expect(orderBodies.last.containsKey('expected_grand_total'), isFalse);
      expect(orderBodies.last['wallet_account']['id'], 14);
      expect(
        recordedRequests.any((r) => r.contains('temporary-images')),
        isFalse,
      );
    });

    test('7. Session switch or logout purges quotes, wallet accounts, and uploaded receipt state', () async {
      final cartRepo = _MockCartRepository()
        ..onQuote = ({
          required int addressId,
          required List<Map<String, dynamic>> items,
          String? couponCode,
          String? shippingOptionId,
          String? deliveryTypeCode,
          int? deliveryTypeId,
          CancelToken? cancelToken,
        }) async => _buildQuote(addressId: addressId);
      final paymentRepo = _MockPaymentMethodsRepository();
      late _TestAuthSessionNotifier authNotifier;

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(() {
            authNotifier = _TestAuthSessionNotifier(authCustomer1);
            return authNotifier;
          }),
          cartRepositoryProvider.overrideWithValue(cartRepo),
          paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 1, productVariationId: 101);
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);
      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods();
      container.read(checkoutFlowProvider.notifier).setPaymentMethod('wallet');
      container
          .read(checkoutFlowProvider.notifier)
          .setReceiptImage(tempReceiptFile);

      expect(container.read(cartQuoteProvider).isValid, isTrue);
      expect(container.read(paymentMethodsProvider).walletAccounts, isNotEmpty);
      expect(container.read(checkoutFlowProvider).isWalletPayment, isTrue);

      // تبديل الحساب إلى مستخدم آخر يفرّغ كل الحالات فوراً
      authNotifier.setSession(
        const AuthSessionState(
          status: AuthSessionStatus.authenticated,
          token: 'tok-2',
          customer: CustomerModel(
            id: 99,
            fullName: 'مستخدم ثانٍ',
            mobile: '777999888',
          ),
        ),
      );

      expect(container.read(cartQuoteProvider).status, CartQuoteStatus.idle);
      expect(container.read(cartQuoteProvider).quote, isNull);
      expect(container.read(paymentMethodsProvider).walletAccounts, isEmpty);
      expect(container.read(checkoutFlowProvider).paymentMethodId, 'cod');
      expect(container.read(checkoutFlowProvider).receiptImage, isNull);
      expect(container.read(checkoutFlowProvider).receiptUploadId, isNull);
    });

    test('8. PaymentMethodsProvider sanitizes 500 SQLSTATE error from Laravel and avoids fake wallets', () async {
      final testDio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      testDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/customer/payment-methods')) {
              return handler.reject(
                DioException(
                  requestOptions: options,
                  response: Response(
                    requestOptions: options,
                    statusCode: 500,
                    data: {
                      'message': "SQLSTATE[42S02]: Base table or view not found: 1146 Table 'rwnaqk.wallet_payment_accounts' doesn't exist",
                    },
                  ),
                  type: DioExceptionType.badResponse,
                ),
              );
            }
            return handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
        dio: testDio,
        appCheckService: _TestAppCheckService(),
      );
      final paymentRepo = PaymentMethodsRepositoryImpl(apiClient: apiClient);

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          paymentMethodsRepositoryProvider.overrideWithValue(paymentRepo),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods();
      final pmState = container.read(paymentMethodsProvider);

      expect(pmState.hasError, isTrue);
      expect(pmState.walletAccounts, isEmpty);
      expect(pmState.errorMessage, isNotNull);
      expect(pmState.errorMessage, isNot(contains('SQLSTATE')));
      expect(pmState.errorMessage, isNot(contains('wallet_payment_accounts')));
    });

    test('9. Expired/consumed receipt 422 resets uploadId, keeps local image + idempotencyKey, re-uploads on retry, and does not rotate key on 409', () async {
      var uploadCounter = 0;
      var orderCounter = 0;
      final recordedOrderHeaders = <String?>[];
      final recordedReceiptIds = <String?>[];

      final testDio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      testDio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path.endsWith('/customer/cart/quote')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'status': 'success',
                    'data': {
                      'currency': 'YER',
                      'currency_symbol': 'ر.ي',
                      'is_serviceable': true,
                      'delivery_coverage_type': 'standard',
                      'address_id': 211,
                      'items': [],
                      'gross_subtotal': 20000.0,
                      'subtotal': 20000.0,
                      'net_subtotal': 20000.0,
                      'shipping_fee': 1500.0,
                      'grand_total': 21500.0,
                      'delivery_options': [
                        {
                          'delivery_type_id': 8,
                          'logistic_id': 1,
                          'logistic_name': 'رونقك',
                          'code': 'fast_courier',
                          'display_name': 'توصيل سريع',
                          'pricing_type': 'fixed',
                          'min_duration': 2,
                          'max_duration': 4,
                          'duration_unit': 'hours',
                          'shipping_fee_original': 1500.0,
                          'shipping_discount_amount': 0.0,
                          'shipping_fee_final': 1500.0,
                          'currency_code': 'YER',
                          'currency_symbol': 'ر.ي',
                        },
                      ],
                      'selected_delivery_type': {
                        'delivery_type_id': 8,
                        'logistic_id': 1,
                        'logistic_name': 'رونقك',
                        'code': 'fast_courier',
                        'display_name': 'توصيل سريع',
                        'pricing_type': 'fixed',
                        'min_duration': 2,
                        'max_duration': 4,
                        'duration_unit': 'hours',
                        'shipping_fee_original': 1500.0,
                        'shipping_discount_amount': 0.0,
                        'shipping_fee_final': 1500.0,
                        'currency_code': 'YER',
                        'currency_symbol': 'ر.ي',
                      },
                      'payment_policy': {'cash_on_delivery_allowed': true},
                    },
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/payment-methods')) {
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'status': 'success',
                    'data': {
                      'methods': [
                        {
                          'code': 'cash_on_delivery',
                          'type': 'cod',
                          'label': 'الدفع عند الاستلام',
                          'is_manual': false,
                          'is_enabled': true,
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
                          'id': 14,
                          'code': 'kuraimi',
                          'company_name': 'بنك الكريمي',
                          'receiver_name': 'متجر رونقك',
                          'account_number': '120045678',
                          'sort_order': 1,
                        },
                      ],
                    },
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/receipts')) {
              uploadCounter++;
              final ulid = '01JRETRYRECEIPTULID000000$uploadCounter';
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'upload_id': ulid,
                    'url': '/api/v1/customer/receipts/$ulid',
                    'id': 100 + uploadCounter,
                  },
                ),
              );
            }

            if (options.path.endsWith('/customer/orders') &&
                options.method == 'POST') {
              orderCounter++;
              recordedOrderHeaders.add(
                options.headers['X-Idempotency-Key']?.toString(),
              );
              final body = Map<String, dynamic>.from(options.data as Map);
              recordedReceiptIds.add(body['receipt_upload_id']?.toString());

              // المحاولة 1: يرفض الخادم الإيصال الأول لأن صلاحيته انتهت (422)
              if (orderCounter == 1) {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    response: Response(
                      requestOptions: options,
                      statusCode: 422,
                      data: {
                        'message': 'انتهت صلاحية رفع سند التحويل المؤقت، يرجى إعادة رفعه.',
                        'errors': {
                          'receipt_image_url': [
                            'انتهت صلاحية رفع سند التحويل المؤقت، يرجى إعادة رفعه.',
                          ],
                        },
                      },
                    ),
                    type: DioExceptionType.badResponse,
                  ),
                );
              }

              // المحاولة 2: تعيد الرفع فتحصل على upload_id جديد، ثم نحاكي 409 للتأكد من عدم تدوير المفتاح تلقائياً
              if (orderCounter == 2) {
                return handler.reject(
                  DioException(
                    requestOptions: options,
                    response: Response(
                      requestOptions: options,
                      statusCode: 409,
                      data: {
                        'message': 'طلبك السابق قيد المعالجة حالياً، يرجى الانتظار لتفادي التكرار.',
                      },
                    ),
                    type: DioExceptionType.badResponse,
                  ),
                );
              }

              // المحاولة 3: نجاح دون تغيير المفتاح ودون إنشاء طلب مكرر
              return handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 201,
                  data: {
                    'status': 'success',
                    'data': {
                      'id': 'ORD-RECOVERED-1',
                      'order_code': 'ORD-RECOVERED-1',
                      'status': 'order_placed',
                      'total': 21500.0,
                      'items_count': 2,
                      'created_at': DateTime(2026, 12, 2).toIso8601String(),
                    },
                  },
                ),
              );
            }

            return handler.next(options);
          },
        ),
      );

      final apiClient = ApiClient(
        dio: testDio,
        appCheckService: _TestAppCheckService(),
      );
      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          cartRepositoryProvider.overrideWithValue(
            CartRepositoryImpl(apiClient: apiClient),
          ),
          paymentMethodsRepositoryProvider.overrideWithValue(
            PaymentMethodsRepositoryImpl(apiClient: apiClient),
          ),
          ordersRepositoryProvider.overrideWithValue(
            OrdersRepositoryImpl(apiClient: apiClient),
          ),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(cartProvider.notifier)
          .addToCart(sampleProduct, quantity: 2, productVariationId: 101);
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);
      await container
          .read(paymentMethodsProvider.notifier)
          .loadPaymentMethods();

      final checkoutNotifier = container.read(checkoutFlowProvider.notifier);
      checkoutNotifier.setPaymentMethod('wallet');
      checkoutNotifier.setReceiptImage(tempReceiptFile);

      // المحاولة 1: 422 على الإيصال -> يصفر receiptUploadId ويحتفظ بـ receiptImage والمفتاح
      final attempt1 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt1, isNull);
      expect(uploadCounter, 1);
      expect(orderCounter, 1);
      final initialKey = container
          .read(checkoutFlowProvider)
          .activeIdempotencyKey;
      expect(initialKey, isNotNull);
      expect(
        container.read(checkoutFlowProvider).receiptImage?.path,
        tempReceiptFile.path,
      );
      expect(container.read(checkoutFlowProvider).receiptUploadId, isNull);
      expect(container.read(checkoutFlowProvider).receiptImageUrl, isNull);

      // المحاولة 2: تعيد رفع الصورة تلقائياً ثم تفشل بـ 409 -> لا يدور activeIdempotencyKey
      final attempt2 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt2, isNull);
      expect(uploadCounter, 2);
      expect(orderCounter, 2);
      expect(
        container.read(checkoutFlowProvider).activeIdempotencyKey,
        initialKey,
      );
      expect(
        container.read(checkoutFlowProvider).receiptUploadId,
        '01JRETRYRECEIPTULID0000002',
      );

      // المحاولة 3: تنجح بإعادة استخدام upload_id الثاني ونفس X-Idempotency-Key
      final attempt3 = await checkoutNotifier.submitCheckout(
        cart: container.read(cartProvider),
        quote: container.read(cartQuoteProvider),
        address: address1,
        contact: sampleContact,
      );
      expect(attempt3, isNotNull);
      expect(attempt3!.id, 'ORD-RECOVERED-1');
      expect(uploadCounter, 2); // لم يُرفع إيصال ثالث بعد 409
      expect(orderCounter, 3);
      expect(recordedOrderHeaders, [initialKey, initialKey, initialKey]);
      expect(recordedReceiptIds, [
        '01JRETRYRECEIPTULID0000001',
        '01JRETRYRECEIPTULID0000002',
        '01JRETRYRECEIPTULID0000002',
      ]);
    });

    test('10. serializeCartItems never fabricates product_variation_id from line.id and preserves real variation ID', () async {
      final capturedItems = <List<Map<String, dynamic>>>[];
      final cartRepo = _MockCartRepository()
        ..onQuote =
            ({
              required int addressId,
              required List<Map<String, dynamic>> items,
              String? couponCode,
              String? shippingOptionId,
              String? deliveryTypeCode,
              int? deliveryTypeId,
              CancelToken? cancelToken,
            }) async {
              capturedItems.add(items);
              return _buildQuote(addressId: addressId);
            };

      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith(
            () => _TestAuthSessionNotifier(authCustomer1),
          ),
          cartRepositoryProvider.overrideWithValue(cartRepo),
        ],
      );
      addTearDown(container.dispose);

      const numericProductNoVar = HomeProductItem(
        id: '1',
        title: 'فستان سهرة',
        price: 15000,
        imageUrl: '',
      );

      // أ) منتج بدون productVariationId (الإضافة السريعة لمنتج بسيط): يجب ألا يرسل product_variation_id: 1
      container
          .read(cartProvider.notifier)
          .addToCart(numericProductNoVar, quantity: 1);
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);

      expect(
        capturedItems.last.single.containsKey('product_variation_id'),
        isFalse,
      );
      expect(capturedItems.last.single['product_id'], 1);
      expect(capturedItems.last.single['qty'], 1);

      // ب) منتج مع productVariationId الحقيقي (161): يرسل product_variation_id: 161
      container.read(cartProvider.notifier).clearCart();
      container
          .read(cartProvider.notifier)
          .addToCart(
            numericProductNoVar,
            quantity: 2,
            variantText: 'أحمر | M',
            stableVariantId: 'var:161',
            productVariationId: 161,
          );
      await container
          .read(cartQuoteProvider.notifier)
          .refreshQuote(addressId: 211);

      expect(capturedItems.last.single['product_variation_id'], 161);
      expect(capturedItems.last.single['product_id'], 1);
      expect(capturedItems.last.single['qty'], 2);
    });

    testWidgets(
      '11. Quick-add (ProductCard & Wishlist addToCart/addAllToCart) skips variant items and sends product_id only for non-variant items',
      (tester) async {
        const simpleItem = HomeProductItem(
          id: '10',
          title: 'منتج بسيط',
          price: 5000,
          imageUrl: '',
          hasVariation: false,
        );
        const variantItem = HomeProductItem(
          id: '20',
          title: 'منتج بمتغيرات',
          price: 12000,
          imageUrl: '',
          hasVariation: true,
          variations: [
            ProductVariationItem(
              id: 220,
              sku: 'SKU-220',
              price: 12000,
              stockQty: 5,
            ),
          ],
        );

        HomeProductItem? openedVariantItem;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(authCustomer1),
              ),
              wishlistProvider.overrideWith(
                () => _TestWishlistNotifier(
                  const WishlistState(items: [simpleItem, variantItem]),
                ),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('ar', 'YE'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Column(
                  children: [
                    SizedBox(
                      width: 170,
                      height: 260,
                      child: ProductCard(
                        item: variantItem,
                        onTap: (item) => openedVariantItem = item,
                      ),
                    ),
                    SizedBox(
                      width: 170,
                      height: 260,
                      child: ProductCard(item: simpleItem, onTap: (_) {}),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final ctx = tester.element(find.byType(Scaffold));
        final container = ProviderScope.containerOf(ctx);

        // أ) النقر على زر الإضافة السريعة في ProductCard لمنتج ذي متغيرات يفتح التفاصيل ولا يضيفه عشوائياً
        final addButtons = find.byIcon(Icons.add_shopping_cart_rounded);
        expect(addButtons, findsNWidgets(2));
        await tester.tap(addButtons.first);
        await tester.pump();
        expect(openedVariantItem?.id, '20');
        expect(container.read(cartProvider).items, isEmpty);

        // ب) النقر على زر الإضافة السريعة لمنتج بدون متغيرات يضيفه بـ product_id فقط دون product_variation_id
        await tester.tap(addButtons.last);
        await tester.pump();
        expect(container.read(cartProvider).items.length, 1);
        expect(container.read(cartProvider).items.single.productId, '10');
        expect(
          container.read(cartProvider).items.single.productVariationId,
          isNull,
        );
        final serializedSingle = CartQuoteNotifier.serializeCartItems(
          container.read(cartProvider).items,
        );
        expect(serializedSingle.single, {'product_id': 10, 'qty': 1});

        // ج) wishlist.addAllToCart يضيف المنتجات البسيطة فقط ويتجاهل المنتجات ذات المتغيرات دون اختيار عشوائي
        container.read(cartProvider.notifier).clearCart();
        container.read(wishlistProvider.notifier).addAllToCart();
        final cartAfterAll = container.read(cartProvider).items;
        expect(cartAfterAll.length, 1);
        expect(cartAfterAll.single.productId, '10');
        expect(cartAfterAll.single.productVariationId, isNull);
      },
    );

    testWidgets(
      '12. Multiple variants of the same product show distinct variantText in CartScreen and PaymentScreen subtitle',
      (tester) async {
        const jeans = HomeProductItem(
          id: '1',
          title: 'بنطال جينز رجالي أسود',
          price: 14500,
          imageUrl: '',
          hasVariation: true,
          availableSizes: ['M', 'XL'],
          availableColors: [],
          variations: [
            ProductVariationItem(
              id: 161,
              sku: 'JEANS-M',
              price: 14500,
              stockQty: 8,
            ),
            ProductVariationItem(
              id: 162,
              sku: 'JEANS-XL',
              price: 15000,
              stockQty: 8,
            ),
          ],
        );

        final cartRepo = _MockCartRepository()
          ..onQuote =
              ({
                required int addressId,
                required List<Map<String, dynamic>> items,
                String? couponCode,
                String? shippingOptionId,
                String? deliveryTypeCode,
                int? deliveryTypeId,
                CancelToken? cancelToken,
              }) async => _buildQuote(
                addressId: addressId,
                grossSubtotal: 29500,
                subtotal: 29500,
                grandTotal: 29500,
              );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(authCustomer1),
              ),
              addressesProvider.overrideWith(
                () => _TestAddressesNotifier(
                  const AddressesState(
                    addresses: [address1],
                    selectedAddressId: '211',
                  ),
                ),
              ),
              cartRepositoryProvider.overrideWithValue(cartRepo),
            ],
            child: const MaterialApp(
              locale: Locale('ar', 'YE'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: CartScreen(),
            ),
          ),
        );

        final ctx = tester.element(find.byType(CartScreen));
        final container = ProviderScope.containerOf(ctx);
        container
            .read(cartProvider.notifier)
            .addToCart(
              jeans,
              quantity: 1,
              variantText: 'M - Black - كاجوال',
              stableVariantId: 'size:M|color:Black',
              productVariationId: 161,
            );
        container
            .read(cartProvider.notifier)
            .addToCart(
              jeans.copyWith(price: 15000),
              quantity: 1,
              variantText: 'XL - Black - كاجوال',
              stableVariantId: 'size:XL|color:Black',
              productVariationId: 162,
            );

        await tester.pump();
        await tester.pumpAndSettle();

        // شاشة السلة تعرض الخاصيتين بشكل منفصل دون طغيان الأخيرة على الأولى
        expect(find.text('M - Black - كاجوال'), findsOneWidget);
        expect(find.text('XL - Black - كاجوال'), findsOneWidget);

        // subtitle في شاشة الدفع والتأكيد يستخدم variantText الخاص بكل سطر
        final lines = container.read(cartProvider).items;
        expect(
          AppCheckoutUtils.paymentItemSubtitle(
            lines[0].originalProduct,
            quantity: lines[0].quantity,
            variantText: lines[0].variantText,
          ),
          contains('M - Black - كاجوال'),
        );
        expect(
          AppCheckoutUtils.paymentItemSubtitle(
            lines[1].originalProduct,
            quantity: lines[1].quantity,
            variantText: lines[1].variantText,
          ),
          contains('XL - Black - كاجوال'),
        );
      },
    );

    testWidgets(
      '13. Resuming CartScreen via TickerMode after sequential cart/address changes does not throw or invalidate newer quote',
      (tester) async {
        var quoteCallCount = 0;
        final cartRepo = _MockCartRepository()
          ..onQuote =
              ({
                required int addressId,
                required List<Map<String, dynamic>> items,
                String? couponCode,
                String? shippingOptionId,
                String? deliveryTypeCode,
                int? deliveryTypeId,
                CancelToken? cancelToken,
              }) async {
                quoteCallCount++;
                final qty = items.isNotEmpty ? (items.first['qty'] as int) : 1;
                return _buildQuote(
                  addressId: addressId,
                  grossSubtotal: qty * 10000.0,
                  subtotal: qty * 10000.0,
                  grandTotal: (qty * 10000.0) + 1000.0,
                );
              };

        final capturedFlutterErrors = <FlutterErrorDetails>[];
        final capturedPlatformErrors = <Object>[];
        final origFlutterOnError = FlutterError.onError;
        final origPlatformOnError =
            WidgetsBinding.instance.platformDispatcher.onError;

        FlutterError.onError = (details) {
          capturedFlutterErrors.add(details);
          origFlutterOnError?.call(details);
        };
        WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
          capturedPlatformErrors.add(error);
          return origPlatformOnError?.call(error, stack) ?? true;
        };

        try {
          var tickerEnabled = false;
          late StateSetter setHostState;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authSessionProvider.overrideWith(
                  () => _TestAuthSessionNotifier(authCustomer1),
                ),
                addressesProvider.overrideWith(
                  () => _TestAddressesNotifier(
                    const AddressesState(
                      addresses: [address1, address2],
                      selectedAddressId: '211',
                    ),
                  ),
                ),
                cartRepositoryProvider.overrideWithValue(cartRepo),
              ],
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return TickerMode(
                    enabled: tickerEnabled,
                    child: const MaterialApp(
                      locale: Locale('ar', 'YE'),
                      localizationsDelegates: [
                        AppLocalizations.delegate,
                        GlobalMaterialLocalizations.delegate,
                        GlobalWidgetsLocalizations.delegate,
                        GlobalCupertinoLocalizations.delegate,
                      ],
                      supportedLocales: AppLocalizations.supportedLocales,
                      home: CartScreen(),
                    ),
                  );
                },
              ),
            ),
          );

          final ctx = tester.element(find.byType(CartScreen));
          final container = ProviderScope.containerOf(ctx);

          // تعديلات متتابعة أثناء إيقاف TickerMode
          container
              .read(cartProvider.notifier)
              .addToCart(sampleProduct, quantity: 1, productVariationId: 101);
          container.read(cartProvider.notifier).updateQuantity('prod_11', 2);
          container.read(addressesProvider.notifier).selectAddress('212');

          // إعادة تفعيل TickerMode (الانتقال إلى تبويب السلة)
          setHostState(() => tickerEnabled = true);
          await tester.pump();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(capturedFlutterErrors, isEmpty);
          expect(capturedPlatformErrors, isEmpty);
          expect(container.read(cartQuoteProvider).isValid, isTrue);
          expect(container.read(cartQuoteProvider).addressId, 212);
          expect(container.read(cartQuoteProvider).grandTotal, 21000.0);

          final callsAfterResume = quoteCallCount;
          // استدعاء ensureFreshQuote لنفس السياق لا يعيد الإبطال أو يطلب تسعيراً زائداً
          final fresh = await container
              .read(cartQuoteProvider.notifier)
              .ensureFreshQuote(addressId: 212);
          expect(fresh, isTrue);
          expect(quoteCallCount, callsAfterResume);
        } finally {
          FlutterError.onError = origFlutterOnError;
          WidgetsBinding.instance.platformDispatcher.onError =
              origPlatformOnError;
        }
      },
    );
  });
}
