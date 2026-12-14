import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/models/orders_state.dart';

/// هذا الملف مسؤول عن منطق البيانات الخاص بمنظومة الطلبات.
class OrdersService {
  /// قائمة طلبات تجريبية بأحدث البيانات والمنتجات
  List<OrderModel> seedMockOrders() {
    return [
      OrderModel(
        id: 'ORD-10241',
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
        total: 24500,
        itemsCount: 3,
        status: 'shipped',
        addressLine: 'صنعاء - حدة، شارع الستين',
        deliveryName: 'أحمد الحكيمي',
        deliveryPhone: '+967 770 245 819',
        details: const OrderDetailsModel(
          items: [
            OrderDetailsItem(
              title: 'هودي كلاسيكي مخملي راقي',
              subtitle: 'أسود ملكي، XL',
              quantity: 1,
              unitPrice: 12000,
            ),
            OrderDetailsItem(
              title: 'حذاء سنيكرز جلدي عصري',
              subtitle: 'أبيض ناصع، 42',
              quantity: 1,
              unitPrice: 8000,
            ),
            OrderDetailsItem(
              title: 'قبعة كاجوال مطرزة',
              subtitle: 'رمادي داكن',
              quantity: 1,
              unitPrice: 4500,
            ),
          ],
          subtotal: 24500,
          shippingFee: 0,
          shippingMethodKey: Tk.cartShippingExpressTitle,
          paymentMethodKey: Tk.cartPaymentCodTitle,
          deliveryName: 'أحمد الحكيمي',
          deliveryPhone: '+967 770 245 819',
          addressLine: 'صنعاء - حدة، شارع الستين، بالقرب من مركز الكميم',
        ),
      ),
      OrderModel(
        id: 'ORD-10228',
        createdAt: DateTime.now().subtract(const Duration(hours: 18)),
        total: 18000,
        itemsCount: 2,
        status: 'pending',
        addressLine: 'عدن - خور مكسر',
        deliveryName: 'أحمد الحكيمي',
        deliveryPhone: '+967 770 245 819',
        details: const OrderDetailsModel(
          items: [
            OrderDetailsItem(
              title: 'فستان سهرة كريب مطرز',
              subtitle: 'عنابي ملكي، M',
              quantity: 1,
              unitPrice: 15000,
            ),
            OrderDetailsItem(
              title: 'حقيبة كلاتش مخملية',
              subtitle: 'ذهبي فاخر',
              quantity: 1,
              unitPrice: 3000,
            ),
          ],
          subtotal: 18000,
          shippingFee: 0,
          shippingMethodKey: Tk.cartShippingStandardTitle,
          paymentMethodKey: Tk.cartPaymentCodTitle,
          deliveryName: 'أحمد الحكيمي',
          deliveryPhone: '+967 770 245 819',
          addressLine: 'عدن - خور مكسر، حي السفارات',
        ),
      ),
      OrderModel(
        id: 'ORD-10212',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        total: 19500,
        itemsCount: 1,
        status: 'delivered',
        addressLine: 'تعز - شارع جمال',
        deliveryName: 'أحمد الحكيمي',
        deliveryPhone: '+967 770 245 819',
        details: const OrderDetailsModel(
          items: [
            OrderDetailsItem(
              title: 'حقيبة يد جلدية فاخرة رَوْنَقُك',
              subtitle: 'بني عسلي طبيعي',
              quantity: 1,
              unitPrice: 19500,
            ),
          ],
          subtotal: 19500,
          shippingFee: 0,
          shippingMethodKey: Tk.cartShippingStandardTitle,
          paymentMethodKey: Tk.cartPaymentWalletTitle,
          deliveryName: 'أحمد الحكيمي',
          deliveryPhone: '+967 770 245 819',
          addressLine: 'تعز - شارع جمال، مجمع السلام التجاري',
        ),
      ),
      OrderModel(
        id: 'ORD-10188',
        createdAt: DateTime.now().subtract(const Duration(days: 6)),
        total: 15500,
        itemsCount: 2,
        status: 'canceled',
        addressLine: 'صنعاء - الصافية',
        details: const OrderDetailsModel(
          items: [
            OrderDetailsItem(
              title: 'تيشيرت قطن ممشط فاخر',
              subtitle: 'كحلي داكن، L',
              quantity: 2,
              unitPrice: 7000,
            ),
          ],
          subtotal: 14000,
          shippingFee: 1500,
          shippingMethodKey: Tk.cartShippingStandardTitle,
          paymentMethodKey: Tk.cartPaymentCodTitle,
          deliveryName: 'أحمد الحكيمي',
          deliveryPhone: '+967 770 245 819',
          addressLine: 'صنعاء - الصافية، جوار حديقة السبعين',
        ),
      ),
    ];
  }

