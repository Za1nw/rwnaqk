import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// Global navigation and overlay keys for native Flutter routing
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Tracks active routes on the root navigator so stack-depth policies can be
/// enforced without coupling views or controllers to navigation internals.
class AppRouteStackObserver extends NavigatorObserver {
  final List<Route<dynamic>> _history = <Route<dynamic>>[];

  Iterable<Route<dynamic>> _activeHistory(NavigatorState? currentNavigator) {
    if (currentNavigator == null) return const Iterable.empty();
    return _history.where((route) => route.navigator == currentNavigator);
  }

  /// Number of [AppRoutes.product] routes currently in the active stack.
  int productDetailsCountFor(NavigatorState? currentNavigator) =>
      _activeHistory(currentNavigator)
          .where((route) => route.settings.name == AppRoutes.product)
          .length;

  /// Whether the top-most route in the active stack is [AppRoutes.product].
  bool isTopRouteProductDetailsFor(NavigatorState? currentNavigator) {
    final active = _activeHistory(currentNavigator).toList(growable: false);
    if (active.isEmpty) return false;
    return active.last.settings.name == AppRoutes.product;
  }

  /// Oldest [AppRoutes.product] route in the active stack, if any.
  Route<dynamic>? oldestProductDetailsRouteFor(
    NavigatorState? currentNavigator,
  ) {
    for (final route in _activeHistory(currentNavigator)) {
      if (route.settings.name == AppRoutes.product) {
        return route;
      }
    }
    return null;
  }

  @visibleForTesting
  void reset() => _history.clear();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _history.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _history.remove(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _history.remove(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    final oldIndex = oldRoute != null ? _history.indexOf(oldRoute) : -1;
    if (oldIndex != -1) {
      if (newRoute != null) {
        _history[oldIndex] = newRoute;
      } else {
        _history.removeAt(oldIndex);
      }
      return;
    }
    if (newRoute != null) {
      _history.add(newRoute);
    }
  }
}

/// Unified application navigator replacing GetX navigation.
abstract final class AppNav {
  const AppNav._();

  static final AppRouteStackObserver routeObserver = AppRouteStackObserver();

  static GlobalKey<NavigatorState> get navigatorKey => appNavigatorKey;
  static GlobalKey<ScaffoldMessengerState> get scaffoldMessengerKey =>
      appScaffoldMessengerKey;

  static BuildContext? get currentContext => appNavigatorKey.currentContext;
  static BuildContext? get context => currentContext;

  static String? currentRoute;
  static Object? currentArguments;

  static OverlayState? get overlay => appNavigatorKey.currentState?.overlay;

  /// Navigate to named route.
  ///
  /// When navigating to [AppRoutes.product] and the stack already holds
  /// [AppEnv.productDetailsMaxStack] product details routes, the top product
  /// details route is replaced (or the oldest one removed if another route sits
  /// on top) so back navigation remains bounded.
  static Future<T?> toNamed<T extends Object?>(
    String routeName, {
    Object? arguments,
  }) async {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) return null;

    if (routeName == AppRoutes.product) {
      final maxStack = AppEnv.productDetailsMaxStack;
      if (routeObserver.productDetailsCountFor(navigator) >= maxStack) {
        if (routeObserver.isTopRouteProductDetailsFor(navigator)) {
          return navigator.pushReplacementNamed<T, dynamic>(
            routeName,
            arguments: arguments,
          );
        }
        final oldestProductRoute = routeObserver.oldestProductDetailsRouteFor(
          navigator,
        );
        if (oldestProductRoute != null && oldestProductRoute.isActive) {
          navigator.removeRoute(oldestProductRoute);
        }
      }
    }

    return navigator.pushNamed<T>(routeName, arguments: arguments);
  }

  /// Replace current route with named route.
  static Future<T?> offNamed<T extends Object?, TO extends Object?>(
    String routeName, {
    TO? result,
    Object? arguments,
  }) async {
    return appNavigatorKey.currentState?.pushReplacementNamed<T, TO>(
      routeName,
      result: result,
      arguments: arguments,
    );
  }

  /// Push named route and remove routes until predicate returns true.
  static Future<T?> offAllNamed<T extends Object?>(
    String routeName, {
    bool Function(Route<dynamic>)? predicate,
    Object? arguments,
  }) async {
    return appNavigatorKey.currentState?.pushNamedAndRemoveUntil<T>(
      routeName,
      predicate ?? (route) => false,
      arguments: arguments,
    );
  }

  /// Pop current route.
  static void back<T extends Object?>([T? result]) {
    if (appNavigatorKey.currentState?.canPop() ?? false) {
      appNavigatorKey.currentState?.pop<T>(result);
    }
  }

  /// Check whether navigator can pop.
  static bool canPop() => appNavigatorKey.currentState?.canPop() ?? false;

  /// Display a modal bottom sheet using root navigator.
  static Future<T?> bottomSheet<T>({
    required Widget child,
    bool isScrollControlled = true,
    Color backgroundColor = Colors.transparent,
    ShapeBorder? shape,
    bool enableDrag = true,
    bool isDismissible = true,
  }) {
    final context = currentContext;
    if (context == null) return Future.value(null);

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
      shape: shape,
      enableDrag: enableDrag,
      isDismissible: isDismissible,
      builder: (_) => child,
    );
  }

  /// Display an alert dialog using root navigator.
  static Future<T?> dialog<T>({
    required Widget child,
    bool barrierDismissible = true,
  }) {
    final context = currentContext;
    if (context == null) return Future.value(null);

    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => child,
    );
  }
}
