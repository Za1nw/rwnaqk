import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/orders/data/orders_endpoints.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/providers/fake_orders_repository.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository.dart';

/// تطبيق مستودع الطلبات النقي المتصل بخادم Laravel API عبر [ApiClient]
/// مع دعم الحماية الصارمة من التكرار عبر [X-Idempotency-Key].
class OrdersRepositoryImpl implements IOrdersRepository {
  OrdersRepositoryImpl({
    required ApiClient apiClient,
    FakeOrdersRepository? fallbackRepository,
    Uuid? uuid,
  })  : _api = apiClient,
        _fallback = fallbackRepository ?? FakeOrdersRepository(),
        _uuid = uuid ?? const Uuid();

  final ApiClient _api;
  final FakeOrdersRepository _fallback;
  final Uuid _uuid;

  @override
  Future<List<OrderModel>> getOrders() async {
    if (AppEnv.enableMockData) {
      return _fallback.getOrders();
    }

    final response = await _api.get<dynamic>(OrdersEndpoints.orders);
    final data = response.data;
    final rawList = data is Map<String, dynamic> && data['data'] is List
        ? data['data'] as List
        : data is List
            ? data
            : const [];

    return rawList
        .whereType<Map<String, dynamic>>()
        .map((json) => OrderModel.fromJson(json))
        .toList();
  }

