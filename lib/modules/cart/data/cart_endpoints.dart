/// نقاط نهاية حساب تسعيرة السلة والكوبونات والخصومات [CartEndpoints]
class CartEndpoints {
  CartEndpoints._();

  /// حساب التسعيرة السيرفرية الدقيقة للسلة (Server-side Quote)
  /// 
  /// - الطريقة: **POST**
  /// - المسار: `/api/v1/customer/cart/quote`
  /// - الوصف: حساب مجاميع السلة المعتمدة من الخادم وتشمل أسعار المنتجات المحدثة،
  ///   الضرائب، تكلفة الشحن، والخصومات المطبقة.
  /// - جسم الطلب (Body):
  ///   - `address_id`: معرف عنوان الشحن المحدد لحساب التكلفة
  ///   - `items`: مصفوفة عناصر السلة مع `product_id`, `product_variation_id`, `qty`
  ///   - `coupon_code`: كود الخصم (اختياري)
  ///   - `delivery_type_id` / `delivery_type_code` / `shipping_option_id`: نوع التوصيل المختار
  static const String cartQuote = '/api/v1/customer/cart/quote';

  /// فحص وصلاحية كود قسيمة الشراء / الكوبون
  ///
  /// - الطريقة: **POST**
  /// - المسار: `/api/v1/customer/cart/validate-coupon`
  /// - جسم الطلب (Body):
  ///   - `coupon_code`: كود الكوبون
  ///   - `subtotal`: إجمالي قيمة المنتجات
  static const String validateCoupon = '/api/v1/customer/cart/validate-coupon';
}
