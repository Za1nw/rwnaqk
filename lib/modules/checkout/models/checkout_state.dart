import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';

/// حالات إرسال وتأكيد الطلب المالي
enum CheckoutSubmissionStatus {
  /// في وضع الاستعداد
  idle,

  /// جاري معالجة وتأكيد الطلب مع خادم Laravel
  submitting,

  /// تم اعتماد الطلب بنجاح وخصم المخزون
  success,

  /// فشل اعتماد الطلب (خطأ تحقق، انقطاع اتصال، نفاذ كمية)
  failed,
}

/// حالة إتمام الشراء والدفع غير القابلة للتغيير المباشر (Immutable Checkout Flow State)
@immutable
class CheckoutState {
  const CheckoutState({
    this.paymentMethodId = 'cod',
    this.selectedWalletAccountIndex = 0,
    this.receiptImage,
    this.receiptUploadId,
    this.receiptImageUrl,
    this.isReceiptUploading = false,
    this.receiptUploadProgress = 0,
    this.receiptUploadError,
    this.orderNotes = '',
    this.customCoordinationAccepted = false,
    this.submissionStatus = CheckoutSubmissionStatus.idle,
    this.activeIdempotencyKey,
    this.createdOrder,
    this.errorMessage,
  });

  /// طريقة الدفع المختارة: 'cod' (عند الاستلام) أو 'wallet' (محفظة إلكترونية)
  final String paymentMethodId;

  /// مؤشر المحفظة/الشركة المختارة من القائمة القادمة من السيرفر
  final int selectedWalletAccountIndex;

  /// ملف صورة سند التحويل البنكي
  final File? receiptImage;

  /// المعرف الفريد للإيصال المرفوع إلى `/api/v1/customer/receipts` (ULID)
  final String? receiptUploadId;

  /// الرابط المعزول لسند التحويل المؤقت
  final String? receiptImageUrl;

  /// حالة رفع الإيصال فور اختياره
  final bool isReceiptUploading;

  /// نسبة تقدم رفع الإيصال من 0 إلى 1
  final double receiptUploadProgress;

  /// رسالة آمنة عند فشل رفع الإيصال
  final String? receiptUploadError;

  /// ملاحظات العميل للمندوب
  final String orderNotes;

  /// موافقة العميل على متابعة الطلب بتنسيق خاص مع الإدارة بشأن رسوم التوصيل.
  final bool customCoordinationAccepted;

  /// حالة الإرسال الحالية
  final CheckoutSubmissionStatus submissionStatus;

  /// مفتاح منع التكرار المالي المستقر لعملية الشراء
  final String? activeIdempotencyKey;

  /// كائن الطلب المعتمد عند النجاح
  final OrderModel? createdOrder;

  /// رسالة الخطأ في حال الفشل
  final String? errorMessage;

  /// هل الطلب قيد المعالجة والإرسال؟
  bool get isSubmitting =>
      submissionStatus == CheckoutSubmissionStatus.submitting;

  /// هل تم اعتماد الطلب بنجاح؟
  bool get isSuccess => submissionStatus == CheckoutSubmissionStatus.success;

  /// هل فشل اعتماد الطلب؟
  bool get isFailed => submissionStatus == CheckoutSubmissionStatus.failed;

  /// هل طريقة الدفع محفظة إلكترونية؟
  bool get isWalletPayment => paymentMethodId == 'wallet';

  String get paymentMethodLabel {
    return isWalletPayment ? 'محفظة إلكترونية' : 'الدفع عند الاستلام';
  }

  /// هل تم اختيار ملف إيصال محلي أو رفعه مسبقاً؟
  bool get hasReceipt =>
      receiptImage != null ||
      (receiptUploadId != null && receiptUploadId!.isNotEmpty);

  bool get hasUploadedReceipt =>
      (receiptUploadId?.isNotEmpty ?? false) &&
      (receiptImageUrl?.isNotEmpty ?? false);

  CheckoutState copyWith({
    String? paymentMethodId,
    int? selectedWalletAccountIndex,
    File? Function()? receiptImage,
    String? Function()? receiptUploadId,
    String? Function()? receiptImageUrl,
    bool? isReceiptUploading,
    double? receiptUploadProgress,
    String? Function()? receiptUploadError,
    String? orderNotes,
    bool? customCoordinationAccepted,
    CheckoutSubmissionStatus? submissionStatus,
    String? Function()? activeIdempotencyKey,
    OrderModel? Function()? createdOrder,
    String? Function()? errorMessage,
  }) {
    return CheckoutState(
      paymentMethodId: paymentMethodId ?? this.paymentMethodId,
      selectedWalletAccountIndex:
          selectedWalletAccountIndex ?? this.selectedWalletAccountIndex,
      receiptImage: receiptImage != null ? receiptImage() : this.receiptImage,
      receiptUploadId: receiptUploadId != null
          ? receiptUploadId()
          : this.receiptUploadId,
      receiptImageUrl: receiptImageUrl != null
          ? receiptImageUrl()
          : this.receiptImageUrl,
      isReceiptUploading: isReceiptUploading ?? this.isReceiptUploading,
      receiptUploadProgress:
          receiptUploadProgress ?? this.receiptUploadProgress,
      receiptUploadError: receiptUploadError != null
          ? receiptUploadError()
          : this.receiptUploadError,
      orderNotes: orderNotes ?? this.orderNotes,
      customCoordinationAccepted:
          customCoordinationAccepted ?? this.customCoordinationAccepted,
      submissionStatus: submissionStatus ?? this.submissionStatus,
      activeIdempotencyKey: activeIdempotencyKey != null
          ? activeIdempotencyKey()
          : this.activeIdempotencyKey,
      createdOrder: createdOrder != null ? createdOrder() : this.createdOrder,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CheckoutState &&
          runtimeType == other.runtimeType &&
          paymentMethodId == other.paymentMethodId &&
          selectedWalletAccountIndex == other.selectedWalletAccountIndex &&
          receiptImage?.path == other.receiptImage?.path &&
          receiptUploadId == other.receiptUploadId &&
          receiptImageUrl == other.receiptImageUrl &&
          isReceiptUploading == other.isReceiptUploading &&
          receiptUploadProgress == other.receiptUploadProgress &&
          receiptUploadError == other.receiptUploadError &&
          orderNotes == other.orderNotes &&
          customCoordinationAccepted == other.customCoordinationAccepted &&
          submissionStatus == other.submissionStatus &&
          activeIdempotencyKey == other.activeIdempotencyKey &&
          createdOrder == other.createdOrder &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(
    paymentMethodId,
    selectedWalletAccountIndex,
    receiptImage?.path,
    receiptUploadId,
    receiptImageUrl,
    isReceiptUploading,
    receiptUploadProgress,
    receiptUploadError,
    orderNotes,
    customCoordinationAccepted,
    submissionStatus,
    activeIdempotencyKey,
    createdOrder,
    errorMessage,
  );
}
