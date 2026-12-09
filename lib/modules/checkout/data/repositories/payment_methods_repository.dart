import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/checkout_endpoints.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/payment_methods_model.dart';

/// عقد مستودع طرق الدفع وحسابات المحافظ ورفع الإيصالات الخاصة بالعميل
abstract class IPaymentMethodsRepository {
  Future<PaymentMethodsPayload> fetchPaymentMethods({CancelToken? cancelToken});

  Future<ReceiptUploadResult> uploadReceipt({
    required String filePath,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  });

  Future<void> deleteUnconsumedReceipt(String ulid);
}

/// التطبيق الحقيقي المتصل بـ Laravel API (`payment-methods` و `customer/receipts`)
class PaymentMethodsRepositoryImpl implements IPaymentMethodsRepository {
  const PaymentMethodsRepositoryImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;

  @override
  Future<PaymentMethodsPayload> fetchPaymentMethods({
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        CheckoutEndpoints.paymentMethods,
        cancelToken: cancelToken,
      );

      final root = response.data;
      if (root != null && root['data'] is Map<String, dynamic>) {
        return PaymentMethodsPayload.fromJson(
          root['data'] as Map<String, dynamic>,
        );
      }
      throw const FormatException(
        'استجابة غير صالحة لبيانات طرق الدفع وحسابات المحافظ.',
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        rethrow;
      }
      if (kDebugMode) {
        debugPrint('[PaymentMethodsRepositoryImpl.fetchPaymentMethods] $e');
      }
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw NetworkException(message: e.toString(), statusCode: 500);
    }
  }

  @override
  Future<ReceiptUploadResult> uploadReceipt({
    required String filePath,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) async {
    final response = await _api.uploadFile<Map<String, dynamic>>(
      CheckoutEndpoints.customerReceipts,
      filePath: filePath,
      fieldName: 'image',
      cancelToken: cancelToken,
      onSendProgress: onSendProgress,
    );

    final data = response.data;
    final uploadId = (data?['upload_id'] ?? '').toString().trim();
    final url = (data?['url'] ?? '').toString().trim();
    final recordId = int.tryParse(data?['id']?.toString() ?? '');

    if (uploadId.isEmpty || url.isEmpty) {
      throw const FormatException(
        'لم يرجع الخادم معرف إيصال الدفع المطلوب (upload_id).',
      );
    }

    return ReceiptUploadResult(
      uploadId: uploadId,
      url: url,
      recordId: recordId,
    );
  }

  @override
  Future<void> deleteUnconsumedReceipt(String ulid) async {
    if (ulid.trim().isEmpty) return;
    try {
      await _api.delete<dynamic>(
        CheckoutEndpoints.destroyCustomerReceipt(ulid.trim()),
      );
    } catch (_) {
      // أفضل جهد لتنظيف السند المؤقت عند الإلغاء دون إرباك المستخدم
    }
  }
}
