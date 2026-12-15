import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/services/firebase/app_check_diagnostic_uploader.dart';
import 'package:rwnaqk_frontend/core/services/firebase/app_check_diagnostics_queue.dart';
import 'package:rwnaqk_frontend/core/services/firebase/app_check_diagnostics_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_interceptor.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';

class _ThrowingAppCheck implements FirebaseAppCheck {
  _ThrowingAppCheck(this.errorToThrow);
  final Object errorToThrow;

  @override
  Future<String?> getToken([bool? forceRefresh]) async {
    throw errorToThrow;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubAppCheckService extends FirebaseAppCheckService {
  _StubAppCheckService();

  final String? initialToken = 'stale_token';
  int forceRefreshCount = 0;

  @override
  Future<String?> getToken({bool forceRefresh = false}) async {
    if (forceRefresh) {
      forceRefreshCount++;
      return 'fresh_token_$forceRefreshCount';
    }
    return initialToken;
  }
}

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);
  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppCheckDiagnosticsService', () {
    test('generates privacy-safe Diagnostic IDs matching AC-XXXXXXXX', () {
      final id1 = AppCheckDiagnosticsService.generateDiagnosticId();
      final id2 = AppCheckDiagnosticsService.generateDiagnosticId();

      expect(id1, matches(RegExp(r'^AC-[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{8}$')));
      expect(id2, matches(RegExp(r'^AC-[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{8}$')));
      expect(id1, isNot(equals(id2)));
    });

    test('sanitizeText redacts JWTs, Bearer tokens, emails, and phones', () {
      const raw =
          'Auth failed for user@example.com +967771234567 with Bearer abc.def.ghi '
          'and jwt eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxMjMifQ.signature';
      final cleaned = AppCheckDiagnosticsService.sanitizeText(raw);

      expect(cleaned, isNot(contains('user@example.com')));
      expect(cleaned, isNot(contains('771234567')));
      expect(cleaned, isNot(contains('abc.def.ghi')));
      expect(cleaned, isNot(contains('eyJhbGciOiJSUzI1NiJ9')));
      expect(cleaned, contains('[REDACTED_EMAIL]'));
      expect(cleaned, contains('[REDACTED_PHONE]'));
      expect(cleaned, contains('Bearer [REDACTED]'));
      expect(cleaned, contains('[REDACTED_JWT]'));
    });

