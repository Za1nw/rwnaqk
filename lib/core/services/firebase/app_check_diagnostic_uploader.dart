import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';

/// Uploads sanitized App Check diagnostic reports using a short-lived Laravel
/// diagnostic ticket to the independent Cloud Function endpoint.
///
/// - Never attaches `FirebaseAppCheckInterceptor` (must work when App Check fails).
/// - Never sends the Sanctum Bearer token to Firebase Cloud Functions.
/// - Returns `false` for unauthenticated users (who rely on Crashlytics only).
class AppCheckDiagnosticUploader {
  AppCheckDiagnosticUploader({
    Dio? dio,
    required this.getSanctumToken,
    String? apiBaseUrl,
  }) : _dio = dio, // ignore: prefer_initializing_formals
       _apiBaseUrl = apiBaseUrl; // ignore: prefer_initializing_formals

  final Dio? _dio;
  final String? _apiBaseUrl;
  final String? Function() getSanctumToken;

  Dio _resolveDio() {
    if (_dio != null) return _dio;
    return Dio(
      BaseOptions(
        baseUrl: _apiBaseUrl ?? AppEnv.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 10),
        headers: const <String, dynamic>{
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
  }

  Future<bool> upload(Map<String, dynamic> report) async {
    final sanctumToken = (getSanctumToken() ?? '').trim();
    final isAuthenticated = sanctumToken.isNotEmpty;

    try {
      final dio = _resolveDio();
      final ticketEndpoint = isAuthenticated
          ? '${AppEnv.apiVersionPrefix}/diagnostics/app-check-ticket'
          : '${AppEnv.apiVersionPrefix}/diagnostics/app-check-guest-ticket';

      final ticketResp = await dio.post<Map<String, dynamic>>(
        ticketEndpoint,
        options: isAuthenticated
            ? Options(
                headers: <String, String>{
                  'Authorization': 'Bearer $sanctumToken',
                },
              )
            : null,
      );

      final data = ticketResp.data;
      final ticket = data?['ticket']?.toString().trim() ?? '';
      final endpoint = data?['endpoint']?.toString().trim() ?? '';
      if (ticket.isEmpty || endpoint.isEmpty) {
        return false;
      }

      // Send report with the short-lived diagnostic ticket ONLY (never Sanctum token).
      final uploadResp = await dio.post<Map<String, dynamic>>(
        endpoint,
        data: report,
        options: Options(
          headers: <String, String>{
            'Authorization': 'Bearer $ticket',
          },
        ),
      );

      final sc = uploadResp.statusCode ?? 500;
      return sc >= 200 && sc < 300;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AppCheckDiagnosticUploader] Upload failed: $e');
      }
      return false;
    }
  }
}
