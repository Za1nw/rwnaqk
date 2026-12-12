import 'dart:async';
import 'dart:collection';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_messaging_service.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

import '../data/models/app_notification_item.dart';
import '../providers/notifications_providers.dart';
import '../widgets/in_app_notification_banner.dart';
import '../widgets/notification_details_dialog.dart';
import 'notification_navigation_handler.dart';

final fcmNotificationServiceProvider = Provider<FcmNotificationService>((ref) {
  final service = FcmNotificationService(ref);
  ref.onDispose(service.dispose);
  return service;
});

class FcmNotificationService {
  FcmNotificationService(
    this.ref, {
    FirebaseMessagingService? firebase,
    bool Function()? firebaseAvailable,
  }) : _firebase = firebase ?? FirebaseMessagingService.instance,
       _firebaseAvailable =
           firebaseAvailable ?? (() => Firebase.apps.isNotEmpty) {
    navigation = NotificationNavigationHandler(
      authorize: (id) => ref.read(notificationsRepositoryProvider).get(id),
      resolve: _resolve,
      open: _open,
      sessionKey: _sessionKey,
    );
  }
  final Ref ref;
  late final NotificationNavigationHandler navigation;
  final FirebaseMessagingService _firebase;
  final bool Function() _firebaseAvailable;
  final LinkedHashSet<String> _foregroundSeen = LinkedHashSet();
  final Set<String> _foregroundInFlight = {};
  AppNotificationItem? _pending;
  String? _registeredToken;
  String? _registeredSession;
  bool _started = false;
  bool _stopping = false;
  String? _logoutSession;
  bool _disposed = false;
  Timer? _tokenRetryTimer;
  Future<void> _sync = Future.value();

  String? _sessionKey() {
    if (_disposed || !ref.mounted) return null;
    final session = ref.read(authSessionProvider);
    return session.isVerifiedAuthenticated
        ? '${session.customerId}:${session.sessionGeneration}'
        : null;
  }

  void start() {
    if (_started || !_firebaseAvailable()) return;
    _started = true;
    _firebase.onForegroundNotification = (message) =>
        supervise(() => _foreground(message));
    _firebase.onNotificationOpened = (message) => supervise(() async {
      final item = _fromMessage(message);
      if (_sessionKey() == null) {
        _pending = item;
        return;
      }
      await openItem(item);
    }, visible: true);
    _firebase.registerBackendTokenSync((token) => synchronize(token: token));
    _firebase.drainPendingOpens();
  }

  @visibleForTesting
  AppNotificationItem fromMessage(RemoteMessage message) =>
      _fromMessage(message);

  AppNotificationItem _fromMessage(RemoteMessage message) =>
      AppNotificationItem.fromJson({
        ...message.data,
        'title': message.notification?.title ?? message.data['title'] ?? '',
        'body': message.notification?.body ?? message.data['body'] ?? '',
      });

