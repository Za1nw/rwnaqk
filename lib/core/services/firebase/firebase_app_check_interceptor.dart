import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/services/firebase/app_check_diagnostics_service.dart';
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

  /// اسم ترويسة المعرف التشخيصي الموحد لربط سجلات Flutter مع Laravel
  static const String diagnosticIdHeaderKey = 'X-Diagnostic-Id';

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
          // منع خروج الطلب المحمي دون توكن (Fail-Closed) بهوية خطأ صريحة مع حفظ التشخيص
          final details = appCheckService.lastFailureDetails;
          final diagId =
              details?.diagnosticId ??
              AppCheckDiagnosticsService.generateDiagnosticId();
          return handler.reject(
            DioException(
              requestOptions: options,
              error: AppCheckException(
                message: 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة',
                errorCode: details?.errorCode ?? 'AC_TOKEN_UNAVAILABLE',
                isLocal: true,
                diagnosticId: diagId,
                errorStage:
                    (details?.stage ?? AppCheckDiagnosticStage.tokenAcquisition)
                        .wireValue,
                retryCount: 0,
                originalErrorType: details?.errorType,
              ),
              type: DioExceptionType.cancel,
            ),
          );
        }
      }
    } catch (e, stack) {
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
      final diagId = AppCheckDiagnosticsService.generateDiagnosticId();
      final errorCode = AppCheckDiagnosticsService.extractErrorCode(
        e,
        fallback: 'AC_API_REQUEST_FAILED',
      );
      unawaited(
        AppCheckDiagnosticsService.instance.recordFailure(
          stage: AppCheckDiagnosticStage.apiRequest,
          error: e,
          stackTrace: stack,
          diagnosticId: diagId,
          errorCode: errorCode,
          isLocal: true,
        ),
      );
      return handler.reject(
        DioException(
          requestOptions: options,
          error: AppCheckException(
            message: 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة',
            errorCode: errorCode,
            isLocal: true,
            diagnosticId: diagId,
            errorStage: AppCheckDiagnosticStage.apiRequest.wireValue,
            retryCount: 0,
            originalErrorType: e.runtimeType.toString(),
          ),
          type: DioExceptionType.cancel,
        ),
      );
    }

    return handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (!isBackendRequest(response.requestOptions) ||
        response.statusCode != 403 ||
        !_isAppCheckInvalidTokenPayload(response.data)) {
      return handler.next(response);
    }

    final retryResult = await _retryWithForceRefresh(
      requestOptions: response.requestOptions,
      rawData: response.data,
    );

    if (retryResult.resolvedResponse != null) {
      return handler.resolve(retryResult.resolvedResponse!);
    }

    if (retryResult.retryError != null) {
      return handler.reject(retryResult.retryError!);
    }

    return handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final response = err.response;
    if (response?.statusCode != 403 ||
        !_isAppCheckInvalidTokenPayload(response?.data)) {
      return handler.next(err);
    }

    final retryResult = await _retryWithForceRefresh(
      requestOptions: err.requestOptions,
      rawData: response?.data,
    );

    if (retryResult.resolvedResponse != null) {
      return handler.resolve(retryResult.resolvedResponse!);
    }

    if (retryResult.retryError != null) {
      return handler.next(retryResult.retryError!);
    }

    final diagId =
        err.requestOptions.extra['app_check_diag_id']?.toString() ??
        AppCheckDiagnosticsService.generateDiagnosticId();
    return handler.next(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: AppCheckException(
          message: 'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة',
          statusCode: 403,
          rawResponse: response?.data,
          errorCode: invalidTokenErrorCode,
          isLocal: false,
          diagnosticId: diagId,
          errorStage: AppCheckDiagnosticStage.api403Response.wireValue,
          retryCount: err.requestOptions.extra[retryGuardKey] == true ? 1 : 0,
        ),
      ),
    );
  }

  bool _isAppCheckInvalidTokenPayload(dynamic data) {
    if (data is Map) {
      return data['error_code'] == invalidTokenErrorCode;
    }
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) {
          return decoded['error_code'] == invalidTokenErrorCode;
        }
      } catch (_) {}
    }
    return false;
  }

  Future<({Response<dynamic>? resolvedResponse, DioException? retryError})>
      _retryWithForceRefresh({
    required RequestOptions requestOptions,
    required dynamic rawData,
  }) async {
    final isRetried = requestOptions.extra[retryGuardKey] == true;
    final existingDiagId = requestOptions.extra['app_check_diag_id']?.toString();
    final diagId =
        (existingDiagId != null && existingDiagId.isNotEmpty)
            ? existingDiagId
            : AppCheckDiagnosticsService.generateDiagnosticId();
    requestOptions.extra['app_check_diag_id'] = diagId;

    if (isRetried) {
      if (AppEnv.enableDebugLogs && kDebugMode) {
        debugPrint(
          '[FirebaseAppCheckInterceptor] Already retried once, rejecting.',
        );
      }
      unawaited(
        AppCheckDiagnosticsService.instance.recordFailure(
          stage: AppCheckDiagnosticStage.api403Response,
          error: AppCheckException(
            message: 'Backend rejected App Check token after retry.',
            statusCode: 403,
            rawResponse: rawData,
            errorCode: invalidTokenErrorCode,
            isLocal: false,
            diagnosticId: diagId,
            errorStage: AppCheckDiagnosticStage.api403Response.wireValue,
            retryCount: 1,
          ),
          stackTrace: StackTrace.current,
          diagnosticId: diagId,
          errorCode: invalidTokenErrorCode,
          retryCount: 1,
          isLocal: false,
        ),
      );
      return (resolvedResponse: null, retryError: null);
    }

    requestOptions.extra[retryGuardKey] = true;

    try {
      if (AppEnv.enableDebugLogs && kDebugMode) {
        debugPrint(
          '[FirebaseAppCheckInterceptor] Token invalid/expired. Force refreshing...',
        );
      }

      final newToken = await appCheckService.getToken(forceRefresh: true);
      if (newToken == null || newToken.isEmpty) {
        return (resolvedResponse: null, retryError: null);
      }

      requestOptions.headers[appCheckHeaderKey] = newToken;
      requestOptions.headers[diagnosticIdHeaderKey] = diagId;

      final retryResponse = await dio.fetch(requestOptions);
      return (resolvedResponse: retryResponse, retryError: null);
    } catch (retryError) {
      if (retryError is DioException) {
        return (resolvedResponse: null, retryError: retryError);
      }
      return (resolvedResponse: null, retryError: null);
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
