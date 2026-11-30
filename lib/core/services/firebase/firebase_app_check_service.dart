import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_interceptor.dart';

/// خدمة التحقق من سلامة التطبيق Firebase App Check
/// تدعم الحماية عبر Play Integrity على أندرويد و DeviceCheck على iOS
/// مع دعم Debug Provider أثناء بيئة التطوير لتجنب حظر الاختبارات
class FirebaseAppCheckService {
  FirebaseAppCheckService([this._appCheck]);

  static FirebaseAppCheckService? _instance;

  static FirebaseAppCheckService get instance =>
      _instance ??= FirebaseAppCheckService();

  @visibleForTesting
  static set instance(FirebaseAppCheckService value) => _instance = value;

  final FirebaseAppCheck? _appCheck;

  FirebaseAppCheck get appCheck => _appCheck ?? FirebaseAppCheck.instance;

  bool _isActivated = false;

  /// حالة تفعيل App Check لمنع التكرار
  bool get isActivated => _isActivated;

  /// تهيئة وتفعيل App Check
  Future<void> initialize() async {
    if (_isActivated) return;

    try {
      await appCheck.activate(
        // على Android: استخدام Debug Provider في وضع التطوير و Play Integrity في الإنتاج
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        // على Apple (iOS): استخدام Debug Provider في التطوير و DeviceCheck في الإنتاج
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleDeviceCheckProvider(),
      );

      _isActivated = true;
      debugPrint('[FirebaseAppCheck] Activated successfully');
    } catch (e) {
      _isActivated = false;
      debugPrint('[FirebaseAppCheck] Activation failed: $e');
      rethrow;
    }
  }

  /// الحصول على توكن App Check الحالي
  /// يمكن إرساله لسيرفر الباك إند المخصص للتحقق من هوية التطبيق
  Future<String?> getToken({bool forceRefresh = false}) async {
    try {
      final token = await appCheck.getToken(forceRefresh);
      if (token != null && token.isNotEmpty) {
        debugPrint('[FirebaseAppCheck] Token acquired successfully');
      }
      return token;
    } catch (e) {
      debugPrint('[FirebaseAppCheck] Failed to get token: $e');
      return null;
    }
  }

  /// إنشاء اعتراض لـ Dio لحقن رأس `X-Firebase-AppCheck` وإعادة المحاولة الذكية
  Interceptor createDioInterceptor([Dio? dio]) {
    return FirebaseAppCheckInterceptor(
      appCheckService: this,
      dio: dio ?? Dio(),
    );
  }
}