  /// Serialized with logout so no registration can overtake current-device removal.
  Future<void> synchronize({String? token}) {
    final work = _sync.then((_) async {
      if (_disposed || _stopping || !_firebaseAvailable()) return;
      final session = _sessionKey();
      if (session == null) {
        if (_registeredToken != null) {
          // A forced session expiry cannot call the authenticated removal API.
          // Revoke the device registration so it cannot receive private pushes.
          // ignore: deprecated_member_use
          await _firebase.messaging.deleteToken().timeout(
            const Duration(seconds: 10),
          );
          _registeredToken = null;
        }
        _registeredSession = null;
        for (final topic in ['all_customers', 'promotions']) {
          if (!kIsWeb) {
            await _firebase.messaging
                .unsubscribeFromTopic(topic)
                .timeout(const Duration(seconds: 10));
          }
        }
        return;
      }
      final deviceToken = token ?? await _firebase.getDeviceToken();
      if (deviceToken == null) {
        _registeredSession = null;
        _scheduleTokenRetry(session);
        return;
      }
      _tokenRetryTimer?.cancel();
      if (_sessionKey() != session || _stopping) return;
      if (_registeredToken != deviceToken || _registeredSession != session) {
        await ref
            .read(notificationsRepositoryProvider)
            .registerToken(
              deviceToken,
              kIsWeb ? 'web' : defaultTargetPlatform.name,
            );
        if (_sessionKey() != session || _stopping) return;
        _registeredToken = deviceToken;
        _registeredSession = session;
      }
      // Flutter web has no topic subscription API. Server registration manages those subscriptions.
      if (!kIsWeb) {
        for (final topic in ['all_customers', 'promotions']) {
          if (_sessionKey() != session || _stopping) return;
          await _firebase.messaging
              .subscribeToTopic(topic)
              .timeout(const Duration(seconds: 10));
          debugPrint('[FCM] Subscribed to topic: $topic');
        }
      }
    });
    // Keep the serial chain usable after failure; the returned future still reports the error.
    _sync = work.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        // The original future reports to its caller; reset registration for a later retry.
        _registeredSession = null;
      },
    );
    return work;
  }

  Future<void> beforeLogout() async {
    _logoutSession = _sessionKey();
    _stopping = true;
    try {
      await _sync;
      if (!_firebaseAvailable()) return;
      final token = _registeredToken ?? await _firebase.getDeviceToken();
      try {
        if (token != null && _sessionKey() != null) {
          await ref.read(notificationsRepositoryProvider).removeToken(token);
        }
      } finally {
        if (!kIsWeb) {
          for (final topic in ['all_customers', 'promotions']) {
            try {
              await _firebase.messaging
                  .unsubscribeFromTopic(topic)
                  .timeout(const Duration(seconds: 10));
            } catch (_) {
              // Best-effort topic cleanup; still proceed to deleteToken().
            }
          }
        }
        // Even if the API is offline, attempt to revoke delivery on this device.
        // ignore: deprecated_member_use
        await _firebase.messaging.deleteToken().timeout(
          const Duration(seconds: 10),
        );
      }
    } finally {
      _registeredSession = null;
      _registeredToken = null;
      _pending = null;
      _foregroundSeen.clear();
    }
  }

  Future<void> sessionChanged() async {
    if (_sessionKey() != _logoutSession) _stopping = false;
    start();
    final pending = _pending;
    if (pending != null && _sessionKey() != null) {
      _pending = null;
      await openItem(pending);
    }
    await synchronize();
  }

  Future<void> syncCartReminder() async {
    if (_sessionKey() == null || _stopping) return;
    await ref
        .read(notificationsRepositoryProvider)
        .syncCartReminder(hasItems: ref.read(cartProvider).isNotEmpty);
  }

  @visibleForTesting
  Future<void> handleForeground(RemoteMessage message) => _foreground(message);

  Future<void> _foreground(RemoteMessage message) async {
    final session = _sessionKey();
    if (session == null) return;
    final item = _fromMessage(message);
    final key = '$session:${item.uuid}';
    if (_foregroundSeen.contains(key) || !_foregroundInFlight.add(key)) return;
    try {
      ref.invalidate(notificationsProvider);
      final verified = await ref
          .read(notificationsRepositoryProvider)
          .get(item.id);
      if (_sessionKey() != session || verified.uuid != item.uuid) return;
      _foregroundSeen.add(key);
      if (_foregroundSeen.length > 200) {
        _foregroundSeen.remove(_foregroundSeen.first);
      }
      InAppNotificationBanner.show(
        verified,
        onTap: () => supervise(() => openItem(verified), visible: true),
      );
    } finally {
      _foregroundInFlight.remove(key);
    }
  }

  Future<void> openItem(
    AppNotificationItem item, {
    bool fromHistory = false,
  }) async {
    final opened = await navigation.handle(item, deduplicate: !fromHistory);
    if (opened && !item.isRead && ref.mounted) {
      await ref.read(notificationsProvider.notifier).markRead(item.id);
    }
  }

  Future<NotificationDestination> _resolve(AppNotificationItem item) async {
    switch (item.type) {
      case 'product':
        final id = item.payload['product_id']?.toString() ?? '';
        if (int.tryParse(id) == null) {
          throw const FormatException('Invalid product target');
        }
        final product = await ref
            .read(productsRepositoryProvider)
            .getProductById(id);
        if (product == null) throw StateError('Product unavailable');
        return NotificationDestination(AppRoutes.product, arguments: product);
      case 'collection':
        final slug = item.payload['collection_slug']?.toString() ?? '';
        if (slug.isEmpty || slug.contains('/')) {
          throw const FormatException('Invalid collection target');
        }
        await ref.read(productsRepositoryProvider).getCollectionDetails(slug);
        return NotificationDestination(
          AppRoutes.collectionDetails,
          arguments: slug,
        );
      case 'order':
        final id = item.payload['order_id']?.toString() ?? '';
        if (int.tryParse(id) == null) {
          throw const FormatException('Invalid order target');
        }
        final order = await ref.read(ordersRepositoryProvider).getOrderById(id);
        if (order == null) throw StateError('Order unavailable');
        return NotificationDestination(
          AppRoutes.orderDetails,
          arguments: order,
        );
      default:
        return NotificationNavigationHandler.simpleDestination(item.type);
    }
  }

  Future<void> _open(
    AppNotificationItem item,
    NotificationDestination target,
  ) async {
    final navigator = appNavigatorKey.currentState;
    final session = _sessionKey();
    if (navigator == null) throw StateError('Navigator not ready');
    ref.read(mainNavigationProvider.notifier).changeTab(target.cart ? 3 : 0);
    // Navigator futures complete when routes are popped, so they must not be awaited here.
    if (target.route != null) {
      final hasMainRoot = navigator.widget.initialRoute == AppRoutes.main;
      if (hasMainRoot) {
        navigator.pushNamedAndRemoveUntil(
          target.route!,
          (route) => route.settings.name == AppRoutes.main,
          arguments: target.arguments,
        );
      } else {
        navigator.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
        navigator.pushNamed(target.route!, arguments: target.arguments);
      }
    } else {
      navigator.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
      if (!target.cart) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_disposed && navigator.mounted && _sessionKey() == session) {
            showDialog<void>(
              context: navigator.context,
              builder: (_) => NotificationDetailsDialog(notification: item),
            );
          }
        });
      }
    }
  }

  void supervise(Future<void> Function() action, {bool visible = false}) {
    unawaited(
      action().catchError((Object error, StackTrace stack) {
        _report(error, stack);
        if (visible) {
          AppNotifier.error(
            'تعذّر فتح الإشعار. قد يكون المورد غير متاح؛ حاول مجددًا من سجل الإشعارات.',
            isKey: false,
          );
        }
      }),
    );
  }

  void _report(Object error, StackTrace stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError(
          'Notification operation failed (${error.runtimeType})',
        ),
        stack: stack,
        library: 'notifications',
      ),
    );
  }

  void _scheduleTokenRetry(String session) {
    if (_disposed || _stopping || (_tokenRetryTimer?.isActive ?? false)) return;
    _tokenRetryTimer = Timer(const Duration(seconds: 4), () {
      if (_disposed || _stopping || _sessionKey() != session) return;
      supervise(() => synchronize());
    });
  }

  void dispose() {
    _disposed = true;
    _tokenRetryTimer?.cancel();
    InAppNotificationBanner.dismiss();
    if (_started) {
      _firebase.onForegroundNotification = null;
      _firebase.onNotificationOpened = null;
    }
  }
}

class NotificationLifecycle extends ConsumerStatefulWidget {
  const NotificationLifecycle({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<NotificationLifecycle> createState() =>
      _NotificationLifecycleState();
}

class _NotificationLifecycleState extends ConsumerState<NotificationLifecycle>
    with WidgetsBindingObserver {
  Timer? _cartDebounce;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      authSessionProvider.select(
        (s) => (s.status, s.customerId, s.sessionGeneration),
      ),
      (_, next) => _scheduleSync(),
      fireImmediately: true,
    );
    ref.listenManual(
      cartProvider.select((s) => s.itemCount),
      (_, next) => _scheduleCartSync(),
    );
  }

  void _scheduleCartSync() {
    _cartDebounce?.cancel();
    _cartDebounce = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final service = ref.read(fcmNotificationServiceProvider);
      service.supervise(service.syncCartReminder);
    });
  }

  void _scheduleSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final service = ref.read(fcmNotificationServiceProvider);
      service.supervise(service.sessionChanged);
      _scheduleCartSync();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleSync();
      ref.invalidate(notificationsProvider);
    }
  }

  @override
  void dispose() {
    _cartDebounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
