import 'dart:collection';

import '../data/models/app_notification_item.dart';

import 'package:rwnaqk_frontend/routes/app_routes.dart';

class NotificationDestination {
  const NotificationDestination(
    this.route, {
    this.arguments,
    this.cart = false,
  });
  final String? route;
  final Object? arguments;
  final bool cart;
}

/// Validates server eligibility and resources before changing the navigation stack.
/// Callers provide platform navigation, allowing real back-stack behavior to be tested.
class NotificationNavigationHandler {
  NotificationNavigationHandler({
    required this.authorize,
    required this.resolve,
    required this.open,
    required this.sessionKey,
  });
  final Future<AppNotificationItem?> Function(int) authorize;
  final Future<NotificationDestination> Function(AppNotificationItem) resolve;
  final Future<void> Function(AppNotificationItem, NotificationDestination)
  open;
  final String? Function() sessionKey;
  final LinkedHashSet<String> _handled = LinkedHashSet();
  final Set<String> _inFlight = {};

  Future<bool> handle(
    AppNotificationItem item, {
    bool deduplicate = true,
  }) async {
    final session = sessionKey();
    if (session == null) return false;
    final key = '$session:${item.uuid}';
    if (_inFlight.contains(key) || (deduplicate && _handled.contains(key))) {
      return false;
    }
    _inFlight.add(key);
    try {
      final verified = await authorize(item.id);
      if (verified == null || verified.uuid != item.uuid || sessionKey() != session) {
        return false;
      }
      final destination = await resolve(verified);
      if (sessionKey() != session) return false;
      await open(verified, destination);
      _handled.add(key);
      if (_handled.length > 200) _handled.remove(_handled.first);
      return true;
    } finally {
      _inFlight.remove(key);
    }
  }

  static NotificationDestination simpleDestination(String type) =>
      switch (type) {
        'general' => const NotificationDestination(null),
        'discount' => const NotificationDestination(AppRoutes.flashSale),
        'cart' => const NotificationDestination(null, cart: true),
        _ => throw const FormatException('Unsupported notification type'),
      };
}
