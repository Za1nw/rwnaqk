import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/services/auth/auth_token_storage.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/views/profile_view.dart';
import 'package:rwnaqk_frontend/modules/customer/views/settings_view.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/customer_profile_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/models/wishlist_state.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestAuthSessionNotifier extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _TestAuthSessionNotifier(this._initial);

  @override
  AuthSessionState build() => _initial;

  void setSession(AuthSessionState next) {
    state = next;
  }
}

class _EmptyOrdersNotifier extends OrdersNotifier {
  @override
  OrdersState build() => const OrdersState();

  @override
  Future<void> loadOrders({bool refresh = false}) async {}
}

class _EmptyWishlistNotifier extends WishlistNotifier {
  @override
  WishlistState build() => const WishlistState();

  @override
  Future<void> loadWishlist({bool forceRefresh = false}) async {}
}

class _EmptyTwoFactorSettingsNotifier extends TwoFactorSettingsNotifier {
  @override
  TwoFactorState build() => const TwoFactorState();
}

class _PassingAppCheckService extends FirebaseAppCheckService {
  @override
  Future<String?> getToken({bool forceRefresh = false}) async =>
      'test-app-check-token';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testCustomer = CustomerModel(
    id: 10,
    firstName: 'أحمد',
    lastName: 'يحيى',
    fullName: 'أحمد يحيى',
    email: 'ahmed@rawnaqk.com',
    mobile: '771508902',
    phoneVerifiedAt: DateTime(2026, 1, 1),
    walletBalance: 1500,
  );

  void expectAuthOptionsHiddenInSettings() {
    expect(find.text('رصيد المحفظة'), findsNothing);
    expect(find.text('كوبونات الخصم'), findsNothing);
    expect(find.text('نقاط رونق'), findsNothing);
    expect(find.text('تفضيلات التسوق والشحن'), findsNothing);
    expect(find.text(Tk.settingsAddresses.tr), findsNothing);
    expect(find.text(Tk.wishlistTitle.tr), findsNothing);
    expect(find.text('الأمان وحماية الحساب'), findsNothing);
    expect(find.text('كلمة المرور والأمان'), findsNothing);
    expect(find.text('المصادقة الثنائية'), findsNothing);
    expect(find.text('إدارة الجلسة'), findsNothing);
    expect(find.text(Tk.settingsLogout.tr), findsNothing);
    expect(find.text('عرض كافة الطلبات'), findsNothing);
  }

  void expectPublicOptionsVisibleInSettings() {
    expect(find.text('تفضيلات ومظهر التطبيق'), findsOneWidget);
    expect(find.text(Tk.settingsDarkMode.tr), findsOneWidget);
    expect(find.text(Tk.settingsLanguage.tr), findsOneWidget);
    expect(find.text('تواصل معنا'), findsOneWidget);
    expect(find.text(Tk.settingsHelpCenter.tr), findsOneWidget);
    expect(find.text('رَوْنَقُك • RWNQK'), findsOneWidget);
  }