    test('cooldown prevents duplicate reports in short window and never crashes if uploader fails', () async {
      final tempDir = await Directory.systemTemp.createTemp('rwnaqk_diag_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      var now = DateTime.utc(2026, 12, 14, 12, 0, 0);
      var uploadAttempts = 0;

      final service = AppCheckDiagnosticsService(
        offlineQueue: AppCheckDiagnosticsQueue(
          directoryProvider: () async => tempDir,
          now: () => now,
        ),
        now: () => now,
        cooldown: const Duration(seconds: 60),
        remoteUploader: (_) async {
          uploadAttempts++;
          throw StateError('network down');
        },
      );

      final id1 = await service.recordFailure(
        stage: AppCheckDiagnosticStage.tokenAcquisition,
        error: PlatformException(code: 'PLAY_INTEGRITY_ERROR', message: 'fail'),
        crashlyticsEnabled: false,
      );
      final id2 = await service.recordFailure(
        stage: AppCheckDiagnosticStage.tokenAcquisition,
        error: PlatformException(code: 'PLAY_INTEGRITY_ERROR', message: 'fail'),
        crashlyticsEnabled: false,
      );

      expect(id1, startsWith('AC-'));
      expect(id2, startsWith('AC-'));
      // Second call within 60s cooldown should be suppressed.
      expect(uploadAttempts, 1);

      // Advance past cooldown.
      now = now.add(const Duration(seconds: 61));
      await service.recordFailure(
        stage: AppCheckDiagnosticStage.tokenAcquisition,
        error: PlatformException(code: 'PLAY_INTEGRITY_ERROR', message: 'fail'),
        crashlyticsEnabled: false,
      );
      expect(uploadAttempts, 2);
    });
  });

  group('AppCheckDiagnosticsQueue', () {
    test('enforces max 20 reports, 7-day expiry, dedup, and removal', () async {
      final tempDir = await Directory.systemTemp.createTemp('rwnaqk_queue_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      var now = DateTime.utc(2026, 12, 14, 12, 0, 0);
      final queue = AppCheckDiagnosticsQueue(
        directoryProvider: () async => tempDir,
        now: () => now,
      );

      // Enqueue 25 distinct reports -> only 20 retained.
      for (var i = 0; i < 25; i++) {
        await queue.enqueue({
          'diagnostic_id': 'AC-TEST00$i',
          'dedup_fingerprint': 'fp_$i',
          'created_at': now.toIso8601String(),
          'occurrence_count': 1,
        });
      }

      var all = await queue.loadAll();
      expect(all.length, AppCheckDiagnosticsQueue.maxReports);
      expect(all.first['diagnostic_id'], 'AC-TEST005');

      // Duplicate fingerprint increments occurrence_count instead of adding.
      await queue.enqueue({
        'diagnostic_id': 'AC-DUP1',
        'dedup_fingerprint': 'fp_24',
        'created_at': now.toIso8601String(),
        'occurrence_count': 1,
      });
      all = await queue.loadAll();
      expect(all.length, 20);
      expect(all.last['occurrence_count'], 2);

      // Removal works.
      await queue.removeByDiagnosticIds({'AC-TEST0024'});
      all = await queue.loadAll();
      expect(all.any((e) => e['diagnostic_id'] == 'AC-TEST0024'), isFalse);

      // Items older than 7 days are pruned on load.
      now = now.add(const Duration(days: 8));
      all = await queue.loadAll();
      expect(all, isEmpty);
    });
  });

  group('FirebaseAppCheckService original exception preservation', () {
    test('preserves original error type, code, stackTrace, and Diagnostic ID', () async {
      final service = FirebaseAppCheckService.withConfig(
        appCheck: _ThrowingAppCheck(
          PlatformException(code: 'integrity-error', message: 'Play Integrity failed'),
        ),
      );

      final token = await service.getToken();
      expect(token, isNull);
      expect(service.lastFailureReason, AppCheckTokenFailureReason.attestation);
      expect(service.lastFailureDetails, isNotNull);
      expect(service.lastFailureDetails!.errorCode, 'INTEGRITY_ERROR');
      expect(service.lastFailureDetails!.errorType, 'PlatformException');
      expect(service.lastFailureDetails!.diagnosticId, startsWith('AC-'));
      expect(service.lastFailureDetails!.stackTrace, isNotNull);
    });

    test('classifies iOS DeviceCheck and AppAttest errors cleanly', () {
      expect(
        AppCheckDiagnosticsService.extractErrorCode(
          Exception('DeviceCheck token generation failed'),
        ),
        'AC_TOKEN_ATTESTATION_FAILED',
      );
      expect(
        AppCheckDiagnosticsService.extractErrorCode(
          Exception('AppAttest key assertion invalid'),
        ),
        'AC_TOKEN_ATTESTATION_FAILED',
      );
      expect(
        AppCheckDiagnosticsService.extractErrorCode(
          FirebaseException(
            plugin: 'firebase_app_check',
            code: 'unknown',
            message: 'Error returned from API. code: 403 body: App attestation failed.',
          ),
        ),
        'AC_TOKEN_ATTESTATION_FAILED',
      );
    });
  });

  group('CustomerAuthApiService validateStatus=true 403 retry', () {
    test('retries once on 403 APP_CHECK_INVALID_TOKEN even when validateStatus returns true', () async {
      final stubAppCheck = _StubAppCheckService();
      final dio = Dio(
        BaseOptions(
          baseUrl: AppEnv.apiBaseUrl,
          validateStatus: (status) => true,
        ),
      );
      FirebaseAppCheckInterceptor.attach(dio, stubAppCheck);

      var callCount = 0;
      dio.httpClientAdapter = _MockAdapter((options) {
        callCount++;
        if (callCount == 1) {
          return _jsonBody({'error_code': 'APP_CHECK_INVALID_TOKEN'}, 403);
        }
        return _jsonBody({'status': 'ok'}, 200);
      });

      final response = await dio.get<dynamic>('/api/v1/customer/auth/me');
      expect(response.statusCode, 200);
      expect(callCount, 2);
      expect(stubAppCheck.forceRefreshCount, 1);
    });

    test('does not loop infinitely if second 403 APP_CHECK_INVALID_TOKEN occurs', () async {
      final stubAppCheck = _StubAppCheckService();
      final dio = Dio(
        BaseOptions(
          baseUrl: AppEnv.apiBaseUrl,
          validateStatus: (status) => true,
        ),
      );
      FirebaseAppCheckInterceptor.attach(dio, stubAppCheck);

      var callCount = 0;
      dio.httpClientAdapter = _MockAdapter((options) {
        callCount++;
        return _jsonBody({'error_code': 'APP_CHECK_INVALID_TOKEN'}, 403);
      });

      final response = await dio.get<dynamic>('/api/v1/customer/auth/me');
      expect(response.statusCode, 403);
      expect(callCount, 2);
      expect(stubAppCheck.forceRefreshCount, 1);
    });
  });

  group('AppCheckDiagnosticUploader', () {
    test('uses guest ticket endpoint when unauthenticated and never sends Sanctum token to Cloud Function', () async {
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      final requestedPaths = <String>[];
      String? functionAuthHeader;

      dio.httpClientAdapter = _MockAdapter((options) {
        requestedPaths.add(options.uri.toString());
        if (options.uri.path.endsWith('/diagnostics/app-check-guest-ticket')) {
          return _jsonBody({
            'ticket': 'guest_jwt_ticket',
            'expires_in': 120,
            'endpoint': 'https://me-central1-rwnaqk-516119.cloudfunctions.net/reportAppCheckDiagnostic',
          }, 200);
        }
        functionAuthHeader = options.headers['Authorization']?.toString();
        return _jsonBody({'ok': true, 'diagnostic_id': 'AC-GUEST123'}, 201);
      });

      final uploader = AppCheckDiagnosticUploader(
        dio: dio,
        getSanctumToken: () => null,
      );

      final ok = await uploader.upload({'diagnostic_id': 'AC-GUEST123'});
      expect(ok, isTrue);
      expect(requestedPaths.first, endsWith('/api/v1/diagnostics/app-check-guest-ticket'));
      expect(functionAuthHeader, 'Bearer guest_jwt_ticket');
    });
  });
}
