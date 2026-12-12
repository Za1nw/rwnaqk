import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';

/// مانع تكرار واعتراض موحد لـ App Check على طلبات Dio
///
/// يقوم بـ:
/// 1. إرفاق ترويسة X-Firebase-AppCheck لجميع الطلبات الموجهة إلى سيرفر Laravel.
/// 2. استثناء الطلبات الخارجية (مثل Google Maps Places API).
/// 3. التقاط استجابات 403 التي تحتوي حصراً على كود الخطأ 'APP_CHECK_INVALID_TOKEN'.
/// 4. تنفيذ Force Refresh للتوكن وإعادة المحاولة لمرة واحدة فقط.
/// 5. حماية من الحلقات اللانهائية عبر extra['app_check_retried'].
/// 6. عدم اعتراض أو إعادة محاولة أخطاء 403 العادية (الأعمال، الحظر، الصلاحيات).
class FirebaseAppCheckInterceptor extends Interceptor {
  final FirebaseAppCheckService appCheckService;
  final Dio dio;

  FirebaseAppCheckInterceptor({
    FirebaseAppCheckService? appCheckService,
    required this.dio,
  }) : appCheckService = appCheckService ?? FirebaseAppCheckService.instance;

  /// مفتاح التأكد من عدم تكرار إعادة المحاولة
  static const String retryGuardKey = 'app_check_retried';

  /// اسم الترويسة الموحد لـ Firebase App Check
  static const String appCheckHeaderKey = 'X-Firebase-AppCheck';

  /// كود الخطأ الدقيق المستلم من الباك إند عند فشل App Check
  static const String invalidTokenErrorCode = 'APP_CHECK_INVALID_TOKEN';

  /// التحقق مما إذا كان الطلب موجهاً إلى خادم Laravel الخاص بنا
  bool isBackendRequest(RequestOptions options) {
    try {
      final uri = options.uri;
      final baseUri = Uri.tryParse(AppEnv.apiBaseUrl);
      if (baseUri != null && baseUri.host.isNotEmpty) {
        if (uri.host.isNotEmpty && uri.host != baseUri.host) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return true;
    }
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!isBackendRequest(options)) {
      return handler.next(options);
    }

    try {
      final existingHeader = options.headers[appCheckHeaderKey];
      if (existingHeader == null || existingHeader.toString().trim().isEmpty) {
        final token = await appCheckService.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers[appCheckHeaderKey] = token;
        } else if (appCheckService.lastFailureReason ==
            AppCheckTokenFailureReason.network) {
          // فشل جلب التوكن بسبب الشبكة/الإنترنت لا يُصنّف كفشل App Check
          return handler.reject(
            DioException(
              requestOptions: options,
              error: const NetworkException(
                message:
                    'تعذر الاتصال بالإنترنت، يرجى التحقق من اتصالك والمحاولة مرة أخرى',
              ),
              type: DioExceptionType.connectionError,
            ),
          );
        } else {
          // منع خروج الطلب المحمي دون توكن (Fail-Closed) بهوية خطأ صريحة
          return handler.reject(
            DioException(
              requestOptions: options,
              error: const AppCheckException(
                message: 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة',
                isLocal: true,
              ),
              type: DioExceptionType.cancel,
            ),
          );
        }
      }
    } catch (e) {
      if (AppEnv.enableDebugLogs && kDebugMode) {
        debugPrint('[FirebaseAppCheckInterceptor] Failed to acquire token: $e');
      }
      if (FirebaseAppCheckService.isNetworkOrTimeoutError(e)) {
        return handler.reject(
          DioException(
            requestOptions: options,
            error: const NetworkException(
              message:
                  'تعذر الاتصال بالإنترنت، يرجى التحقق من اتصالك والمحاولة مرة أخرى',
            ),
            type: e is TimeoutException
                ? DioExceptionType.connectionTimeout
                : DioExceptionType.connectionError,
          ),
        );
      }
      return handler.reject(
        DioException(
          requestOptions: options,
          error: AppCheckException(
            message: 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة: $e',
            isLocal: true,
          ),
          type: DioExceptionType.cancel,
        ),
      );
    }

    return handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final response = err.response;
    if (response?.statusCode != 403) {
      return handler.next(err);
    }

    // التحقق من كود الخطأ APP_CHECK_INVALID_TOKEN حصراً
    final data = response?.data;
    bool isAppCheckError = false;

    if (data is Map) {
      isAppCheckError = data['error_code'] == invalidTokenErrorCode;
    } else if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          isAppCheckError = decoded['error_code'] == invalidTokenErrorCode;
        }
      } catch (_) {}
    }

    // إذا لم يكن خطأ App Check، تمرير الخطأ كالمعتاد
    if (!isAppCheckError) {
      return handler.next(err);
    }

    // منع الحلقات اللانهائية: إعادة المحاولة لمرة واحدة فقط
    final isRetried = err.requestOptions.extra[retryGuardKey] == true;
    if (isRetried) {
      if (AppEnv.enableDebugLogs && kDebugMode) {
        debugPrint('[FirebaseAppCheckInterceptor] Already retried once, rejecting.');
      }
      return handler.next(err);
    }

    err.requestOptions.extra[retryGuardKey] = true;

    try {
      if (AppEnv.enableDebugLogs && kDebugMode) {
        debugPrint('[FirebaseAppCheckInterceptor] Token invalid/expired. Force refreshing...');
      }

      final newToken = await appCheckService.getToken(forceRefresh: true);
      if (newToken == null || newToken.isEmpty) {
        return handler.next(err);
      }

      err.requestOptions.headers[appCheckHeaderKey] = newToken;

      final retryResponse = await dio.fetch(err.requestOptions);
      return handler.resolve(retryResponse);
    } catch (retryError) {
      if (retryError is DioException) {
        return handler.next(retryError);
      }
      return handler.next(err);
    }
  }

  /// إرفاق المعترض بأمان مع منع التكرار
  static void attach(Dio dio, [FirebaseAppCheckService? service]) {
    final alreadyAttached = dio.interceptors.any(
      (i) => i is FirebaseAppCheckInterceptor,
    );
    if (!alreadyAttached) {
      dio.interceptors.add(
        FirebaseAppCheckInterceptor(
          appCheckService: service,
          dio: dio,
        ),
      );
    }
  }
}
