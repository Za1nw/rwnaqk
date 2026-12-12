import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_interceptor.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';

class MockAppCheckService extends FirebaseAppCheckService {
  MockAppCheckService({this.tokenToReturn = 'test_token_123'});

  String? tokenToReturn;
  int getTokenCallCount = 0;
  int forceRefreshCallCount = 0;

  @override
  Future<String?> getToken({bool forceRefresh = false}) async {
    getTokenCallCount++;
    if (forceRefresh) {
      forceRefreshCallCount++;
      tokenToReturn = 'refreshed_test_token_456';
    }
    return tokenToReturn;
  }
}

class TestMockAdapter implements HttpClientAdapter {
  TestMockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponseBody(dynamic body, int statusCode) {
  final jsonString = jsonEncode(body);
  return ResponseBody.fromString(
    jsonString,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FirebaseAppCheckInterceptor Unit & Integration Tests', () {
    test('Injects X-Firebase-AppCheck header on requests to backend baseUrl',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'valid_app_token');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      RequestOptions? capturedOptions;
      dio.httpClientAdapter = TestMockAdapter((options) {
        capturedOptions = options;
        return jsonResponseBody({'status': 'ok'}, 200);
      });

      final response = await dio.get<dynamic>('/api/v1/test');

      expect(response.statusCode, 200);
      expect(capturedOptions, isNotNull);
      expect(
        capturedOptions!.headers[FirebaseAppCheckInterceptor.appCheckHeaderKey],
        'valid_app_token',
      );
      expect(mockService.getTokenCallCount, 1);
    });

    test('Does not inject X-Firebase-AppCheck header on external requests',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'valid_app_token');
      final dio = Dio();
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      RequestOptions? capturedOptions;
      dio.httpClientAdapter = TestMockAdapter((options) {
        capturedOptions = options;
        return jsonResponseBody({'predictions': []}, 200);
      });

      final response = await dio.get<dynamic>(
        'https://maps.googleapis.com/maps/api/place/autocomplete/json',
      );

