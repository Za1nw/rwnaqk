import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';

/// خدمة التحليلات المعتمدة على Firebase Analytics
/// تتوافق مع معايير الخصوصية والأمان ولا تسجل أي بيانات حساسة أو شخصية (PII).
class FirebaseAnalyticsService {
  FirebaseAnalyticsService([this._analytics]);

  static FirebaseAnalyticsService? _instance;

  static FirebaseAnalyticsService get instance =>
      _instance ??= FirebaseAnalyticsService();

  @visibleForTesting
  static set instance(FirebaseAnalyticsService value) => _instance = value;

  final FirebaseAnalytics? _analytics;

  FirebaseAnalytics get analytics => _analytics ?? FirebaseAnalytics.instance;

  /// مراقب التنقل التلقائي للشاشات
  FirebaseAnalyticsObserver get observer =>
      FirebaseAnalyticsObserver(analytics: analytics);

  /// تسجيل مشاهدة شاشة محددة
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {
    try {
      await analytics.logScreenView(
        screenName: screenName,
        screenClass: screenClass,
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log screen view: $e');
    }
  }

  /// تسجيل حدث عرض تفاصيل منتج
  Future<void> logViewItem({
    required String itemId,
    required String itemName,
    String? itemCategory,
    double? price,
    String? currency = 'SAR',
  }) async {
    try {
      await analytics.logViewItem(
        currency: currency,
        value: price,
        items: [
          AnalyticsEventItem(
            itemId: itemId,
            itemName: itemName,
            itemCategory: itemCategory,
            price: price,
          ),
        ],
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log view_item: $e');
    }
  }

  /// تسجيل إضافة منتج للسلة
  Future<void> logAddToCart({
    required String itemId,
    required String itemName,
    String? itemCategory,
    int quantity = 1,
    double? price,
    String? currency = 'SAR',
  }) async {
    try {
      await analytics.logAddToCart(
        currency: currency,
        value: price != null ? price * quantity : null,
        items: [
          AnalyticsEventItem(
            itemId: itemId,
            itemName: itemName,
            itemCategory: itemCategory,
            quantity: quantity,
            price: price,
          ),
        ],
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log add_to_cart: $e');
    }
  }

  /// تسجيل إزالة منتج من السلة
  Future<void> logRemoveFromCart({
    required String itemId,
    required String itemName,
    String? itemCategory,
    int quantity = 1,
    double? price,
    String? currency = 'SAR',
  }) async {
    try {
      await analytics.logRemoveFromCart(
        currency: currency,
        value: price != null ? price * quantity : null,
        items: [
          AnalyticsEventItem(
            itemId: itemId,
            itemName: itemName,
            itemCategory: itemCategory,
            quantity: quantity,
            price: price,
          ),
        ],
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log remove_from_cart: $e');
    }
  }

  /// تسجيل بدء عملية الشراء وإتمام الطلب (Checkout)
  Future<void> logBeginCheckout({
    double? value,
    String? currency = 'SAR',
    String? coupon,
    List<AnalyticsEventItem>? items,
  }) async {
    try {
      await analytics.logBeginCheckout(
        value: value,
        currency: currency,
        coupon: coupon,
        items: items,
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log begin_checkout: $e');
    }
  }

  /// تسجيل نجاح الطلب والشراء
  Future<void> logPurchase({
    required String transactionId,
    double? value,
    String? currency = 'SAR',
    double? tax,
    double? shipping,
    String? coupon,
    List<AnalyticsEventItem>? items,
  }) async {
    try {
      await analytics.logPurchase(
        transactionId: transactionId,
        value: value,
        currency: currency,
        tax: tax,
        shipping: shipping,
        coupon: coupon,
        items: items,
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log purchase: $e');
    }
  }

  /// تسجيل البحث عن منتجات
  Future<void> logSearch({required String searchTerm}) async {
    if (searchTerm.trim().isEmpty) return;
    try {
      await analytics.logSearch(
        searchTerm: searchTerm.trim(),
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log search: $e');
    }
  }

  /// تعيين معرف المستخدم (بدون بيانات شخصية مباشرة)
  Future<void> setUserId(String? userId) async {
    try {
      await analytics.setUserId(id: userId);
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to set user id: $e');
    }
  }

  /// تسجيل حدث مخصص آمن
  Future<void> logCustomEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    try {
      await analytics.logEvent(
        name: name,
        parameters: parameters,
      );
    } catch (e) {
      debugPrint('[FirebaseAnalytics] Failed to log custom event ($name): $e');
    }
  }
}
