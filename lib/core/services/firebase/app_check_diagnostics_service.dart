import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';

import 'app_check_diagnostics_queue.dart';
import 'device_diagnostics_collector.dart';

/// Diagnostic lifecycle stages for Firebase App Check.
enum AppCheckDiagnosticStage {
  firebaseInitialization('FIREBASE_INITIALIZATION'),
  appCheckInitialization('APP_CHECK_INITIALIZATION'),
  tokenAcquisition('TOKEN_ACQUISITION'),
  tokenRefresh('TOKEN_REFRESH'),
  apiRequest('API_REQUEST'),
  api403Response('API_403_RESPONSE'),
  reportSubmission('REPORT_SUBMISSION');

  const AppCheckDiagnosticStage(this.wireValue);
  final String wireValue;
}

/// Optional remote uploader signature (wired in Phase 2/3 to Cloud Function + Laravel ticket).
typedef DiagnosticReportUploader =
    Future<bool> Function(Map<String, dynamic> report);

/// Centralized App Check diagnostic coordinator:
/// - Generates privacy-safe Diagnostic IDs (`AC-XXXXXXXX`)
/// - Scrubs tokens and PII from messages and stack traces
/// - Records non-fatal errors to Firebase Crashlytics with cooldown/dedup
/// - Queues structured reports locally when offline
class AppCheckDiagnosticsService {
  AppCheckDiagnosticsService({
    DeviceDiagnosticsCollector? deviceCollector,
    AppCheckDiagnosticsQueue? offlineQueue,
    FirebaseCrashlytics? crashlytics,
    DateTime Function()? now,
    Duration cooldown = const Duration(seconds: 60),
    DiagnosticReportUploader? remoteUploader,
  }) : _deviceCollector = deviceCollector ?? DeviceDiagnosticsCollector(),
       _offlineQueue = offlineQueue ?? AppCheckDiagnosticsQueue(),
       _crashlytics = crashlytics, // ignore: prefer_initializing_formals
       _now = now ?? DateTime.now,
       _cooldown = cooldown, // ignore: prefer_initializing_formals
       _remoteUploader = remoteUploader; // ignore: prefer_initializing_formals

  static AppCheckDiagnosticsService? _instance;
  static AppCheckDiagnosticsService get instance =>
      _instance ??= AppCheckDiagnosticsService();

  @visibleForTesting
  static set instance(AppCheckDiagnosticsService value) => _instance = value;

  final DeviceDiagnosticsCollector _deviceCollector;
  final AppCheckDiagnosticsQueue _offlineQueue;
  final FirebaseCrashlytics? _crashlytics;
  final DateTime Function() _now;
  final Duration _cooldown;
  DiagnosticReportUploader? _remoteUploader;

  final Map<String, DateTime> _recentFingerprints = <String, DateTime>{};
  static final Random _random = Random.secure();
  static const String _idAlphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  static final RegExp _jwtRegex = RegExp(
    r'eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+',
  );
  static final RegExp _bearerRegex = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _phoneRegex = RegExp(r'\+?\d[\d\s\-]{7,14}\d');
  static final RegExp _secretParamRegex = RegExp(
    r'(token|password|secret|authorization|x-firebase-appcheck)\s*[:=]\s*[^\s,;]+',
    caseSensitive: false,
  );

  /// Registers a remote uploader (e.g., Cloud Function endpoint in Phase 2).
  void registerRemoteUploader(DiagnosticReportUploader uploader) {
    _remoteUploader = uploader;
  }

  /// Generates a non-PII diagnostic identifier such as `AC-7F92K1B4`.
  static String generateDiagnosticId() {
    final buffer = StringBuffer('AC-');
    for (var i = 0; i < 8; i++) {
      buffer.write(_idAlphabet[_random.nextInt(_idAlphabet.length)]);
    }
    return buffer.toString();
  }