  @override
  Future<OrderModel?> getOrderById(String orderId) async {
    if (AppEnv.enableMockData) {
      return _fallback.getOrderById(orderId);
    }

    final response = await _api.get<dynamic>(OrdersEndpoints.orderDetails(orderId));
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }
    return null;
  }

  @override
  Future<OrderDetailsModel> getOrderDetails(OrderModel order) async {
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock order operations are forbidden in release mode.');
      }
      return _fallback.getOrderDetails(order);
    }

    try {
      final response = await _api.get<dynamic>(
        OrdersEndpoints.orderDetails(order.apiOrderId),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final orderJson = data['data'] is Map<String, dynamic>
            ? data['data'] as Map<String, dynamic>
            : data;
        return OrderDetailsModel.fromJson(orderJson);
      }
      throw const FormatException('Invalid server response for order details');
    } catch (_) {
      if (kReleaseMode || !AppEnv.enableMockData) {
        rethrow;
      }
      return _fallback.getOrderDetails(order);
    }
  }

  @override
  Future<OrderModel> createOrder(OrderModel order) async {
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock order creation is forbidden in release mode.');
      }
      return _fallback.createOrder(order);
    }

    // توليد مفتاح منع تكرار فريد وموثوق لكل محاولة إنشاء طلب
    final idempotencyKey = _uuid.v4();

    final response = await _api.post<dynamic>(
      OrdersEndpoints.orders,
      data: order.toJson(),
      options: Options(
        headers: <String, dynamic>{
          'X-Idempotency-Key': idempotencyKey,
        },
      ),
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }

    return order;
  }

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
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock checkout operations are forbidden in release mode.');
      }
      return _fallback.submitCheckout(
        addressId: addressId,
        items: items,
        paymentMethod: paymentMethod,
        couponCode: couponCode,
        shippingOptionId: shippingOptionId,
        deliveryTypeCode: deliveryTypeCode,
        deliveryTypeId: deliveryTypeId,
        expectedGrandTotal: expectedGrandTotal,
        walletAccount: walletAccount,
        receiptUploadId: receiptUploadId,
        receiptImageUrl: receiptImageUrl,
        notes: notes,
        idempotencyKey: idempotencyKey,
      );
    }

    final key = (idempotencyKey != null && idempotencyKey.trim().isNotEmpty)
        ? idempotencyKey
        : _uuid.v4();

    final payload = <String, dynamic>{
      'address_id': addressId,
      'items': items,
      'payment_method': paymentMethod,
    };
    if (couponCode != null && couponCode.isNotEmpty) {
      payload['coupon_code'] = couponCode;
    }
    if (shippingOptionId != null && shippingOptionId.isNotEmpty) {
      payload['shipping_option_id'] = shippingOptionId;
    }
    if (deliveryTypeCode != null && deliveryTypeCode.isNotEmpty) {
      payload['delivery_type_code'] = deliveryTypeCode;
    }
    if (deliveryTypeId != null && deliveryTypeId > 0) {
      payload['delivery_type_id'] = deliveryTypeId;
    }
    if (expectedGrandTotal != null) {
      payload['expected_grand_total'] = expectedGrandTotal;
    }
    if (walletAccount != null) {
      payload['wallet_account'] = walletAccount;
    }
    if (receiptUploadId != null && receiptUploadId.isNotEmpty) {
      payload['receipt_upload_id'] = receiptUploadId;
    }
    if (receiptImageUrl != null && receiptImageUrl.isNotEmpty) {
      payload['receipt_image_url'] = receiptImageUrl;
    }
    if (notes != null && notes.isNotEmpty) {
      payload['notes'] = notes;
    }

    final response = await _api.post<dynamic>(
      OrdersEndpoints.orders,
      data: payload,
      options: Options(
        // إنشاء الطلب يؤرشف إيصال الدفع على R2 داخل معاملة الباك اند.
        // امنح استجابة هذا الطلب وقتاً أطول من الطلبات الاعتيادية.
        receiveTimeout: Duration(
          seconds: AppEnv.apiTimeoutSeconds < 120
              ? 120
              : AppEnv.apiTimeoutSeconds,
        ),
        headers: <String, dynamic>{
          'X-Idempotency-Key': key,
        },
      ),
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }

    throw const FormatException('Invalid server response for order creation');
  }

  @override
  Future<OrderModel> cancelOrder(String orderId) async {
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock order cancellation is forbidden in release mode.');
      }
      return _fallback.cancelOrder(orderId);
    }

    final response =
        await _api.post<dynamic>(OrdersEndpoints.cancelOrder(orderId));
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }

    throw const FormatException('Invalid server response for order cancellation');
  }

  @override
  Future<OrderModel> acceptCustomDelivery(String orderId) async {
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock acceptCustomDelivery is forbidden in release mode.');
      }
      return _fallback.acceptCustomDelivery(orderId);
    }

    final response = await _api.post<dynamic>(
      OrdersEndpoints.acceptCustomDelivery(orderId),
    );
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }

    throw const FormatException('Invalid server response for acceptCustomDelivery');
  }

  @override
  Future<OrderModel> reuploadReceipt(
    String orderId, {
    String? receiptUploadId,
    String? receiptImageUrl,
    Map<String, dynamic>? walletAccount,
  }) async {
    if (AppEnv.enableMockData) {
      if (kReleaseMode) {
        throw StateError('CRITICAL: Mock reuploadReceipt is forbidden in release mode.');
      }
      return _fallback.reuploadReceipt(
        orderId,
        receiptUploadId: receiptUploadId,
        receiptImageUrl: receiptImageUrl,
        walletAccount: walletAccount,
      );
    }

    final payload = <String, dynamic>{
      if (receiptUploadId != null && receiptUploadId.isNotEmpty)
        'receipt_upload_id': receiptUploadId,
      if (receiptImageUrl != null && receiptImageUrl.isNotEmpty)
        'receipt_image_url': receiptImageUrl,
      'wallet_account': ?walletAccount,
    };

    final response = await _api.post<dynamic>(
      OrdersEndpoints.reuploadReceipt(orderId),
      data: payload,
    );
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final orderJson = data['data'] is Map<String, dynamic>
          ? data['data'] as Map<String, dynamic>
          : data;
      return OrderModel.fromJson(orderJson);
    }

    throw const FormatException('Invalid server response for reuploadReceipt');
  }

  @override
  Future<void> clearLocalCache() async {
    await _fallback.clearLocalCache();
  }
}
