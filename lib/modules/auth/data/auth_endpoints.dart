/// Actual Laravel Customer authentication routes.
abstract final class AuthEndpoints {
  static const String register = '/api/v1/customer/auth/register';
  static const String verifyRegistrationPhone =
      '/api/v1/customer/auth/register/verify-phone';
  static const String resendRegistrationOtp =
      '/api/v1/customer/auth/phone/verification-code';
  static const String login = '/api/v1/customer/auth/login';
  static const String requestPasswordReset =
      '/api/v1/customer/auth/password/reset/request';
  static const String resetPassword = '/api/v1/customer/auth/password/reset';
  static const String me = '/api/v1/customer/auth/me';
  static const String logout = '/api/v1/customer/auth/logout';
  static const String updateProfile = '/api/v1/customer/auth/profile';
  static const String changePassword = '/api/v1/customer/auth/password';
  static const String requestPhoneChange =
      '/api/v1/customer/auth/phone/change/request';
  static const String verifyPhoneChange =
      '/api/v1/customer/auth/phone/change/verify';
  static const String sessions = '/api/v1/customer/auth/sessions';
  static String revokeSession(int id) => '/api/v1/customer/auth/sessions/$id';
  static const String revokeOtherSessions =
      '/api/v1/customer/auth/sessions/revoke-others';
  static const String accountDeletionRequestOtp =
      '/api/v1/account-deletion/request-otp';
  static const String accountDeletionVerifyOtp =
      '/api/v1/account-deletion/verify-otp';
  static const String accountDeletionRequest =
      '/api/v1/account-deletion/request';
  static const String accountDeletionStatus =
      '/api/v1/account-deletion/status';
  static const String accountDeletionCancel =
      '/api/v1/account-deletion/cancel';
}
