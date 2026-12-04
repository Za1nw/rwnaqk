import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_interceptor.dart';

/// خدمة التحقق من سلامة التطبيق Firebase App Check
/// تدعم الحماية عبر Play Integrity على أندرويد و DeviceCheck على iOS
/// مع دعم Debug Provider أثناء بيئة التطوير لتجنب حظر الاختبارات
class FirebaseAppCheckService {
  FirebaseAppCheckService([this._appCheck])
      : _now = DateTime.now,
        _failureCooldown = const Duration(seconds: 5),
        _rateLimitCooldown = const Duration(seconds: 30);

  @visibleForTesting
  FirebaseAppCheckService.withConfig({
    FirebaseAppCheck? appCheck,
    DateTime Function()? now,
    Duration failureCooldown = const Duration(seconds: 5),
    Duration rateLimitCooldown = const Duration(seconds: 30),
  })  : _appCheck = appCheck, // ignore: prefer_initializing_formals
        _now = now ?? DateTime.now,
        _failureCooldown = failureCooldown, // ignore: prefer_initializing_formals
        _rateLimitCooldown = rateLimitCooldown; // ignore: prefer_initializing_formals

  static FirebaseAppCheckService? _instance;

  static FirebaseAppCheckService get instance =>
      _instance ??= FirebaseAppCheckService();

  @visibleForTesting
  static set instance(FirebaseAppCheckService value) => _instance = value;

  final FirebaseAppCheck? _appCheck;
  final DateTime Function() _now;
  final Duration _failureCooldown;
  final Duration _rateLimitCooldown;

  FirebaseAppCheck get appCheck => _appCheck ?? FirebaseAppCheck.instance;

  bool _isActivated = false;
  Future<String?>? _inFlightTokenRequest;
  Future<String?>? _inFlightForceRefreshRequest;
  DateTime? _failureCooldownUntil;
  DateTime? _rateLimitCooldownUntil;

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
  /// يوحد الطلبات المتزامنة في Future واحد ويطبق تهدئة قصيرة عند الفشل لتجنب تجاوز حد المحاولات
  Future<String?> getToken({bool forceRefresh = false}) {
    if (forceRefresh) {
      if (_inFlightForceRefreshRequest != null) {
        return _inFlightForceRefreshRequest!;
      }
      if (_isInCooldown(forceRefresh: true)) {
        return Future<String?>.value(null);
      }
      late final Future<String?> future;
      future = _fetchToken(forceRefresh: true).whenComplete(() {
        if (identical(_inFlightForceRefreshRequest, future)) {
          _inFlightForceRefreshRequest = null;
        }
      });
      _inFlightForceRefreshRequest = future;
      return future;
    }

    if (_inFlightForceRefreshRequest != null) {
      return _inFlightForceRefreshRequest!;
    }
    if (_inFlightTokenRequest != null) {
      return _inFlightTokenRequest!;
    }
    if (_isInCooldown(forceRefresh: false)) {
      return Future<String?>.value(null);
    }

    late final Future<String?> future;
    future = _fetchToken(forceRefresh: false).whenComplete(() {
      if (identical(_inFlightTokenRequest, future)) {
        _inFlightTokenRequest = null;
      }
    });
    _inFlightTokenRequest = future;
    return future;
  }

  bool _isInCooldown({required bool forceRefresh}) {
    final currentTime = _now();
    if (_rateLimitCooldownUntil != null &&
        currentTime.isBefore(_rateLimitCooldownUntil!)) {
      return true;
    }
    if (!forceRefresh &&
        _failureCooldownUntil != null &&
        currentTime.isBefore(_failureCooldownUntil!)) {
      return true;
    }
    return false;
  }

  Future<String?> _fetchToken({required bool forceRefresh}) async {
    try {
      final token = await appCheck.getToken(forceRefresh);
      if (token != null && token.isNotEmpty) {
        _failureCooldownUntil = null;
        _rateLimitCooldownUntil = null;
        debugPrint('[FirebaseAppCheck] Token acquired successfully');
      }
      return token;
    } catch (e) {
      final currentTime = _now();
      final errorText = e.toString().toLowerCase();
      if (errorText.contains('too many attempts') ||
          errorText.contains('too-many-attempts')) {
        _rateLimitCooldownUntil = currentTime.add(_rateLimitCooldown);
      } else {
        _failureCooldownUntil = currentTime.add(_failureCooldown);
      }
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
