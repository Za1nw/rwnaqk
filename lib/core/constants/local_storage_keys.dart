import 'package:rwnaqk_frontend/core/constants/app_env.dart';

abstract class LocalStorageKeys {
  static String get onboardingSeen => AppEnv.storageOnboardingKey;
  static String get authToken => AppEnv.storageAuthTokenKey;
  static const String searchHistory = 'rwnaqk_search_history';
  static const String guestMode = 'rwnaqk_guest_mode';
  static const String notificationPermissionPromptHandled =
      'rwnaqk_notification_permission_prompt_handled';
  static const String fcmRegisteredToken = 'rwnaqk_fcm_registered_token';
  static const String fcmRegisteredCustomerId =
      'rwnaqk_fcm_registered_customer_id';
  static const String fcmRegisteredAtMs = 'rwnaqk_fcm_registered_at_ms';
  static const String fcmPublicTopicsToken = 'rwnaqk_fcm_public_topics_token';
}
