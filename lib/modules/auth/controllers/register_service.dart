import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/services/geo/geo_lookup_api_service.dart';
import 'package:rwnaqk_frontend/modules/auth/data/repositories/auth_repository.dart';

class RegisterResult {
  const RegisterResult({
    required this.message,
    this.requiresPhoneVerification = false,
    this.isBanned = false,
    this.challengeId,
    this.customerId,
  });

  final String message;
  final bool requiresPhoneVerification;
  final bool isBanned;
  final String? challengeId;
  final int? customerId;
}

class RegisterService {
  RegisterService(
    this._authRepository,
    this._session,
    this._geoLookupApiService,
  );

  final IAuthRepository _authRepository;
  final AuthSessionNotifier _session;
  final GeoLookupApiService _geoLookupApiService;

  final List<String> governorates = <String>[];
  String _defaultCountryName = 'اليمن';

  Future<void> loadGovernorates({bool forceRefresh = false}) async {
    if (!forceRefresh && governorates.isNotEmpty) return;

    try {
      final yemenLookup = await _geoLookupApiService.yemenGovernorates(
        forceRefresh: forceRefresh,
      );
      if (yemenLookup == null || yemenLookup.governorates.isEmpty) {
        if (governorates.isEmpty) {
          governorates.addAll(GeoLookupApiService.defaultYemenGovernorates);
        }
        return;
      }

      if (yemenLookup.countryName.trim().isNotEmpty) {
        _defaultCountryName = yemenLookup.countryName;
      }
      governorates
        ..clear()
        ..addAll(yemenLookup.governorates.map((item) => item.name));
    } catch (error, stackTrace) {
      debugPrint(
        '[RegisterService] Governorate lookup failed: $error\n$stackTrace',
      );
      if (governorates.isEmpty) {
        governorates.addAll(GeoLookupApiService.defaultYemenGovernorates);
      }
    }
  }

  String? defaultGovernorate() {
    if (governorates.isEmpty) return 'صنعاء';
    if (governorates.contains('صنعاء')) return 'صنعاء';
    return governorates.first;
  }

  String defaultCountryName() => _defaultCountryName;

  bool canRegister({
    required bool isFormValid,
    required String? gender,
    required String? governorate,
    required String password,
    required String passwordConfirmation,
    required bool agreed,
  }) {
    return isFormValid &&
        gender != null &&
        gender.trim().isNotEmpty &&
        governorate != null &&
        governorate.trim().isNotEmpty &&
        password == passwordConfirmation &&
        agreed;
  }

  Future<RegisterResult> register({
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
  }) async {
    final result = await _authRepository.register(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      email: email,
      country: country,
      governorate: governorate,
      password: password,
      passwordConfirmation: passwordConfirmation,
      termsAccepted: termsAccepted,
      privacyPolicyAccepted: privacyPolicyAccepted,
      gender: gender,
    );

    if (result.isBanned || result.customer?.isBanned == true) {
      await _session.markAsBanned(
        customerPayload: result.customer,
        reason: result.message,
      );
      return RegisterResult(
        message: result.message ?? 'الحساب موقوف.',
        isBanned: true,
      );
    }

    if (result.isSuccess && result.token != null && result.customer != null) {
      await _session.startSession(
        accessToken: result.token!,
        customerPayload: result.customer,
      );
    }

    return RegisterResult(
      message: result.message ?? 'أرسلنا رمز التحقق إلى رقم الهاتف.',
      requiresPhoneVerification: result.requiresPhoneVerification,
      challengeId: result.challengeId,
      customerId: result.customerId,
    );
  }
}
