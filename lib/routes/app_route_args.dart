abstract final class AppRouteArgs {
  static const otpFlow = 'otp_flow';
  static const target = 'target';
  static const loginPhone = 'login_phone';
  @Deprecated('Use loginPhone')
  static const loginEmail = loginPhone;
  static const loginPassword = 'login_password';
  static const challengeId = 'challenge_id';
  static const customerId = 'customer_id';
  static const returnRoute = 'return_route';
  static const returnArgs = 'return_args';
}

enum OtpFlow { forgotPassword, phoneVerification, twoFactorLogin }
