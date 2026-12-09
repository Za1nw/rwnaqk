import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/repositories/payment_methods_repository.dart';
import 'package:rwnaqk_frontend/modules/checkout/models/checkout_state.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/payment_methods_provider.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/contact_info_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/repositories/orders_repository.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';

export 'package:rwnaqk_frontend/modules/checkout/models/checkout_state.dart';

/// موفر معلومات التواصل الخاصة بالعميل لإتمام الطلب
final customerContactInfoProvider = Provider<ContactInfoModel>((ref) {
  final session = ref.watch(authSessionProvider);
  final customer = session.customer;
  final fullName = customer?.fullName;
  final firstName = customer?.firstName;
  final displayName = (fullName != null && fullName.isNotEmpty)
      ? fullName
      : ((firstName != null && firstName.isNotEmpty) ? firstName : '');
  return ContactInfoModel(
    name: displayName,
    phone: customer?.phone ?? '',
    email: customer?.email ?? '',
  );
});

/// متحكم تدفق إتمام الشراء والدفع المعتمد في Riverpod 3 [CheckoutFlowNotifier]
class CheckoutFlowNotifier extends Notifier<CheckoutState> {
  IOrdersRepository get _ordersRepo => ref.read(ordersRepositoryProvider);
  IPaymentMethodsRepository get _paymentMethodsRepo =>
      ref.read(paymentMethodsRepositoryProvider);

  CancelToken? _uploadCancelToken;
  Future<bool>? _receiptUploadFuture;
  bool _disposed = false;

  @override
  CheckoutState build() {
    _disposed = false;

    // عزل الجلسة: تبديل المستخدم أو الخروج يصفر حالة الدفع والإيصال والمفاتيح فوراً
    ref.watch(
      authSessionProvider.select(
        (s) => '${s.isAuthenticated}:${s.isGuest}:${s.customer?.id ?? ''}',
      ),
    );

    ref.onDispose(() {
      _disposed = true;
      _uploadCancelToken?.cancel('CheckoutFlowNotifier disposed');
      _uploadCancelToken = null;
    });

    return const CheckoutState();
  }

  /// تحديد طريقة الدفع
  void setPaymentMethod(String id) {
    state = state.copyWith(paymentMethodId: id, errorMessage: () => null);
  }

  /// اختيار المحفظة
  void selectWalletAccount(int index) {
    state = state.copyWith(selectedWalletAccountIndex: index);
  }

  /// تحديد صورة السند (يبطل أي upload_id سابق لأن الملف تغير)
  Future<void> setReceiptImage(File? file) async {
    final previousUpload = _receiptUploadFuture;
    _uploadCancelToken?.cancel('Receipt image changed');
    _uploadCancelToken = null;
    final oldUploadId = state.receiptUploadId;
    state = state.copyWith(
      receiptImage: () => file,
      receiptUploadId: () => null,
      receiptImageUrl: () => null,
      isReceiptUploading: false,
      receiptUploadProgress: 0,
      receiptUploadError: () => null,
      errorMessage: () => null,
    );
    if (oldUploadId != null && oldUploadId.isNotEmpty) {
      unawaited(_paymentMethodsRepo.deleteUnconsumedReceipt(oldUploadId));
    }
    if (file != null) {
      if (previousUpload != null) {
        await previousUpload;
        if (identical(_receiptUploadFuture, previousUpload)) {
          _receiptUploadFuture = null;
        }
      }
      if (!_disposed && state.receiptImage?.path == file.path) {
        await uploadReceipt();
      }
    }
  }

  /// حذف صورة السند وتنظيف الإيصال المؤقت غير المستهلك
  void clearReceipt() {
    _uploadCancelToken?.cancel('Receipt image removed');
    _uploadCancelToken = null;
    final oldUploadId = state.receiptUploadId;
    state = state.copyWith(
      receiptImage: () => null,
      receiptUploadId: () => null,
      receiptImageUrl: () => null,
      isReceiptUploading: false,
      receiptUploadProgress: 0,
      receiptUploadError: () => null,
    );
    if (oldUploadId != null && oldUploadId.isNotEmpty) {
      unawaited(_paymentMethodsRepo.deleteUnconsumedReceipt(oldUploadId));
    }
  }

