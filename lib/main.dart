import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/notifications/services/fcm_notification_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/constants/app_env.dart';
import 'core/constants/local_storage_keys.dart';
import 'core/di/core_providers.dart';
import 'core/localization/app_localizations.dart';
import 'core/routing/app_nav.dart';
import 'core/services/auth/models/auth_session_state.dart';
import 'core/services/cache/app_image_storage_service.dart';
import 'core/services/deep_link/app_deep_link_service.dart';
import 'core/services/firebase/app_firebase_service.dart';
import 'core/services/firebase/firebase_analytics_service.dart';
import 'core/services/firebase/firebase_messaging_service.dart';
import 'core/services/firebase/firebase_providers.dart';
import 'core/theme/dark_theme.dart';
import 'core/theme/light_theme.dart';
import 'modules/customer/providers/customer_profile_providers.dart';
import 'routes/app_router.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ضبط سياسة كاش الذاكرة (RAM) لمحرك فلاتر لحماية الأجهزة الضعيفة من استهلاك الذاكرة
  AppImageStorageService.instance.configureImageMemoryCache();

  // تهيئة خدمات Firebase الأساسية وتفعيل App Check مع انتظار اكتمالهما قبل بدء طلبات API
  try {
    await AppFirebaseService.initialize();
  } catch (e) {
    debugPrint('[main] Firebase initialization error: $e');
  }

  _configureGlobalErrorHandlers();

  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint('Could not load .env file: $e');
  }

  final prefs = await SharedPreferences.getInstance();
  final hasSeenOnboarding =
      prefs.getBool(LocalStorageKeys.onboardingSeen) ?? false;

  final container = ProviderContainer(
    overrides: [sharedPreferencesInstanceProvider.overrideWithValue(prefs)],
  );
  globalProviderContainer = container;

  // حسم حالة الجلسة (مسجل / زائر / غير مسجل) قبل رسم أول شاشة لمنع أي وميض أو شاشة تحميل وسيطة
  container.read(authSessionProvider.notifier).beginInitialization();
  if (hasSeenOnboarding) {
    await container.read(authSessionProvider.notifier).bootstrapSession();
  }

  final initialRoute = resolveInitialRoute(
    hasSeenOnboarding: hasSeenOnboarding,
    session: container.read(authSessionProvider),
  );

  await container.read(appDeepLinkServiceProvider).captureInitialLink();

  Widget buildRootApp() {
    return UncontrolledProviderScope(
      container: container,
      child: NotificationLifecycle(child: MyApp(initialRoute: initialRoute)),
    );
  }

  runApp(buildRootApp());
  _scheduleFirstLaunchNotificationPermissionRequest();
  _scheduleDeepLinkHandling(container);
}

void _scheduleDeepLinkHandling(ProviderContainer container) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final deepLinks = container.read(appDeepLinkServiceProvider);
    deepLinks.startListening(
      readSession: () => container.read(authSessionProvider),
    );
    deepLinks.consumePendingNavigation(container.read(authSessionProvider));
  });
}

void _configureGlobalErrorHandlers() {
  final previousFlutterOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    previousFlutterOnError?.call(details);
    if (Firebase.apps.isNotEmpty) {
      unawaited(FirebaseCrashlytics.instance.recordFlutterFatalError(details));
    }
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    if (Firebase.apps.isNotEmpty) {
      unawaited(
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
    }
    return true;
  };
}

void _scheduleFirstLaunchNotificationPermissionRequest() {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // انتظر ظهور أول إطار واستقرار الواجهة قبل عرض نافذة النظام.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 800), () async {
        final lifecycleState = WidgetsBinding.instance.lifecycleState;
        if (lifecycleState != null &&
            lifecycleState != AppLifecycleState.resumed) {
          return;
        }

        await FirebaseMessagingService.instance
            .requestNotificationPermissionOnFirstLaunch();
        globalProviderContainer.invalidate(notificationPermissionProvider);
      }),
    );
  });
}

/// تحديد الشاشة الأولى للتطبيق انطلاقاً من حالة المصادقة المركزية المحسومة
String resolveInitialRoute({
  required bool hasSeenOnboarding,
  required AuthSessionState session,
}) {
  if (!hasSeenOnboarding) {
    return AppRoutes.onboarding;
  }

  switch (session.status) {
    case AuthSessionStatus.authenticated:
    case AuthSessionStatus.guest:
      return AppRoutes.main;
    case AuthSessionStatus.emailVerificationRequired:
      return AppRoutes.emailVerify;
    case AuthSessionStatus.twoFactorChallengeRequired:
      return AppRoutes.twoFactorChallenge;
    case AuthSessionStatus.banned:
      return AppRoutes.banned;
    case AuthSessionStatus.serverError:
      return AppRoutes.networkError;
    case AuthSessionStatus.appCheckFailed:
      return AppRoutes.appCheckError;
    case AuthSessionStatus.initializing:
    case AuthSessionStatus.authenticating:
    case AuthSessionStatus.unauthenticated:
      return AppRoutes.login;
  }
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key, this.initialRoute = AppRoutes.onboarding});

  final String initialRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider);
    final locale = ref.watch(appLocaleProvider);

    return MaterialApp(
      navigatorKey: appNavigatorKey,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      title: AppEnv.appName,
      debugShowCheckedModeBanner: false,
      initialRoute: initialRoute,
      navigatorObservers: [
        FirebaseAnalyticsService.instance.observer,
        AppNav.routeObserver,
      ],
      onGenerateRoute: AppRouter.onGenerateRoute,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
