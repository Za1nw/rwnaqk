import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_analytics_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_messaging_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/firebase_options.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FirebaseOptions Tests', () {
    test('DefaultFirebaseOptions has correct project ID rwnaqk-516119', () {
      expect(DefaultFirebaseOptions.android.projectId, 'rwnaqk-516119');
      expect(DefaultFirebaseOptions.ios.projectId, 'rwnaqk-516119');
      expect(DefaultFirebaseOptions.web.projectId, 'rwnaqk-516119');
    });

    test('DefaultFirebaseOptions contains proper bundle and storage info', () {
      expect(
        DefaultFirebaseOptions.android.storageBucket,
        'rwnaqk-516119.firebasestorage.app',
      );
      expect(
        DefaultFirebaseOptions.ios.iosBundleId,
        'com.example.rwnaqkFrontend',
      );
    });
  });

  group('Firebase Services Unit Tests', () {
    test('FirebaseMessagingService backend token sync registration works', () async {
      final messagingService = FirebaseMessagingService();
      String? receivedToken;

      messagingService.registerBackendTokenSync((token) async {
        receivedToken = token;
      });

      expect(messagingService, isNotNull);
      expect(receivedToken, isNull);
    });

    test('FirebaseAppCheckService Dio interceptor creates valid interceptor', () async {
      final appCheckService = FirebaseAppCheckService();
      final interceptor = appCheckService.createDioInterceptor();

      expect(interceptor, isA<Interceptor>());

      final dio = Dio();
      dio.interceptors.add(interceptor);
      expect(dio.interceptors.contains(interceptor), isTrue);
    });

    test('FirebaseAppCheckService tracks activation state', () {
      final appCheckService = FirebaseAppCheckService();
      expect(appCheckService.isActivated, isFalse);
    });

    test('Riverpod Firebase providers resolve cleanly when overridden or mocked', () {
      final testAnalytics = FirebaseAnalyticsService();
      final testMessaging = FirebaseMessagingService();
      final testAppCheck = FirebaseAppCheckService();

      final container = ProviderContainer(
        overrides: [
          firebaseAnalyticsServiceProvider.overrideWithValue(testAnalytics),
          firebaseMessagingServiceProvider.overrideWithValue(testMessaging),
          firebaseAppCheckServiceProvider.overrideWithValue(testAppCheck),
        ],
      );

      final analytics = container.read(firebaseAnalyticsServiceProvider);
      final messaging = container.read(firebaseMessagingServiceProvider);
      final appCheck = container.read(firebaseAppCheckServiceProvider);

      expect(analytics, same(testAnalytics));
      expect(messaging, same(testMessaging));
      expect(appCheck, same(testAppCheck));

      container.dispose();
    });
  });
}