  /// يرفع الإيصال فور اختياره، ويمكن استدعاؤه مجدداً لإعادة المحاولة.
  Future<bool> uploadReceipt() async {
    if (state.hasUploadedReceipt) return true;
    final activeUpload = _receiptUploadFuture;
    if (activeUpload != null) return activeUpload;

    final receiptFile = state.receiptImage;
    if (receiptFile == null || !receiptFile.existsSync()) {
      state = state.copyWith(
        isReceiptUploading: false,
        receiptUploadProgress: 0,
        receiptUploadError: () =>
            'صورة الإيصال غير متوفرة، يرجى اختيارها مجدداً.',
      );
      return false;
    }

    _uploadCancelToken?.cancel('Superseded receipt upload');
    final uploadToken = CancelToken();
    _uploadCancelToken = uploadToken;
    state = state.copyWith(
      isReceiptUploading: true,
      receiptUploadProgress: 0,
      receiptUploadError: () => null,
    );

    final uploadFuture = _performReceiptUpload(receiptFile, uploadToken);
    _receiptUploadFuture = uploadFuture;
    try {
      return await uploadFuture;
    } finally {
      if (identical(_receiptUploadFuture, uploadFuture)) {
        _receiptUploadFuture = null;
      }
    }
  }

  Future<bool> _performReceiptUpload(File file, CancelToken token) async {
    try {
      final upload = await _paymentMethodsRepo.uploadReceipt(
        filePath: file.path,
        cancelToken: token,
        onSendProgress: (sent, total) {
          if (_disposed ||
              token.isCancelled ||
              !identical(_uploadCancelToken, token) ||
              total <= 0 ||
              state.receiptImage?.path != file.path) {
            return;
          }
          state = state.copyWith(
            receiptUploadProgress: (sent / total).clamp(0.0, 1.0).toDouble(),
          );
        },
      );

      if (_disposed ||
          token.isCancelled ||
          !identical(_uploadCancelToken, token) ||
          state.receiptImage?.path != file.path) {
        await _paymentMethodsRepo.deleteUnconsumedReceipt(upload.uploadId);
        return false;
      }

      state = state.copyWith(
        receiptUploadId: () => upload.uploadId,
        receiptImageUrl: () => upload.url,
        isReceiptUploading: false,
        receiptUploadProgress: 1,
        receiptUploadError: () => null,
      );
      return true;
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) return false;
      if (_disposed ||
          token.isCancelled ||
          !identical(_uploadCancelToken, token) ||
          state.receiptImage?.path != file.path) {
        return false;
      }

      debugPrint('[CheckoutFlowNotifier.uploadReceipt] $error');
      state = state.copyWith(
        isReceiptUploading: false,
        receiptUploadProgress: 0,
        receiptUploadError: () => ApiErrorUtils.toMessage(error),
      );
      return false;
    } finally {
      if (identical(_uploadCancelToken, token)) {
        _uploadCancelToken = null;
        if (!_disposed && state.isReceiptUploading) {
          state = state.copyWith(isReceiptUploading: false);
        }
      }
    }
  }

  /// تسجيل ملاحظات على الطلب
  void setOrderNotes(String notes) {
    state = state.copyWith(orderNotes: notes);
  }

  void setCustomCoordinationAccepted(bool accepted) {
    state = state.copyWith(customCoordinationAccepted: accepted);
  }

  /// تصفير حالة الدفع بالكامل
  void reset() {
    _uploadCancelToken?.cancel('CheckoutFlowNotifier reset');
    _uploadCancelToken = null;
    state = const CheckoutState();
  }

  /// إرسال وتأكيد الطلب المالي مع الحماية التامة من التكرار والنقر المزدوج وإعادة استخدام الإيصال المرفوع عند إعادة المحاولة
  Future<OrderModel?> submitCheckout({
    required CartState cart,
    required CartQuoteState quote,
    required ShippingAddress address,
    required ContactInfoModel contact,
    WalletTransferAccount? walletAccount,
    String? customIdempotencyKey,
  }) async {
    // 1. حارس فوري مانع للنقر المزدوج (Double-Submission Guard)
    if (state.isSubmitting) return null;

    // 2. التحقق من اكتمال السلة والعنوان والتواصل
    if (cart.isEmpty) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () => 'السلة فارغة، لا يمكن إتمام الشراء.',
      );
      return null;
    }

    if (address.isEmpty) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () => 'يرجى تحديد عنوان توصيل صالح قبل إتمام الطلب.',
      );
      return null;
    }

    final addressId = int.tryParse(address.id.trim());
    if (addressId == null || addressId <= 0) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () => 'معرف عنوان التوصيل غير صالح.',
      );
      return null;
    }

    if (contact.isEmpty) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () => 'يرجى استكمال بيانات التواصل (رقم الهاتف).',
      );
      return null;
    }

    final itemsKey = CartQuoteNotifier.buildItemsKey(cart.items);
    if (!quote.matchesContext(addressId: addressId, itemsKey: itemsKey)) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () =>
            'عرض السعر غير محدث أو لا يطابق السلة والعنوان الحاليين.',
      );
      return null;
    }

    final isCustomCoordination = quote.isCustomCoordination;
    if (isCustomCoordination && !state.customCoordinationAccepted) {
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        errorMessage: () => 'يرجى الموافقة على أن تتواصل الإدارة معك لتحديد رسوم التوصيل إلى منطقتك.',
      );
      return null;
    }
    final paymentMethodsState = ref.read(paymentMethodsProvider);

    // 3. التحقق من أهلية الدفع عند الاستلام ومن وجود حسابات محافظ حقيقية عند الدفع بالمحفظة
    if (!state.isWalletPayment) {
      final codAllowed =
          quote.cashOnDeliveryAllowed &&
          (!paymentMethodsState.isLoaded || paymentMethodsState.isCodAllowed);
      if (!codAllowed) {
        final reason =
            quote.codDisabledReason ??
            paymentMethodsState.codDisabledReason ??
            'الدفع عند الاستلام غير متاح لهذا الحساب حالياً، يرجى الدفع عبر المحفظة الإلكترونية.';
        state = state.copyWith(
          submissionStatus: CheckoutSubmissionStatus.failed,
          errorMessage: () => reason,
        );
        return null;
      }
    } else {
      final accounts = paymentMethodsState.walletAccounts;
      WalletTransferAccount? resolvedAccount = walletAccount;
      if (resolvedAccount == null && accounts.isNotEmpty) {
        final idx = state.selectedWalletAccountIndex;
        resolvedAccount = (idx >= 0 && idx < accounts.length)
            ? accounts[idx]
            : accounts.first;
      }

      if (resolvedAccount == null) {
        state = state.copyWith(
          submissionStatus: CheckoutSubmissionStatus.failed,
          errorMessage: () =>
              paymentMethodsState.walletDisabledReason ??
              'لا توجد محافظ إلكترونية نشطة متاحة حالياً.',
        );
        return null;
      }
      walletAccount = resolvedAccount;

      if (!isCustomCoordination && !state.hasReceipt) {
        state = state.copyWith(
          submissionStatus: CheckoutSubmissionStatus.failed,
          errorMessage: () => 'يرجى إرفاق صورة سند التحويل البنكي.',
        );
        return null;
      }
    }

    // 4. تثبيت مفتاح منع التكرار المالي للاحتفاظ به أثناء إعادة المحاولة
    final idempotencyKey =
        customIdempotencyKey ?? state.activeIdempotencyKey ?? const Uuid().v4();

    state = state.copyWith(
      submissionStatus: CheckoutSubmissionStatus.submitting,
      activeIdempotencyKey: () => idempotencyKey,
      errorMessage: () => null,
    );

    var orderPostStarted = false;

    try {
      // 5. رفع صورة الإيصال عبر المسار الخاص المعزول (فقط في التغطية القياسية، ومع إعادة استخدام upload_id عند إعادة المحاولة)
      String? uploadedReceiptId = isCustomCoordination
          ? null
          : state.receiptUploadId;
      String? uploadedReceiptUrl = isCustomCoordination
          ? null
          : state.receiptImageUrl;

      if (state.isWalletPayment &&
          !isCustomCoordination &&
          (uploadedReceiptId == null || uploadedReceiptId.isEmpty)) {
        final didUploadReceipt = await uploadReceipt();
        if (!didUploadReceipt) {
          state = state.copyWith(
            submissionStatus: CheckoutSubmissionStatus.failed,
            errorMessage: () =>
                state.receiptUploadError ??
                'تعذر رفع إيصال الدفع. أعد المحاولة قبل تأكيد الطلب.',
          );
          return null;
        }
        uploadedReceiptId = state.receiptUploadId;
        uploadedReceiptUrl = state.receiptImageUrl;
      }

      // 6. تجهيز بنود الطلب
      final quoteItems = CartQuoteNotifier.serializeCartItems(cart.items);

      final backendPaymentMethod = state.isWalletPayment
          ? 'wallet'
          : 'cash_on_delivery';

      final Map<String, dynamic>? backendWalletAccount =
          (state.isWalletPayment && walletAccount != null)
          ? walletAccount.toWalletAccountPayload()
          : null;

      final selectedDelivery = quote.selectedDeliveryType;

      // 7. الإرسال إلى المستودع المعتمد
      orderPostStarted = true;
      final order = await _ordersRepo.submitCheckout(
        addressId: addressId,
        items: quoteItems,
        paymentMethod: backendPaymentMethod,
        couponCode: quote.couponCode,
        shippingOptionId: isCustomCoordination
            ? null
            : (quote.shippingOptionId ??
                  quote.quote?.selectedShippingOption?.id),
        deliveryTypeCode: isCustomCoordination
            ? null
            : (quote.deliveryTypeCode ?? selectedDelivery?.code),
        deliveryTypeId: isCustomCoordination
            ? null
            : (quote.deliveryTypeId ??
                  ((selectedDelivery != null &&
                          selectedDelivery.deliveryTypeId > 0)
                      ? selectedDelivery.deliveryTypeId
                      : null)),
        walletAccount: backendWalletAccount,
        receiptUploadId: (!isCustomCoordination && state.isWalletPayment)
            ? uploadedReceiptId
            : null,
        receiptImageUrl: (!isCustomCoordination && state.isWalletPayment)
            ? uploadedReceiptUrl
            : null,
        notes: state.orderNotes.isNotEmpty ? state.orderNotes : null,
        idempotencyKey: idempotencyKey,
      );

      if (_disposed) return null;

      // 8. النجاح: تحديث الحالة وتفريغ السلة وإضافة الطلب لقائمة الطلبات
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.success,
        createdOrder: () => order,
        activeIdempotencyKey: () => null,
        receiptImage: () => null,
        receiptUploadId: () => null,
        receiptImageUrl: () => null,
        orderNotes: '',
      );

      ref.read(ordersProvider.notifier).addOrder(order);
      ref.read(cartProvider.notifier).clearCart();

      return order;
    } catch (e) {
      if (_disposed) return null;
      debugPrint('[CheckoutFlowNotifier.submitCheckout] error: $e');

      final shouldResetInvalidatedReceipt =
          orderPostStarted && _isReceiptUploadInvalidatedError(e);
      final localFileExists =
          state.receiptImage != null && state.receiptImage!.existsSync();

      // إذا رفض الخادم الإيصال المؤقت (منتهي أو مستهلك أو محذوف)، نصفّر معرفه
      // ونحتفظ بالصورة المحلية إن وجدت ومفتاح Idempotency لإعادة الرفع في المحاولة التالية.
      state = state.copyWith(
        submissionStatus: CheckoutSubmissionStatus.failed,
        receiptImage: shouldResetInvalidatedReceipt && !localFileExists
            ? () => null
            : null,
        receiptUploadId: shouldResetInvalidatedReceipt ? () => null : null,
        receiptImageUrl: shouldResetInvalidatedReceipt ? () => null : null,
        errorMessage: () => ApiErrorUtils.toMessage(e),
      );
      return null;
    }
  }

  static bool _isReceiptUploadInvalidatedError(Object error) {
    final resolved = (error is DioException && error.error != null)
        ? error.error!
        : error;

    if (resolved is ValidationException) {
      if (resolved.hasErrorFor('receipt_image_url') ||
          resolved.hasErrorFor('receipt_upload_id')) {
        return true;
      }
      final raw = resolved.rawResponse;
      if (raw is Map && raw['errors'] is Map) {
        final errors = raw['errors'] as Map;
        if (errors.containsKey('receipt_image_url') ||
            errors.containsKey('receipt_upload_id')) {
          return true;
        }
      }
      return _matchesReceiptInvalidMessage(resolved.combinedErrorMessage);
    }

    if (error is DioException) {
      final status = error.response?.statusCode;
      final data = error.response?.data;
      if (status == 422 && data is Map) {
        final errors = data['errors'];
        if (errors is Map &&
            (errors.containsKey('receipt_image_url') ||
                errors.containsKey('receipt_upload_id'))) {
          return true;
        }
        final msg = data['message']?.toString() ?? '';
        return _matchesReceiptInvalidMessage(msg);
      }
    }

    return false;
  }

  static bool _matchesReceiptInvalidMessage(String message) {
    final lower = message.toLowerCase();
    return lower.contains('انتهت صلاحية رفع سند التحويل') ||
        lower.contains('تم استخدامه مسبقاً في طلب آخر') ||
        lower.contains('غير مسجل كملف رفع معتمد') ||
        lower.contains('ملف سند التحويل غير موجود') ||
        lower.contains('receipt_upload_id') ||
        lower.contains('receipt_image_url');
  }
}

/// موفر تدفق إتمام الشراء والدفع الرئيسي [checkoutFlowProvider]
final checkoutFlowProvider =
    NotifierProvider<CheckoutFlowNotifier, CheckoutState>(
      CheckoutFlowNotifier.new,
    );

/// موفر حالة جاري الإرسال
final isCheckoutSubmittingProvider = Provider<bool>((ref) {
  return ref.watch(checkoutFlowProvider).isSubmitting;
});
