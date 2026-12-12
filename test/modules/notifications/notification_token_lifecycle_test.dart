import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_messaging_service.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';

import 'notifications_test.dart' show FakeAuth, FakeNotificationsRepository;

class RecordingMessaging implements FirebaseMessaging {
  int deletions = 0;
  final topics = <String>{};
  @override
  Future<void> subscribeToTopic(String topic) async {
    topics.add(topic);
  }

  @override
  Future<void> unsubscribeFromTopic(String topic) async {
    topics.remove(topic);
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
  @override
  Future<String?> getDeviceToken() async => 'current-device';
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
        authSessionProvider.overrideWith(FakeAuth.new),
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

  test('registers only once per device session and removes only current token at logout', () async {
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
    expect(messaging.topics, isEmpty);
  });

  test(
    'does not register a guest and revokes local delivery after forced expiry',
    () async {
      final service = container.read(fcmNotificationServiceProvider);
      await service.synchronize();
      (container.read(authSessionProvider.notifier) as FakeAuth).signOut();
      await service.synchronize(token: 'guest-device');
      expect(repository.registered, ['current-device']);
      expect(messaging.deletions, 1);
      expect(messaging.topics, isEmpty);
    },
  );

  test('API removal failure still attempts Firebase revocation and propagates failure', () async {
    final service = container.read(fcmNotificationServiceProvider);
    await service.synchronize();
    repository.failRemoval = true;
    await expectLater(service.beforeLogout(), throwsStateError);
    expect(messaging.deletions, 1);
    expect(messaging.topics, isEmpty);
    expect(repository.removed, isEmpty);
  });
}
