import 'package:rwnaqk_frontend/core/constants/app_env.dart';

abstract class LocalStorageKeys {
  static String get onboardingSeen => AppEnv.storageOnboardingKey;
  static String get authToken => AppEnv.storageAuthTokenKey;
  static const String searchHistory = 'rwnaqk_search_history';
  static const String guestMode = 'rwnaqk_guest_mode';
  static const String notificationPermissionPromptHandled =
      'rwnaqk_notification_permission_prompt_handled';
}