  /// Scrubs tokens, credentials, and personal data from strings.
  static String sanitizeText(String input, {int maxLength = 500}) {
    var cleaned = input
        .replaceAll(_jwtRegex, '[REDACTED_JWT]')
        .replaceAll(_bearerRegex, 'Bearer [REDACTED]')
        .replaceAll(_secretParamRegex, r'$1=[REDACTED]')
        .replaceAll(_emailRegex, '[REDACTED_EMAIL]')
        .replaceAll(_phoneRegex, '[REDACTED_PHONE]')
        .trim();

    if (cleaned.length > maxLength) {
      cleaned = '${cleaned.substring(0, maxLength - 3)}...';
    }
    return cleaned;
  }

  /// Extracts a normalized error code from Firebase/Platform/Dio exceptions.
  static String extractErrorCode(
    Object error, {
    String fallback = 'AC_UNKNOWN_ERROR',
  }) {
    if (error is FirebaseException) {
      final code = error.code.trim().toUpperCase().replaceAll('-', '_');
      if (code.isNotEmpty && code != 'UNKNOWN') {
        return code;
      }
    }
    if (error is PlatformException) {
      final code = error.code.trim().toUpperCase().replaceAll('-', '_');
      if (code.isNotEmpty && code != 'UNKNOWN') {
        return code;
      }
    }
    final text = error.toString().toLowerCase();
    if (text.contains('too many attempts') ||
        text.contains('too-many-attempts')) {
      return 'AC_TOKEN_RATE_LIMITED';
    }
    if (text.contains('integrity') ||
        text.contains('attestation') ||
        text.contains('app attestation failed') ||
        text.contains('devicecheck') ||
        text.contains('device_check') ||
        text.contains('appattest') ||
        text.contains('app_attest')) {
      return 'AC_TOKEN_ATTESTATION_FAILED';
    }
    if (text.contains('network') ||
        text.contains('socketexception') ||
        text.contains('timeout')) {
      return 'AC_NETWORK_ERROR';
    }
    return fallback;
  }

  /// Records an App Check failure to Crashlytics (with cooldown) and offline queue.
  /// Never throws; safe to call from any error handler.
  Future<String> recordFailure({
    required AppCheckDiagnosticStage stage,
    required Object error,
    StackTrace? stackTrace,
    String? diagnosticId,
    String? errorCode,
    int retryCount = 0,
    bool isLocal = true,
    String authState = 'unknown',
    String accountType = 'anonymous',
    bool crashlyticsEnabled = true,
  }) async {
    final diagId =
        (diagnosticId != null && diagnosticId.trim().isNotEmpty)
            ? diagnosticId.trim()
            : generateDiagnosticId();
    final resolvedCode =
        (errorCode != null && errorCode.trim().isNotEmpty)
            ? errorCode.trim()
            : extractErrorCode(error);
    final sanitizedMessage = sanitizeText(error.toString(), maxLength: 500);
    final sanitizedStack = stackTrace != null
        ? sanitizeText(stackTrace.toString(), maxLength: 2800)
        : '';

    final nowUtc = _now().toUtc();
    final hourBucket =
        '${nowUtc.year}-${nowUtc.month}-${nowUtc.day}T${nowUtc.hour}';
    final dedupKey = '${stage.wireValue}|$resolvedCode|$hourBucket';
    final isCoolingDown = _isCoolingDown(dedupKey, nowUtc);
    if (!isCoolingDown) {
      _recentFingerprints[dedupKey] = nowUtc;
    }

    if (crashlyticsEnabled && !isCoolingDown) {
      await _recordToCrashlytics(
        diagId: diagId,
        stage: stage,
        errorCode: resolvedCode,
        error: error,
        stackTrace: stackTrace,
        sanitizedMessage: sanitizedMessage,
        retryCount: retryCount,
        isLocal: isLocal,
        authState: authState,
      );
    }

    if (!isCoolingDown) {
      try {
        final deviceInfo = await _deviceCollector.collect();
        final report = <String, dynamic>{
          'diagnostic_id': diagId,
          'error_code': resolvedCode,
          'error_stage': stage.wireValue,
          'error_type': error.runtimeType.toString(),
          'error_message': sanitizedMessage,
          'stack_trace': sanitizedStack,
          ...deviceInfo.toJson(),
          'retry_count': retryCount,
          'is_local': isLocal,
          'account_type': accountType,
          'created_at': nowUtc.toIso8601String(),
          'report_source': 'realtime',
          'dedup_fingerprint': _shortFingerprint(dedupKey),
          'occurrence_count': 1,
        };

        await _dispatchOrQueue(report);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[AppCheckDiagnostics] Queue/dispatch skipped: $e');
        }
      }
    }

