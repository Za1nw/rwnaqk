import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/auth_token_storage.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/main.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/notifications/data/models/app_notification_item.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/data/repositories/wishlist_repository.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/routes/app_router.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryTokenStorage implements IAuthTokenStorage {
  String? token;
  _MemoryTokenStorage({this.token});

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String newToken) async => token = newToken.trim();

  @override
  Future<void> clearToken() async => token = null;
}

class _StubAuthRepository implements IAuthRepository {
  CustomerModel? customerToReturn;
  Object? meError;
  bool logoutCalled = false;

  @override
  Future<CustomerModel> me() async {
    if (meError != null) throw meError!;
    return customerToReturn ??
        CustomerModel(
          id: 42,
          firstName: 'أحمد',
          lastName: 'يحيى',
          fullName: 'أحمد يحيى',
          email: 'ahmed@rawnaqk.com',
          emailVerifiedAt: DateTime(2026, 1, 1),
        );
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestHomeContentNotifier extends HomeContentNotifier {
  @override
  HomeContentState build() => const HomeContentState(
    banners: [],
    categories: [],
    flashSale: [],
    newItems: [],
    isLoading: false,
    hasLoaded: true,
  );
}

class _FakeWishlistRepository implements IWishlistRepository {
  @override
  Future<List<HomeProductItem>> getWishlist() async => [];
  @override
  Future<List<String>> getWishlistIds() async => [];
  @override
  Future<bool> toggleWishlist(String productId) async => true;
  @override
  Future<void> addToWishlist(String productId) async {}
  @override
  Future<void> removeFromWishlist(String productId) async {}
  @override
  Future<List<HomeProductItem>> syncWishlist(List<String> productIds) async =>
      [];
}

class _FakeNotificationsNotifier extends NotificationsNotifier {
  @override
  Future<NotificationsPage> build() async => const NotificationsPage();
}

class _FakeOrdersNotifier extends OrdersNotifier {
  @override
  OrdersState build() => const OrdersState();
  @override
  Future<void> loadOrders({bool refresh = false}) async {}
}

class _RouteObserver extends NavigatorObserver {
  final List<String?> pushed = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route.settings.name);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    pushed.add(newRoute?.settings.name);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer createAppContainer({
    required SharedPreferences prefs,
    required _MemoryTokenStorage storage,
    required _StubAuthRepository repo,
    FirebaseAppCheckService? appCheckService,
  }) {
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesInstanceProvider.overrideWithValue(prefs),
        authTokenStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(repo),
        firebaseAppCheckServiceProvider.overrideWithValue(
          appCheckService ??
              _StubAppCheckService(tokenToReturn: 'test_app_check_token'),
        ),
        homeContentProvider.overrideWith(_TestHomeContentNotifier.new),
        wishlistRepositoryProvider.overrideWithValue(_FakeWishlistRepository()),
        ordersProvider.overrideWith(_FakeOrdersNotifier.new),
        notificationsProvider.overrideWith(_FakeNotificationsNotifier.new),
      ],
    );
    globalProviderContainer = container;
    return container;
  }

  Widget buildTestApp(
    ProviderContainer container,
    _RouteObserver observer,
    String initialRoute,
  ) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        navigatorObservers: [observer],
        initialRoute: initialRoute,
        onGenerateRoute: AppRouter.onGenerateRoute,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }

  group('App Startup & Authentication Lifecycle', () {
    testWidgets(
      '1. Fresh install without any previous choice resolves directly to Onboarding or Login without flashing Main',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage();
        final repo = _StubAuthRepository();
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.initializing,
        );
        expect(AppRouter.checkRouteGuards(AppRoutes.onboarding), isNull);

        await container.read(authSessionProvider.notifier).bootstrapSession();
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.unauthenticated,
        );

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );
        expect(initialRoute, AppRoutes.login);

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.login);
        expect(observer.pushed, isNot(contains(AppRoutes.main)));
      },
    );

    testWidgets(
      '2. Choosing Guest then closing and restarting app restores Guest and opens MainScreen directly',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage();
        final repo = _StubAuthRepository();

        // Session 1: User chooses Guest Mode
        final container1 = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        await container1.read(authSessionProvider.notifier).enterGuestMode();
        expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);
        container1.dispose();

        // Session 2: App restarts fresh
        final observer = _RouteObserver();
        final container2 = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container2.dispose);
        container2.read(authSessionProvider.notifier).beginInitialization();
        await container2.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container2.read(authSessionProvider),
        );
        expect(
          container2.read(authSessionProvider).status,
          AuthSessionStatus.guest,
        );
        expect(initialRoute, AppRoutes.main);

        await tester.pumpWidget(
          buildTestApp(container2, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.main);
        expect(observer.pushed, isNot(contains(AppRoutes.login)));
      },
    );

    test('3. Choosing Guest after a previous logout (device restart) still restores Guest Mode cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _MemoryTokenStorage(token: 'old_token');
      final repo = _StubAuthRepository();

      final c1 = createAppContainer(prefs: prefs, storage: storage, repo: repo);
      await c1.read(authSessionProvider.notifier).logout();
      expect(
        c1.read(authSessionProvider).status,
        AuthSessionStatus.unauthenticated,
      );

      await c1.read(authSessionProvider.notifier).enterGuestMode();
      c1.dispose();

      final c2 = createAppContainer(prefs: prefs, storage: storage, repo: repo);
      addTearDown(c2.dispose);
      c2.read(authSessionProvider.notifier).beginInitialization();
      await c2.read(authSessionProvider.notifier).bootstrapSession();

      expect(c2.read(authSessionProvider).status, AuthSessionStatus.guest);
      expect(
        resolveInitialRoute(
          hasSeenOnboarding: true,
          session: c2.read(authSessionProvider),
        ),
        AppRoutes.main,
      );
    });

    testWidgets(
      '4. Logged-in user restarts app -> Authenticated -> opens MainScreen directly without Login flash',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'valid_token_123');
        final repo = _StubAuthRepository();
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.authenticated,
        );
        expect(initialRoute, AppRoutes.main);

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.main);
      },
    );

    testWidgets(
      '5. Expired token (401 UnauthorizedException) resolves to Unauthenticated and opens Login directly without flashing MainScreen',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'expired_token');
        final repo = _StubAuthRepository()
          ..meError = const UnauthorizedException(message: 'Token expired');
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.unauthenticated,
        );
        expect(storage.token, isNull);
        expect(initialRoute, AppRoutes.login);

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.login);
        expect(observer.pushed, isNot(contains(AppRoutes.main)));
      },
    );

    testWidgets(
      '6. Offline / no internet on startup keeps token intact and opens NetworkErrorScreen without logging out',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'valid_token_offline');
        final repo = _StubAuthRepository()
          ..meError = const SocketException('No internet');
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.serverError,
        );
        expect(storage.token, 'valid_token_offline');
        expect(initialRoute, AppRoutes.networkError);

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.networkError);
      },
    );

    testWidgets(
      '7. Server 500 error on startup keeps token intact and opens NetworkErrorScreen without logging out',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'valid_token_500');
        final repo = _StubAuthRepository()
          ..meError = const ServerException(
            message: 'Internal Server Error',
            statusCode: 500,
          );
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.serverError,
        );
        expect(storage.token, 'valid_token_500');
        expect(initialRoute, AppRoutes.networkError);

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.networkError);
      },
    );

    testWidgets(
      '7b. Firebase App Check failure on startup keeps token intact and opens AppRoutes.appCheckError without logging out',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'valid_token_appcheck_fail');
        final repo = _StubAuthRepository()
          ..meError = const AppCheckException(
            message: 'تعذّر التحقق من أمان التطبيق (Firebase App Check).',
            errorCode: 'APP_CHECK_INVALID_TOKEN',
            isLocal: true,
          );
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );

        // Verify status is appCheckFailed, NOT serverError
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.appCheckFailed,
        );
        // Verify user token is preserved (NOT logged out)
        expect(storage.token, 'valid_token_appcheck_fail');
        // Verify route resolves to AppRoutes.appCheckError, NOT AppRoutes.networkError
        expect(initialRoute, AppRoutes.appCheckError);
        expect(initialRoute, isNot(AppRoutes.networkError));

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.appCheckError);
        expect(find.text('تعذّر التحقق من أمان التطبيق'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);
        expect(find.text('تسجيل الخروج أو استخدام حساب آخر'), findsOneWidget);
      },
    );

    testWidgets(
      '7c. Backend 403 APP_CHECK_INVALID_TOKEN on startup opens AppRoutes.appCheckError',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(
          token: 'valid_token_backend_appcheck',
        );
        final repo = _StubAuthRepository()
          ..meError = const AppCheckException(
            message: 'Invalid or expired App Check token.',
            errorCode: 'APP_CHECK_INVALID_TOKEN',
            statusCode: 403,
            isLocal: false,
          );
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );

        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.appCheckFailed,
        );
        expect(storage.token, 'valid_token_backend_appcheck');
        expect(initialRoute, AppRoutes.appCheckError);
        expect(initialRoute, isNot(AppRoutes.networkError));

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.appCheckError);
      },
    );

    testWidgets(
      '7d. Recovery: Tapping Retry on AppCheckErrorScreen successfully recovers authenticated session and navigates to MainScreen without re-login',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage(token: 'valid_token_recovery');
        final repo = _StubAuthRepository()
          ..meError = const AppCheckException(
            message: 'تعذّر التحقق من أمان التطبيق (Firebase App Check).',
            errorCode: 'APP_CHECK_INVALID_TOKEN',
            isLocal: true,
          );
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        container.read(authSessionProvider.notifier).beginInitialization();
        await container.read(authSessionProvider.notifier).bootstrapSession();

        final initialRoute = resolveInitialRoute(
          hasSeenOnboarding: true,
          session: container.read(authSessionProvider),
        );

        expect(initialRoute, AppRoutes.appCheckError);
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.appCheckFailed,
        );

        await tester.pumpWidget(
          buildTestApp(container, observer, initialRoute),
        );
        await tester.pumpAndSettle();

        expect(observer.pushed.last, AppRoutes.appCheckError);
        expect(find.text('إعادة المحاولة'), findsOneWidget);

        // Simulate App Check issue resolved:
        repo.meError = null;
        repo.customerToReturn = CustomerModel(
          id: 55,
          firstName: 'رونق',
          lastName: 'سالم',
          email: 'rawnaq@rawnaqk.com',
          emailVerifiedAt: DateTime(2026, 1, 1),
        );

        // Tap the Retry button
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();

        // Verify session successfully recovered to authenticated
        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.authenticated,
        );
        expect(container.read(authSessionProvider).customer?.firstName, 'رونق');
        expect(
          storage.token,
          'valid_token_recovery',
        ); // Sanctum token was preserved throughout
        // Verify navigation returned directly to MainScreen without flashing or going through Login
        expect(observer.pushed.last, AppRoutes.main);
        expect(observer.pushed, isNot(contains(AppRoutes.login)));
      },
    );

    test('8. Explicit logout clears user session and guestMode without leaving Guest active', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _MemoryTokenStorage(token: 'active_token');
      final repo = _StubAuthRepository();

      final container = createAppContainer(
        prefs: prefs,
        storage: storage,
        repo: repo,
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).bootstrapSession();
      expect(
        container.read(authSessionProvider).status,
        AuthSessionStatus.authenticated,
      );

      await container.read(authSessionProvider.notifier).logout();
      expect(repo.logoutCalled, isTrue);
      expect(storage.token, isNull);
      expect(prefs.getBool(LocalStorageKeys.guestMode), isNull);
      expect(
        container.read(authSessionProvider).status,
        AuthSessionStatus.unauthenticated,
      );
    });

    test('9. Transition from Guest to Authenticated clears guestMode and persists authenticated session', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _MemoryTokenStorage();
      final repo = _StubAuthRepository();

      final container = createAppContainer(
        prefs: prefs,
        storage: storage,
        repo: repo,
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).enterGuestMode();
      expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);

      await container
          .read(authSessionProvider.notifier)
          .startSession(
            accessToken: 'new_user_token',
            customerPayload: CustomerModel(
              id: 99,
              firstName: 'سارة',
              email: 'sara@rawnaqk.com',
              emailVerifiedAt: DateTime(2026, 1, 1),
            ),
          );

      expect(
        container.read(authSessionProvider).status,
        AuthSessionStatus.authenticated,
      );
      expect(prefs.getBool(LocalStorageKeys.guestMode), isNull);
    });

    testWidgets(
      '10. Guest navigating to LoginScreen and cancelling (pressing back) stays in Guest Mode',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage();
        final repo = _StubAuthRepository();
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
        );
        addTearDown(container.dispose);

        await container.read(authSessionProvider.notifier).enterGuestMode();
        await tester.pumpWidget(
          buildTestApp(container, observer, AppRoutes.main),
        );
        await tester.pumpAndSettle();

        unawaited(AppNav.toNamed(AppRoutes.login));
        await tester.pumpAndSettle();
        expect(observer.pushed.last, AppRoutes.login);

        AppNav.back();
        await tester.pumpAndSettle();

        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.guest,
        );
        expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);
      },
    );

    testWidgets(
      '11. Guest App Check failure navigates to AppRoutes.appCheckError and Retry restores Guest Mode when token recovers',
      (tester) async {
        final previousAppCheck = FirebaseAppCheckService.instance;
        final stubAppCheck = _StubAppCheckService(tokenToReturn: null);
        FirebaseAppCheckService.instance = stubAppCheck;
        addTearDown(() {
          FirebaseAppCheckService.instance = previousAppCheck;
        });

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = _MemoryTokenStorage();
        final repo = _StubAuthRepository();
        final observer = _RouteObserver();

        final container = createAppContainer(
          prefs: prefs,
          storage: storage,
          repo: repo,
          appCheckService: stubAppCheck,
        );
        addTearDown(container.dispose);

        await container.read(authSessionProvider.notifier).enterGuestMode();
        await tester.pumpWidget(
          buildTestApp(container, observer, AppRoutes.main),
        );
        await tester.pumpAndSettle();

        // Simulate App Check failure on a guest API call (e.g. products)
        container
            .read(authSessionProvider.notifier)
            .markAsAppCheckFailed(reason: 'تعذّر التحقق من أمان التطبيق');
        await tester.pumpAndSettle();

        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.appCheckFailed,
        );
        expect(observer.pushed.last, AppRoutes.appCheckError);
        expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);
        expect(find.text('تسجيل الخروج أو استخدام حساب آخر'), findsNothing);

        // Retry while App Check is still failing -> stays on AppCheckErrorScreen
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();

        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.appCheckFailed,
        );
        expect(observer.pushed.last, AppRoutes.appCheckError);

        // App Check recovers -> Retry restores Guest Mode and returns to MainScreen
        stubAppCheck.tokenToReturn = 'recovered_guest_app_check_token';
        await tester.tap(find.text('إعادة المحاولة'));
        await tester.pumpAndSettle();

        expect(
          container.read(authSessionProvider).status,
          AuthSessionStatus.guest,
        );
        expect(observer.pushed.last, AppRoutes.main);
        expect(observer.pushed, isNot(contains(AppRoutes.login)));
      },
    );
  });
}

class _StubAppCheckService extends FirebaseAppCheckService {
  _StubAppCheckService({this.tokenToReturn});

  String? tokenToReturn;

  @override
  Future<String?> getToken({bool forceRefresh = false}) async {
    return tokenToReturn;
  }
}