  group('Account & Settings Auth Visibility Tests', () {
    testWidgets(
      '1. Guest hides all authenticated-only options and keeps public options in SettingsScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(
                  AuthSessionState(status: AuthSessionStatus.guest),
                ),
              ),
              ordersProvider.overrideWith(_EmptyOrdersNotifier.new),
              wishlistProvider.overrideWith(_EmptyWishlistNotifier.new),
              firebaseAppCheckServiceProvider.overrideWithValue(
                _PassingAppCheckService(),
              ),
              notificationPermissionProvider.overrideWith((ref) async => false),
              twoFactorSettingsNotifierProvider.overrideWith(
                _EmptyTwoFactorSettingsNotifier.new,
              ),
            ],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('أهلاً بك عزيزي الزائر'), findsOneWidget);
        expectAuthOptionsHiddenInSettings();
        expectPublicOptionsVisibleInSettings();
      },
    );

    testWidgets(
      '2. Authenticated user sees full account options and public options in SettingsScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(
                  AuthSessionState(
                    status: AuthSessionStatus.authenticated,
                    token: 'valid_token',
                    customer: testCustomer,
                  ),
                ),
              ),
              ordersProvider.overrideWith(_EmptyOrdersNotifier.new),
              wishlistProvider.overrideWith(_EmptyWishlistNotifier.new),
              firebaseAppCheckServiceProvider.overrideWithValue(
                _PassingAppCheckService(),
              ),
              notificationPermissionProvider.overrideWith((ref) async => false),
              twoFactorSettingsNotifierProvider.overrideWith(
                _EmptyTwoFactorSettingsNotifier.new,
              ),
            ],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('أحمد'), findsOneWidget);
        expect(find.text('تفضيلات التسوق والشحن'), findsOneWidget);
        expect(find.text('الأمان وحماية الحساب'), findsOneWidget);
        expect(find.text('كلمة المرور والأمان'), findsOneWidget);
        expect(find.text('المصادقة الثنائية'), findsOneWidget);
        expect(find.text('إدارة الجلسة'), findsOneWidget);
        expectPublicOptionsVisibleInSettings();
      },
    );

    testWidgets(
      '3. Session expiration immediately hides authenticated-only options',
      (tester) async {
        final notifier = _TestAuthSessionNotifier(
          AuthSessionState(
            status: AuthSessionStatus.authenticated,
            token: 'valid_token',
            customer: testCustomer,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(() => notifier),
              ordersProvider.overrideWith(_EmptyOrdersNotifier.new),
              wishlistProvider.overrideWith(_EmptyWishlistNotifier.new),
              firebaseAppCheckServiceProvider.overrideWithValue(
                _PassingAppCheckService(),
              ),
              notificationPermissionProvider.overrideWith((ref) async => false),
              twoFactorSettingsNotifierProvider.overrideWith(
                _EmptyTwoFactorSettingsNotifier.new,
              ),
            ],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('الأمان وحماية الحساب'), findsOneWidget);

        // Simulate session expiration -> unauthenticated
        notifier.setSession(
          AuthSessionState(status: AuthSessionStatus.unauthenticated),
        );
        await tester.pumpAndSettle();

        expectAuthOptionsHiddenInSettings();
        expect(find.text('أحمد'), findsNothing);
        expectPublicOptionsVisibleInSettings();
      },
    );

    testWidgets(
      '4. Checking session (bootstrapping with cached customer) does NOT flash authenticated options',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(
                () => _TestAuthSessionNotifier(
                  AuthSessionState(
                    status: AuthSessionStatus.authenticating,
                    token: 'pending_token',
                    customer: testCustomer,
                    isBootstrapping: true,
                  ),
                ),
              ),
              ordersProvider.overrideWith(_EmptyOrdersNotifier.new),
              wishlistProvider.overrideWith(_EmptyWishlistNotifier.new),
              firebaseAppCheckServiceProvider.overrideWithValue(
                _PassingAppCheckService(),
              ),
              notificationPermissionProvider.overrideWith((ref) async => false),
              twoFactorSettingsNotifierProvider.overrideWith(
                _EmptyTwoFactorSettingsNotifier.new,
              ),
            ],
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pump();

        expect(find.text('جاري التحقق من الجلسة...'), findsOneWidget);
        expect(find.text('أحمد'), findsNothing);
        expect(find.text('أهلاً بك عزيزي الزائر'), findsNothing);
        expectAuthOptionsHiddenInSettings();
        expectPublicOptionsVisibleInSettings();
      },
    );

    testWidgets(
      '5. ProfileScreen hides personal info, edit button, and stats for guest and checking-session states',
      (tester) async {
        final notifier = _TestAuthSessionNotifier(
          AuthSessionState(
            status: AuthSessionStatus.authenticating,
            token: 'pending_token',
            customer: testCustomer,
            isBootstrapping: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionProvider.overrideWith(() => notifier),
              ordersProvider.overrideWith(_EmptyOrdersNotifier.new),
              wishlistProvider.overrideWith(_EmptyWishlistNotifier.new),
            ],
            child: const MaterialApp(home: ProfileScreen()),
          ),
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byIcon(Icons.edit_note_rounded), findsNothing);
        expect(find.text('أحمد'), findsNothing);
        expect(find.text('ahmed@rawnaqk.com'), findsNothing);
        expect(find.text('العناوين المحفوظة'), findsNothing);

        // Transition to guest
        notifier.setSession(AuthSessionState(status: AuthSessionStatus.guest));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.edit_note_rounded), findsNothing);
        expect(find.text('أحمد'), findsNothing);
        expect(find.text('ahmed@rawnaqk.com'), findsNothing);
        expect(find.text('العناوين المحفوظة'), findsNothing);

        // Transition to authenticated
        notifier.setSession(
          AuthSessionState(
            status: AuthSessionStatus.authenticated,
            token: 'valid_token',
            customer: testCustomer,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.edit_note_rounded), findsOneWidget);
        expect(find.text('أحمد'), findsWidgets);
        expect(find.text('ahmed@rawnaqk.com'), findsOneWidget);
        expect(find.text('العناوين المحفوظة'), findsOneWidget);
      },
    );

    test('6. Guest mode is persisted across app restarts and restored by bootstrapSession', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemoryTokenStorage();

      final container1 = ProviderContainer(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authTokenStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container1.dispose);

      await container1.read(authSessionProvider.notifier).enterGuestMode();
      expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);

      // Simulate fresh app launch with same SharedPreferences and empty token
      final container2 = ProviderContainer(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authTokenStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container2.dispose);

      await container2.read(authSessionProvider.notifier).bootstrapSession();
      final restored = container2.read(authSessionProvider);
      expect(restored.status, AuthSessionStatus.guest);
      expect(restored.isGuest, isTrue);

      // Clear session removes persisted guest mode
      await container2.read(authSessionProvider.notifier).clearSession();
      expect(prefs.getBool(LocalStorageKeys.guestMode), isNull);
    });

    test('6. Guest mode is persisted across app restarts and restored by bootstrapSession', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = _InMemoryTokenStorage();

      final container1 = ProviderContainer(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authTokenStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container1.dispose);

      await container1.read(authSessionProvider.notifier).enterGuestMode();
      expect(prefs.getBool(LocalStorageKeys.guestMode), isTrue);

      // Simulate fresh app launch with same SharedPreferences and empty token
      final container2 = ProviderContainer(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authTokenStorageProvider.overrideWithValue(storage),
        ],
      );
      addTearDown(container2.dispose);

      await container2.read(authSessionProvider.notifier).bootstrapSession();
      final restored = container2.read(authSessionProvider);
      expect(restored.status, AuthSessionStatus.guest);
      expect(restored.isGuest, isTrue);

      // Clear session removes persisted guest mode
      await container2.read(authSessionProvider.notifier).clearSession();
      expect(prefs.getBool(LocalStorageKeys.guestMode), isNull);
    });
  });
}

class _InMemoryTokenStorage implements IAuthTokenStorage {
  String? _token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async => _token = token.trim();

  @override
  Future<void> clearToken() async => _token = null;
}