    return diagId;
  }

  /// Flushes queued offline reports when a remote uploader is available.
  Future<void> flushOfflineQueue() async {
    if (!AppEnv.enableAppCheck) return;
    final uploader = _remoteUploader;
    if (uploader == null) return;

    final pending = await _offlineQueue.loadAll();
    if (pending.isEmpty) return;

    final uploadedIds = <String>{};
    for (final item in pending) {
      final report = Map<String, dynamic>.from(item);
      report['report_source'] = 'offline_queue';
      try {
        final ok = await uploader(report);
        final id = report['diagnostic_id']?.toString();
        if (ok && id != null && id.isNotEmpty) {
          uploadedIds.add(id);
        } else {
          break;
        }
      } catch (_) {
        break;
      }
    }

    await _offlineQueue.removeByDiagnosticIds(uploadedIds);
  }

  Future<void> _dispatchOrQueue(Map<String, dynamic> report) async {
    if (!AppEnv.enableAppCheck) return;
    final uploader = _remoteUploader;
    if (uploader != null) {
      try {
        final sent = await uploader(report);
        if (sent) return;
      } catch (_) {}
    }
    await _offlineQueue.enqueue(report);
  }

  bool _isCoolingDown(String key, DateTime nowUtc) {
    final last = _recentFingerprints[key];
    if (last == null) return false;
    return nowUtc.difference(last) < _cooldown;
  }

  Future<void> _recordToCrashlytics({
    required String diagId,
    required AppCheckDiagnosticStage stage,
    required String errorCode,
    required Object error,
    required StackTrace? stackTrace,
    required String sanitizedMessage,
    required int retryCount,
    required bool isLocal,
    required String authState,
  }) async {
    try {
      if (_crashlytics == null && Firebase.apps.isEmpty) return;
      final crashlytics = _crashlytics ?? FirebaseCrashlytics.instance;

      await crashlytics.setCustomKey('ac_diag_id', diagId);
      await crashlytics.setCustomKey('ac_stage', stage.wireValue);
      await crashlytics.setCustomKey('ac_error_code', errorCode);
      await crashlytics.setCustomKey('ac_retry_count', retryCount);
      await crashlytics.setCustomKey('ac_is_local', isLocal);
      await crashlytics.setCustomKey('ac_auth_state', authState);
      await crashlytics.setCustomKey(
        'ac_build_type',
        DeviceDiagnosticsCollector.currentEnvironment(),
      );

      await crashlytics.log(
        '[$diagId] stage=${stage.wireValue} code=$errorCode retry=$retryCount msg=$sanitizedMessage',
      );

      await crashlytics.recordError(
        error,
        stackTrace ?? StackTrace.current,
        reason: 'app_check_${stage.wireValue.toLowerCase()}',
        fatal: false,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[AppCheckDiagnostics] Crashlytics skipped: $e');
      }
    }
  }

  static String _shortFingerprint(String input) {
    // FNV-1a 64-bit style deterministic non-PII hex fingerprint (no extra crypto dep needed).
    var hash = 0xcbf29ce484222325;
    for (final byte in utf8.encode(input)) {
      hash ^= byte;
      hash = (hash * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
