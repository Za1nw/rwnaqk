import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart'
    show sharedPreferencesInstanceProvider;
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_messaging_service.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifications_test.dart' show FakeAuth, FakeNotificationsRepository;

class RecordingMessaging implements FirebaseMessaging {
  int deletions = 0;
  int tokenCounter = 0;
  bool tokenUnavailable = false;
  final topics = <String>{};
  final unsubscribedTopics = <String>[];

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    tokenCounter++;
    if (tokenUnavailable) return null;
    return tokenCounter == 1 ? 'current-device' : 'new-device-$tokenCounter';
  }

  @override
  Future<void> subscribeToTopic(String topic) async {
    topics.add(topic);
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    topics.remove(topic);
    unsubscribedTopics.add(topic);
  }

  @override
  Future<void> deleteToken() async {
    deletions++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingFirebase extends FirebaseMessagingService {
  RecordingFirebase(RecordingMessaging super.messaging);
}

class SwitchableAuth extends FakeAuth {
  SwitchableAuth([this._initial]);
  final AuthSessionState? _initial;

  @override
  AuthSessionState build() => _initial ?? super.build();

  void signIn({int customerId = 1, int generation = 3}) {
    state = AuthSessionState(
      status: AuthSessionStatus.authenticated,
      customer: CustomerModel(id: customerId),
      sessionGeneration: generation,
    );
  }
}

class RecordingRepository extends FakeNotificationsRepository {
  final registered = <String>[];
  final removed = <String>[];
  bool failRemoval = false;
  @override
  Future<void> registerToken(String token, String platform) async {
    registered.add(token);
  }

  @override
  Future<void> removeToken(String token) async {
    if (failRemoval) throw StateError('offline');
    removed.add(token);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late RecordingRepository repository;
  late RecordingMessaging messaging;
  late ProviderContainer container;
  setUp(() {
    repository = RecordingRepository();
    messaging = RecordingMessaging();
    container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(SwitchableAuth.new),
        notificationsRepositoryProvider.overrideWith((ref) => repository),
        fcmNotificationServiceProvider.overrideWith(
          (ref) => FcmNotificationService(
            ref,
            firebase: RecordingFirebase(messaging),
            firebaseAvailable: () => true,
          ),
        ),
      ],
    );
  });

  testWidgets('token retries back off, stop, and allow later recovery', (
    tester,
  ) async {
    final service = container.read(fcmNotificationServiceProvider);
    messaging.tokenUnavailable = true;
    await service.synchronize();
    expect(messaging.tokenCounter, 1);
    for (final seconds in [4, 8, 16]) {
      final previous = messaging.tokenCounter;
      await tester.pump(Duration(seconds: seconds - 1));
      expect(messaging.tokenCounter, previous);
      await tester.pump(const Duration(seconds: 1));
      expect(messaging.tokenCounter, previous + 1);
    }
    await tester.pump(const Duration(minutes: 2));
    expect(messaging.tokenCounter, 4);
    expect(repository.registered, isEmpty);
    messaging.tokenUnavailable = false;
    await service.synchronize();
    expect(repository.registered, ['new-device-5']);
  });

  test(
    'registers only once per device session, keeps public topics on logout, and registers new token on re-login',
    () async {
      final service = container.read(fcmNotificationServiceProvider);
      await service.synchronize();
      await service.synchronize();
      expect(repository.registered, ['current-device']);
      expect(messaging.topics, {'all_customers', 'promotions'});

      await service.beforeLogout();
      await service.synchronize(token: 'late-refresh');
      expect(repository.removed, ['current-device']);
      expect(repository.registered, ['current-device']);
      expect(messaging.deletions, 1);
      expect(messaging.unsubscribedTopics, isEmpty);
      expect(messaging.topics, {'all_customers', 'promotions'});

      final auth = container.read(authSessionProvider.notifier) as SwitchableAuth;
      auth.signOut();
      await service.sessionChanged();
      expect(repository.registered, ['current-device']);
      expect(messaging.topics, {'all_customers', 'promotions'});

      auth.signIn(customerId: 2, generation: 3);
      await service.sessionChanged();
      expect(repository.registered, ['current-device', 'new-device-2']);
      expect(messaging.topics, {'all_customers', 'promotions'});
    },
  );

  test(
    'does not register a guest, keeps public topics, and revokes old token after forced expiry',
    () async {
      final service = container.read(fcmNotificationServiceProvider);
      await service.synchronize();
      (container.read(authSessionProvider.notifier) as SwitchableAuth).signOut();
      await service.synchronize(token: 'guest-device');
      expect(repository.registered, ['current-device']);
      expect(messaging.deletions, 1);
      expect(messaging.unsubscribedTopics, isEmpty);
      expect(messaging.topics, {'all_customers', 'promotions'});
    },
  );

  test(
    'guest session subscribes to public topics without saving token to backend',
    () async {
      final guestRepo = RecordingRepository();
      final guestMessaging = RecordingMessaging();
      final guestContainer = ProviderContainer.test(
        overrides: [
          authSessionProvider.overrideWith(
            () => SwitchableAuth(
              const AuthSessionState(
                status: AuthSessionStatus.guest,
                sessionGeneration: 1,
              ),
            ),
          ),
          notificationsRepositoryProvider.overrideWith((ref) => guestRepo),
          fcmNotificationServiceProvider.overrideWith(
            (ref) => FcmNotificationService(
              ref,
              firebase: RecordingFirebase(guestMessaging),
              firebaseAvailable: () => true,
            ),
          ),
        ],
      );

      final service = guestContainer.read(fcmNotificationServiceProvider);
      await service.synchronize();
      expect(guestRepo.registered, isEmpty);
      expect(guestMessaging.topics, {'all_customers', 'promotions'});
    },
  );

  test(
    'API removal failure still attempts Firebase revocation, keeps public topics, and propagates failure',
    () async {
      final service = container.read(fcmNotificationServiceProvider);
      await service.synchronize();
      repository.failRemoval = true;
      await expectLater(service.beforeLogout(), throwsStateError);
      expect(messaging.deletions, 1);
      expect(messaging.unsubscribedTopics, isEmpty);
      expect(messaging.topics, {'all_customers', 'promotions'});
      expect(repository.removed, isEmpty);
    },
  );

  test(
    'skips duplicate registerToken and topic subscriptions across restarts for same customer and token',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final firstContainer = ProviderContainer.test(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authSessionProvider.overrideWith(SwitchableAuth.new),
          notificationsRepositoryProvider.overrideWith((ref) => repository),
          fcmNotificationServiceProvider.overrideWith(
            (ref) => FcmNotificationService(
              ref,
              firebase: RecordingFirebase(messaging),
              firebaseAvailable: () => true,
            ),
          ),
        ],
      );

      await firstContainer.read(fcmNotificationServiceProvider).synchronize();
      expect(repository.registered, ['current-device']);
      expect(messaging.topics, {'all_customers', 'promotions'});

      // Simulate app restart with fresh ProviderContainer and same device token.
      final restartMessaging = RecordingMessaging();
      final restartContainer = ProviderContainer.test(
        overrides: [
          sharedPreferencesInstanceProvider.overrideWithValue(prefs),
          authSessionProvider.overrideWith(SwitchableAuth.new),
          notificationsRepositoryProvider.overrideWith((ref) => repository),
          fcmNotificationServiceProvider.overrideWith(
            (ref) => FcmNotificationService(
              ref,
              firebase: RecordingFirebase(restartMessaging),
              firebaseAvailable: () => true,
            ),
          ),
        ],
      );

      await restartContainer.read(fcmNotificationServiceProvider).synchronize();
      expect(repository.registered, ['current-device']);
      expect(restartMessaging.topics, isEmpty);

      // Different customer on the same device must still register.
      (restartContainer.read(authSessionProvider.notifier) as SwitchableAuth)
          .signIn(customerId: 99, generation: 2);
      await restartContainer.read(fcmNotificationServiceProvider).synchronize();
      expect(repository.registered, ['current-device', 'current-device']);
    },
  );
}
