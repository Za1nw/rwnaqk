import 'package:rwnaqk_frontend/modules/auth/controllers/login_service.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/user_session_model.dart';

class PhoneOtpChallenge {
  const PhoneOtpChallenge({
    required this.challengeId,
    this.customerId,
    this.message,
  });

  final String challengeId;
  final int? customerId;
  final String? message;
}

/// عقد مستودع المصادقة النقي
///
/// مستقل تماماً عن أي حزمة إدارة حالة، ويعمل كجسر موحد لعمليات الحسابات.
abstract class IAuthRepository {
  Future<LoginResult> login({
    required String phone,
    required String password,
    String? code,
    String? recoveryCode,
    String? deviceName,
  });

  Future<LoginResult> register({
    required String firstName,
    required String lastName,
    required String phone,
    required String email,
    required String country,
    required String governorate,
    required String password,
    required String passwordConfirmation,
    required bool termsAccepted,
    required bool privacyPolicyAccepted,
    String? gender,
    String? deviceName,
  });

  Future<LoginResult> verifyRegistrationPhone({
    required String phone,
    required int customerId,
    required String challengeId,
    required String code,
  });

  Future<PhoneOtpChallenge> resendRegistrationOtp({
    required String phone,
    required int customerId,
  });

  Future<PhoneOtpChallenge> requestPhoneChange({
    required String phone,
    required String currentPassword,
  });

  Future<void> verifyPhoneChange({
    required String phone,
    required String challengeId,
    required String code,
  });

  Future<CustomerModel> me();

  Future<void> logout();

  Future<PhoneOtpChallenge> requestPasswordReset({required String phone});

  Future<void> resetPassword({
    required String phone,
    required String challengeId,
    required String code,
    required String password,
  });

  Future<CustomerModel> updateProfile({
    String? firstName,
    String? lastName,
    String? name,
    String? email,
    String? mobile,
    String? gender,
    String? dateOfBirth,
    String? avatarFilePath,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  });

  Future<List<UserSessionModel>> getSessions();

  Future<void> revokeSession(int id);

  Future<void> revokeOtherSessions();
}
