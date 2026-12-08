import 'package:rwnaqk_frontend/core/utils/app_mask_utils.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';

enum RecoveryMethod { sms }

class OtpVerificationResult {
  const OtpVerificationResult({required this.success, this.message});

  final bool success;
  final String? message;
}

class ForgotPasswordService {
  ForgotPasswordService(this._authRepository);

  final IAuthRepository _authRepository;

  String resolveTarget(String phone) => phone.trim();

  String resolveMaskedTarget({required String target}) =>
      AppMaskUtils.maskPhone(target);

  bool isValidOtp(String otp) => RegExp(r'^\d{6}$').hasMatch(otp.trim());

  bool canSaveNewPassword({
    required bool isFormValid,
    required String password,
    required String confirmPassword,
  }) {
    return isFormValid && password == confirmPassword;
  }

  Future<PhoneOtpChallenge> requestPasswordReset({required String phone}) =>
      _authRepository.requestPasswordReset(phone: phone.trim());

  Future<void> resetPassword({
    required String phone,
    required String challengeId,
    required String code,
    required String password,
  }) {
    return _authRepository.resetPassword(
      phone: phone.trim(),
      challengeId: challengeId,
      code: code.trim(),
      password: password,
    );
  }
}
