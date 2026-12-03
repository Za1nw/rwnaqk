/// نقاط نهاية إتمام الشراء وطرق الدفع ورفع إيصالات التحويل الخاصة بالعميل [CheckoutEndpoints]
class CheckoutEndpoints {
  CheckoutEndpoints._();

  /// جلب طرق الدفع المتاحة وحسابات المحافظ الإلكترونية النشطة للعميل
  ///
  /// - الطريقة: **GET**
  /// - المسار: `/api/v1/customer/payment-methods`
  static const String paymentMethods = '/api/v1/customer/payment-methods';

  /// رفع إيصال تحويل مالي مؤقت في القرص الخاص المعزول للعميل
  ///
  /// - الطريقة: **POST** (Multipart / Form-Data)
  /// - المسار: `/api/v1/customer/receipts`
  /// - الحقل: `image` (ملف صورة الإيصال)
  /// - الاستجابة: `{ url, upload_id, id }`
  static const String customerReceipts = '/api/v1/customer/receipts';

  /// حذف إيصال تحويل مؤقت غير مستهلك يخص العميل
  ///
  /// - الطريقة: **DELETE**
  /// - المسار: `/api/v1/customer/receipts/{ulid}`
  static String destroyCustomerReceipt(String ulid) =>
      '/api/v1/customer/receipts/$ulid';
}