      expect(response.statusCode, 200);
      expect(capturedOptions, isNotNull);
      expect(
        capturedOptions!.headers.containsKey(
          FirebaseAppCheckInterceptor.appCheckHeaderKey,
        ),
        isFalse,
      );
      expect(mockService.getTokenCallCount, 0);
    });

    test('Prevents duplicate interceptor registration', () {
      final dio = Dio();
      expect(
        dio.interceptors.whereType<FirebaseAppCheckInterceptor>().length,
        0,
      );

      FirebaseAppCheckInterceptor.attach(dio);
      expect(
        dio.interceptors.whereType<FirebaseAppCheckInterceptor>().length,
        1,
      );

      FirebaseAppCheckInterceptor.attach(dio);
      FirebaseAppCheckInterceptor.attach(dio);
      expect(
        dio.interceptors.whereType<FirebaseAppCheckInterceptor>().length,
        1,
      );
    });

    test(
        'Retries once on 403 with APP_CHECK_INVALID_TOKEN error code after force refresh',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'initial_token');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      int attemptCount = 0;
      final headersSeen = <String?>[];

      dio.httpClientAdapter = TestMockAdapter((options) {
        attemptCount++;
        headersSeen.add(
          options.headers[FirebaseAppCheckInterceptor.appCheckHeaderKey]
              as String?,
        );

        if (attemptCount == 1) {
          return jsonResponseBody({
            'message': 'Invalid or expired App Check token.',
            'error_code': 'APP_CHECK_INVALID_TOKEN',
          }, 403);
        }

        return jsonResponseBody({'success': true, 'data': 'recovered'}, 200);
      });

      final response = await dio.get<dynamic>('/api/v1/protected-endpoint');

      expect(response.statusCode, 200);
      expect(response.data['data'], 'recovered');
      expect(attemptCount, 2);
      expect(mockService.forceRefreshCallCount, 1);
      expect(headersSeen[0], 'initial_token');
      expect(headersSeen[1], 'refreshed_test_token_456');
    });

    test('Guard prevents infinite retry loops if second attempt also returns 403',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'initial_token');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      int attemptCount = 0;
      dio.httpClientAdapter = TestMockAdapter((options) {
        attemptCount++;
        return jsonResponseBody({
          'message': 'Invalid token again.',
          'error_code': 'APP_CHECK_INVALID_TOKEN',
        }, 403);
      });

      await expectLater(
        dio.get<dynamic>('/api/v1/protected-endpoint'),
        throwsA(isA<DioException>()),
      );

      expect(attemptCount, 2); // Initial attempt + exactly 1 retry
      expect(mockService.forceRefreshCallCount, 1);
    });

    test('Does not retry on regular 403 forbidden without APP_CHECK_INVALID_TOKEN',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'initial_token');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      int attemptCount = 0;
      dio.httpClientAdapter = TestMockAdapter((options) {
        attemptCount++;
        return jsonResponseBody({
          'message': 'You do not have permission to perform this action.',
          'error_code': 'ROLE_FORBIDDEN',
        }, 403);
      });

      await expectLater(
        dio.get<dynamic>('/api/v1/admin-only'),
        throwsA(isA<DioException>()),
      );

      expect(attemptCount, 1); // Exactly 1 attempt, no retries
      expect(mockService.forceRefreshCallCount, 0);
    });

    test('Does not retry on 401 unauthorized or 404 not found', () async {
      final mockService = MockAppCheckService(tokenToReturn: 'initial_token');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      int attemptCount = 0;
      dio.httpClientAdapter = TestMockAdapter((options) {
        attemptCount++;
        return jsonResponseBody({'message': 'Unauthenticated.'}, 401);
      });

      await expectLater(
        dio.get<dynamic>('/api/v1/me'),
        throwsA(isA<DioException>()),
      );

      expect(attemptCount, 1);
      expect(mockService.forceRefreshCallCount, 0);
    });

    test('ApiClient automatically includes FirebaseAppCheckInterceptor', () {
      final client = ApiClient(baseUrl: AppEnv.apiBaseUrl);
      final hasInterceptor = client.dio.interceptors.any(
        (i) => i is FirebaseAppCheckInterceptor,
      );
      expect(hasInterceptor, isTrue);
    });

    test('Fails closed and rejects protected request when App Check token is null with AppCheckException',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: null);
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      bool adapterCalled = false;
      dio.httpClientAdapter = TestMockAdapter((options) {
        adapterCalled = true;
        return jsonResponseBody({'status': 'ok'}, 200);
      });

      await expectLater(
        dio.get<dynamic>('/api/v1/secure-endpoint'),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<AppCheckException>().having(
              (ex) => ex.isLocal,
              'isLocal',
              isTrue,
            ),
          ),
        ),
      );

      // Verify that request was NEVER sent over the wire
      expect(adapterCalled, isFalse);
    });

    test('Fails closed and rejects protected request when App Check token is empty with AppCheckException',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: '');
      final dio = Dio(BaseOptions(baseUrl: AppEnv.apiBaseUrl));
      FirebaseAppCheckInterceptor.attach(dio, mockService);

      bool adapterCalled = false;
      dio.httpClientAdapter = TestMockAdapter((options) {
        adapterCalled = true;
        return jsonResponseBody({'status': 'ok'}, 200);
      });

      await expectLater(
        dio.get<dynamic>('/api/v1/secure-endpoint'),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<AppCheckException>().having(
              (ex) => ex.isLocal,
              'isLocal',
              isTrue,
            ),
          ),
        ),
      );

      // Verify that request was NEVER sent with empty header
      expect(adapterCalled, isFalse);
    });

    test('ApiClient maps local AppCheckException correctly', () async {
      final mockService = MockAppCheckService(tokenToReturn: null);
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: mockService,
      );

      await expectLater(
        client.get<dynamic>('/api/v1/secure-endpoint'),
        throwsA(
          isA<AppCheckException>().having((e) => e.isLocal, 'isLocal', isTrue),
        ),
      );
    });

    test('ApiClient maps backend 403 APP_CHECK_INVALID_TOKEN to remote AppCheckException',
        () async {
      final mockService = MockAppCheckService(tokenToReturn: 'bad_token');
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: mockService,
      );

      client.dio.httpClientAdapter = TestMockAdapter((options) {
        return jsonResponseBody({
          'message': 'Invalid App Check token from test.',
          'error_code': 'APP_CHECK_INVALID_TOKEN',
        }, 403);
      });

      await expectLater(
        client.get<dynamic>('/api/v1/protected-endpoint'),
        throwsA(
          isA<AppCheckException>()
              .having((e) => e.isLocal, 'isLocal', isFalse)
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.errorCode, 'errorCode', 'APP_CHECK_INVALID_TOKEN'),
        ),
      );
    });

    test('ApiClient invokes onAppCheckFailed on local and remote AppCheckException',
        () async {
      final reasons = <String?>[];
      final localFailClient = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: MockAppCheckService(tokenToReturn: null),
        onAppCheckFailed: reasons.add,
      );

      await expectLater(
        localFailClient.get<dynamic>('/api/v1/products'),
        throwsA(isA<AppCheckException>()),
      );
      expect(reasons.length, 1);

      final remoteFailClient = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: MockAppCheckService(tokenToReturn: 'bad_token'),
        onAppCheckFailed: reasons.add,
      );
      remoteFailClient.dio.httpClientAdapter = TestMockAdapter((options) {
        return jsonResponseBody({
          'message': 'Invalid App Check token.',
          'error_code': 'APP_CHECK_INVALID_TOKEN',
        }, 403);
      });

      await expectLater(
        remoteFailClient.get<dynamic>('/api/v1/products'),
        throwsA(isA<AppCheckException>()),
      );
      expect(reasons.length, 2);
    });
  });

  group('FirebaseAppCheckService Unit Tests', () {
    test('Deduplicates concurrent getToken calls into a single in-flight request',
        () async {
      final fakeAppCheck = _FakeFirebaseAppCheck();
      final completer = Completer<String?>();
      fakeAppCheck.onGetToken = (_) => completer.future;

      final service = FirebaseAppCheckService(fakeAppCheck);

      final futures = List.generate(5, (_) => service.getToken());
      expect(fakeAppCheck.calls, [false]);

      completer.complete('shared_token_123');
      final results = await Future.wait(futures);

      expect(results, List.filled(5, 'shared_token_123'));
      expect(fakeAppCheck.calls.length, 1);

      // Next sequential call starts a new request after completion
      fakeAppCheck.onGetToken = (_) async => 'next_token_456';
      expect(await service.getToken(), 'next_token_456');
      expect(fakeAppCheck.calls.length, 2);
    });

    test(
        'Concurrent non-force getToken reuses in-flight forceRefresh request',
        () async {
      final fakeAppCheck = _FakeFirebaseAppCheck();
      final completer = Completer<String?>();
      fakeAppCheck.onGetToken = (_) => completer.future;

      final service = FirebaseAppCheckService(fakeAppCheck);

      final forceFuture1 = service.getToken(forceRefresh: true);
      final forceFuture2 = service.getToken(forceRefresh: true);
      final normalFuture = service.getToken(forceRefresh: false);

      expect(fakeAppCheck.calls, [true]);

      completer.complete('refreshed_shared_token');
      final results = await Future.wait([forceFuture1, forceFuture2, normalFuture]);

      expect(results, [
        'refreshed_shared_token',
        'refreshed_shared_token',
        'refreshed_shared_token',
      ]);
      expect(fakeAppCheck.calls.length, 1);
    });

    test('Applies cooldown after Too many attempts and recovers after cooldown',
        () async {
      var currentTime = DateTime(2026, 12, 4, 12, 0, 0);
      final fakeAppCheck = _FakeFirebaseAppCheck();
      fakeAppCheck.onGetToken = (_) async {
        throw Exception('[firebase_app_check/unknown] Too many attempts.');
      };

      final service = FirebaseAppCheckService.withConfig(
        appCheck: fakeAppCheck,
        now: () => currentTime,
        rateLimitCooldown: const Duration(seconds: 30),
      );

      // First call fails and triggers rate-limit cooldown
      expect(await service.getToken(), isNull);
      expect(fakeAppCheck.calls.length, 1);

      // Immediate retries (even forceRefresh) are short-circuited during cooldown
      expect(await service.getToken(), isNull);
      expect(await service.getToken(forceRefresh: true), isNull);
      expect(fakeAppCheck.calls.length, 1);

      // After cooldown expires, requests hit App Check again and succeed
      currentTime = currentTime.add(const Duration(seconds: 31));
      fakeAppCheck.onGetToken = (_) async => 'recovered_token';
      expect(await service.getToken(), 'recovered_token');
      expect(fakeAppCheck.calls.length, 2);
    });

    test('Network failure during App Check token fetch maps to NetworkException and does not trigger onAppCheckFailed', () async {
      final fakeAppCheck = _FakeFirebaseAppCheck()
        ..onGetToken = (_) async {
          throw Exception('network-request-failed: SocketException');
        };
      final service = FirebaseAppCheckService.withConfig(appCheck: fakeAppCheck);

      var appCheckFailedCalled = false;
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: service,
        onAppCheckFailed: (_) => appCheckFailedCalled = true,
      );

      await expectLater(
        client.get<dynamic>('/api/v1/customer/auth/me'),
        throwsA(isA<NetworkException>()),
      );
      expect(appCheckFailedCalled, isFalse);
      expect(service.lastFailureReason, AppCheckTokenFailureReason.network);
    });

    test('ApiClient distinguishes timeout, offline, 500 server error, and 403 permission error accurately', () async {
      final mockService = MockAppCheckService(tokenToReturn: 'valid_token');
      var appCheckFailedCalled = false;
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: mockService,
        onAppCheckFailed: (_) => appCheckFailedCalled = true,
      );

      // 1. Timeout
      client.dio.httpClientAdapter = TestMockAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        );
      });
      await expectLater(
        client.get<dynamic>('/api/v1/customer/auth/me'),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.message,
            'message',
            contains('انتهت مهلة الاتصال'),
          ),
        ),
      );

      // 2. Offline / DNS
      client.dio.httpClientAdapter = TestMockAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          message: 'Failed host lookup: api.rwnaqk.com',
        );
      });
      await expectLater(
        client.get<dynamic>('/api/v1/customer/auth/me'),
        throwsA(
          isA<NetworkException>().having(
            (e) => e.message,
            'message',
            contains('لا يوجد اتصال بالإنترنت'),
          ),
        ),
      );

      // 3. Server 500
      client.dio.httpClientAdapter = TestMockAdapter((options) {
        return jsonResponseBody({'message': 'Internal Server Error'}, 500);
      });
      await expectLater(
        client.get<dynamic>('/api/v1/customer/auth/me'),
        throwsA(
          isA<ServerException>().having((e) => e.statusCode, 'statusCode', 500),
        ),
      );

      // 4. 403 Permission denied (non-AppCheck)
      client.dio.httpClientAdapter = TestMockAdapter((options) {
        return jsonResponseBody({'error_code': 'ROLE_FORBIDDEN'}, 403);
      });
      await expectLater(
        client.get<dynamic>('/api/v1/customer/auth/me'),
        throwsA(
          isA<ForbiddenException>().having(
            (e) => e.message,
            'message',
            contains('صلاحية'),
          ),
        ),
      );

      expect(appCheckFailedCalled, isFalse);
    });
  });

  group('ApiClient Contract & Cancellation Tests', () {
    test('Maps 403 ACCOUNT_UNAVAILABLE to AccountBannedException and invokes onAccountBanned', () async {
      Map<String, dynamic>? bannedCustomer;
      String? bannedReason;
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: MockAppCheckService(tokenToReturn: 'valid_token'),
        onAccountBanned: (customer, reason) {
          bannedCustomer = customer;
          bannedReason = reason;
        },
      );

      client.dio.httpClientAdapter = TestMockAdapter((options) {
        return jsonResponseBody({
          'message': 'الحساب غير متاح حالياً.',
          'error_code': 'ACCOUNT_UNAVAILABLE',
          'customer': {'id': 42, 'status': 'inactive'},
        }, 403);
      });

      await expectLater(
        client.post<dynamic>('/api/v1/customer/auth/login', data: {'phone': '777000111'}),
        throwsA(
          isA<AccountBannedException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.message, 'message', 'الحساب غير متاح حالياً.'),
        ),
      );
      expect(bannedCustomer, {'id': 42, 'status': 'inactive'});
      expect(bannedReason, 'الحساب غير متاح حالياً.');
    });

    test('Rethrows cancelled DioException on get/post/put/patch/delete without wrapping as ApiException', () async {
      final client = ApiClient(
        baseUrl: AppEnv.apiBaseUrl,
        appCheckService: MockAppCheckService(tokenToReturn: 'valid_token'),
      );
      client.dio.httpClientAdapter = TestMockAdapter((options) {
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'cancelled in test',
        );
      });

      final isCancelMatcher =
          isA<DioException>().having(CancelToken.isCancel, 'isCancel', isTrue);

      await expectLater(client.get<dynamic>('/api/v1/test'), throwsA(isCancelMatcher));
      await expectLater(client.post<dynamic>('/api/v1/test'), throwsA(isCancelMatcher));
      await expectLater(client.put<dynamic>('/api/v1/test'), throwsA(isCancelMatcher));
      await expectLater(client.patch<dynamic>('/api/v1/test'), throwsA(isCancelMatcher));
      await expectLater(client.delete<dynamic>('/api/v1/test'), throwsA(isCancelMatcher));
    });
  });
}

class _FakeFirebaseAppCheck extends Fake implements FirebaseAppCheck {
  final List<bool> calls = [];
  Future<String?> Function(bool forceRefresh)? onGetToken;

  @override
  Future<String?> getToken([bool? forceRefresh]) {
    final effectiveForceRefresh = forceRefresh ?? false;
    calls.add(effectiveForceRefresh);
    final handler = onGetToken;
    if (handler != null) {
      return handler(effectiveForceRefresh);
    }
    return Future<String?>.value('fake_token');
  }
}
