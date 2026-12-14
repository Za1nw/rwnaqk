import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';

class OrderModel {
  final String id;
  final int? orderId;
  final int? orderGroupId;
  final String? orderCode;
  final DateTime createdAt;
  final double total;
  final int itemsCount;

  /// حالات Laravel المعتمدة: pending_coordination, order_placed, confirmed, processing, packed, shipped, delivered, cancelled, returned
  final String status;
  final String? paymentStatus;
  final String? paymentMethod;
  final String? receiptStatus;
  final String? receiptRejectionReason;

  String? get effectiveReceiptStatus => details?.receiptStatus ?? receiptStatus;
  String? get effectiveReceiptRejectionReason => details != null
      ? details!.receiptRejectionReason
      : receiptRejectionReason;

  /// Optional
  final String? addressLine;
  final String? deliveryName;
  final String? deliveryPhone;
  final OrderDetailsModel? details;

  const OrderModel({
    required this.id,
    this.orderId,
    this.orderGroupId,
    this.orderCode,
    required this.createdAt,
    required this.total,
    required this.itemsCount,
    required this.status,
    this.paymentStatus,
    this.paymentMethod,
    this.receiptStatus,
    this.receiptRejectionReason,
    this.addressLine,
    this.deliveryName,
    this.deliveryPhone,
    this.details,
  });

  /// المعرّف المعتمد لعمليات API (`order_code` أو `order_id` أو `id`)
  String get apiOrderId {
    if (orderId != null && orderId! > 0) return orderId.toString();
    if (orderCode != null && orderCode!.trim().isNotEmpty) {
      return orderCode!.trim();
    }
    return id;
  }

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawTotal = json['total'] ?? json['total_amount'] ?? 0;
    final totalParsed = rawTotal is num
        ? rawTotal.toDouble()
        : double.tryParse(rawTotal.toString()) ?? 0.0;

    DateTime parsedDate;
    if (json['created_at'] is String) {
      parsedDate =
          DateTime.tryParse(json['created_at'] as String) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final hasDetailsPayload =
        json['details'] is Map ||
        json['items'] is List ||
        json['timeline'] is List;

    return OrderModel(
      id: (json['id'] ?? json['order_code'] ?? '').toString(),
      orderId: int.tryParse(json['order_id']?.toString() ?? ''),
      orderGroupId: int.tryParse(json['order_group_id']?.toString() ?? ''),
      orderCode: json['order_code']?.toString(),
      createdAt: parsedDate,
      total: totalParsed,
      itemsCount: json['items_count'] is int
          ? json['items_count'] as int
          : (json['order_items'] is List
                ? (json['order_items'] as List).length
                : 1),
      status: (json['delivery_status'] ?? json['status'] ?? 'order_placed')
          .toString(),
      paymentStatus: json['payment_status']?.toString(),
      paymentMethod: json['payment_method']?.toString(),
      receiptStatus: json['receipt_status']?.toString(),
      receiptRejectionReason: json['receipt_rejection_reason']?.toString(),
      addressLine:
          json['address_line']?.toString() ??
          json['shipping_address']?.toString(),
      deliveryName: json['delivery_name']?.toString(),
      deliveryPhone: json['delivery_phone']?.toString(),
      details: hasDetailsPayload ? OrderDetailsModel.fromJson(json) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      if (orderId != null) 'order_id': orderId,
      if (orderGroupId != null) 'order_group_id': orderGroupId,
      if (orderCode != null) 'order_code': orderCode,
      'created_at': createdAt.toIso8601String(),
      'total': total,
      'items_count': itemsCount,
      'status': status,
      if (paymentStatus != null) 'payment_status': paymentStatus,
      if (paymentMethod != null) 'payment_method': paymentMethod,
      if (receiptStatus != null) 'receipt_status': receiptStatus,
      if (receiptRejectionReason != null)
        'receipt_rejection_reason': receiptRejectionReason,
      if (addressLine != null) 'address_line': addressLine,
      if (deliveryName != null) 'delivery_name': deliveryName,
      if (deliveryPhone != null) 'delivery_phone': deliveryPhone,
    };
  }

  OrderModel copyWith({
    String? id,
    int? orderId,
    int? orderGroupId,
    String? orderCode,
    DateTime? createdAt,
    double? total,
    int? itemsCount,
    String? status,
    String? paymentStatus,
    String? paymentMethod,
    String? addressLine,
    String? deliveryName,
    String? deliveryPhone,
    OrderDetailsModel? details,
  }) {
    return OrderModel(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      orderGroupId: orderGroupId ?? this.orderGroupId,
      orderCode: orderCode ?? this.orderCode,
      createdAt: createdAt ?? this.createdAt,
      total: total ?? this.total,
      itemsCount: itemsCount ?? this.itemsCount,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      receiptStatus: details?.receiptStatus ?? receiptStatus,
      receiptRejectionReason: details != null
          ? details.receiptRejectionReason
          : receiptRejectionReason,
      addressLine: addressLine ?? this.addressLine,
      deliveryName: deliveryName ?? this.deliveryName,
      deliveryPhone: deliveryPhone ?? this.deliveryPhone,
      details: details ?? this.details,
    );
  }
}

class OrderStatusStep {
  final String key; // pending/confirmed/shipped/delivered/canceled...
  final String title;
  final String? subtitle;
  final DateTime? time;

  const OrderStatusStep({
    required this.key,
    required this.title,
    this.subtitle,
    this.time,
  });
}