  /// فلترة الطلبات حسب التبويب المختار
  List<OrderModel> filterOrders({
    required List<OrderModel> orders,
    required OrdersFilter filter,
  }) {
    switch (filter) {
      case OrdersFilter.all:
        return orders;
      case OrdersFilter.active:
        return orders
            .where(
              (o) =>
                  o.status != 'delivered' &&
                  !AppOrderUtils.isCancelled(o.status),
            )
            .toList();
      case OrdersFilter.delivered:
        return orders.where((e) => e.status == 'delivered').toList();
      case OrdersFilter.canceled:
        return orders
            .where((e) => AppOrderUtils.isCancelled(e.status))
            .toList();
    }
  }

  /// بناء خطوات التتبع الزمني للعميل (4 مراحل واضحة ومبسطة بعيداً عن تفاصيل الإدارة الداخلية)
  List<OrderStatusStep> buildTrackingSteps(OrderModel order) {
    final serverTimeline = order.details?.timeline ?? const [];

    DateTime? findStageTime(Set<String> stageKeys) {
      for (final entry in serverTimeline) {
        final key = entry.statusTo.trim().toLowerCase();
        if (stageKeys.contains(key) && entry.createdAt != null) {
          return entry.createdAt;
        }
      }
      return null;
    }

    final normalized = order.status.trim().toLowerCase();
    final receivedTime =
        findStageTime(const {
          'pending_coordination',
          'order_placed',
          'pending',
        }) ??
        order.createdAt;

    if (normalized == 'cancelled' || normalized == 'canceled') {
      return [
        OrderStatusStep(
          key: 'order_placed',
          title: 'تم استلام الطلب',
          subtitle: 'تم استلام طلبك بنجاح',
          time: receivedTime,
        ),
        OrderStatusStep(
          key: 'cancelled',
          title: 'تم إلغاء الطلب',
          subtitle: 'تم إلغاء الطلب من قبل العميل أو النظام',
          time: findStageTime(const {'cancelled', 'canceled'}),
        ),
      ];
    }

    if (normalized == 'returned') {
      return [
        OrderStatusStep(
          key: 'order_placed',
          title: 'تم استلام الطلب',
          subtitle: 'تم استلام طلبك بنجاح',
          time: receivedTime,
        ),
        OrderStatusStep(
          key: 'returned',
          title: 'تم إرجاع الطلب',
          subtitle: 'تم تسجيل إرجاع الطلب',
          time: findStageTime(const {'returned'}),
        ),
      ];
    }

    return [
      OrderStatusStep(
        key: 'order_placed',
        title: 'تم استلام الطلب',
        subtitle: normalized == 'pending_coordination'
            ? 'تم استلام طلبك وجاري تأكيد تفاصيل التوصيل'
            : 'تم استلام طلبك بنجاح وجاري مراجعته',
        time: receivedTime,
      ),
      OrderStatusStep(
        key: 'processing',
        title: 'تجهيز الطلب',
        subtitle: 'جاري تأكيد وتجهيز طلبك للشحن',
        time: findStageTime(const {'confirmed', 'processing', 'packed'}),
      ),
      OrderStatusStep(
        key: 'shipped',
        title: 'في الطريق',
        subtitle: 'خرج طلبك مع المندوب وهو في طريقه إليك',
        time: findStageTime(const {'shipped'}),
      ),
      OrderStatusStep(
        key: 'delivered',
        title: 'تم التسليم',
        subtitle: 'تم تسليم الطلب بنجاح',
        time: findStageTime(const {'delivered'}),
      ),
    ];
  }

  /// بناء تفاصيل الطلب الاحتياطية في حال لم تُجلب تفاصيل الخادم بعد (دون أي بيانات تواصل وهمية)
  OrderDetailsModel buildOrderDetails(OrderModel order) {
    if (order.details != null) {
      return order.details!;
    }

    return OrderDetailsModel(
      items: [
        OrderDetailsItem(
          title: 'طلب رقم ${order.id}',
          subtitle: '',
          quantity: order.itemsCount,
          unitPrice:
              order.total / (order.itemsCount <= 0 ? 1 : order.itemsCount),
        ),
      ],
      subtotal: order.total,
      shippingFee: 0,
      shippingMethodKey: '',
      paymentMethodKey: order.paymentMethod ?? '',
      deliveryName: order.deliveryName ?? '',
      deliveryPhone: order.deliveryPhone ?? '',
      addressLine: order.addressLine ?? '',
      orderId: order.orderId,
      orderGroupId: order.orderGroupId,
      orderCode: order.orderCode,
      deliveryStatus: order.status,
      paymentStatus: order.paymentStatus,
    );
  }
}
