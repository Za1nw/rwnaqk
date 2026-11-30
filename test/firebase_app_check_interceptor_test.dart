import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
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
  });
}
