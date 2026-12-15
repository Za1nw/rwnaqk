import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';

/// حالات جلسة المصادقة المعتمدة هندسياً
enum AuthSessionStatus {
  /// التطبيق يتحقق من حالة الجلسة عند الإقلاع
  initializing,

  /// الجلسة غير مصادقة ولا يوجد توكن صالح
  unauthenticated,

  /// جاري التحقق من التوكن أو تنفيذ المصادقة
  authenticating,

  /// وضع الضيف (المعاينة والتصميم)
  guest,

  /// يلزم التحقق بخطوتين (2FA Challenge) قبل منح الجلسة الكاملة
  twoFactorChallengeRequired,

  /// تم تسجيل الدخول لكن يلزم تأكيد البريد الإلكتروني
  emailVerificationRequired,

  /// تم حظر الحساب من قبل إدارة المتجر
  banned,

  /// تعذر الاتصال بالخادم أو انقطاع الإنترنت عند فحص الجلسة
  serverError,

  /// تعذر التحقق من أمان التطبيق وحمايته عبر App Check
  appCheckFailed,

  /// الجلسة مصادقة بالكامل ومؤكدة مع الخادم
  authenticated,
}

/// بيانات تحدي التحقق بخطوتين المؤقتة في الذاكرة (غير محفورة في التخزين الدائم)
@immutable
class TwoFactorChallengePayload {
  final String email;
  final String password;
  final String? message;

  const TwoFactorChallengePayload({
    required this.email,
    required this.password,
    this.message,
  });
}

/// نموذج حالة جلسة المصادقة النقي غير القابل للتعديل [AuthSessionState]
@immutable
class AuthSessionState {
  final AuthSessionStatus status;
  final String? token;
  final CustomerModel? customer;
  final TwoFactorChallengePayload? twoFactorPayload;
  final int sessionGeneration;
  final String? errorMessage;
  final String? appCheckDiagnosticId;
  final bool isBootstrapping;

  const AuthSessionState({
    this.status = AuthSessionStatus.unauthenticated,
    this.token,
    this.customer,
    this.twoFactorPayload,
    this.sessionGeneration = 0,
    this.errorMessage,
    this.appCheckDiagnosticId,
    this.isBootstrapping = false,
  });

  /// التحقق هل الحساب محظور
  bool get isBanned =>
      status == AuthSessionStatus.banned || (customer?.isBanned == true);

  /// التحقق هل الجلسة مصادقة ومصرح لها بالدخول
  bool get isAuthenticated =>
      !isBanned && status == AuthSessionStatus.authenticated;

  /// التحقق هل التطبيق في مرحلة التهيئة الأولية للجلسة
  bool get isInitializing => status == AuthSessionStatus.initializing;

  /// التحقق هل الجلسة قيد الفحص أو المصادقة حالياً
  bool get isCheckingSession =>
      isInitializing ||
      isBootstrapping ||
      status == AuthSessionStatus.authenticating;

  /// التحقق هل الجلسة مصادقة ومؤكدة بالكامل (ليست قيد الفحص)
  bool get isVerifiedAuthenticated => isAuthenticated && !isBootstrapping;

  /// التحقق هل الجلسة في وضع الضيف
  bool get isGuest => status == AuthSessionStatus.guest;

  /// التحقق هل يلزم إكمال تحدي التحقق بخطوتين
  bool get requiresTwoFactor =>
      status == AuthSessionStatus.twoFactorChallengeRequired;

  /// التحقق هل يلزم تأكيد البريد الإلكتروني
  bool get requiresEmailVerification =>
      status == AuthSessionStatus.emailVerificationRequired;

  /// التحقق هل هناك خطأ في الاتصال بالخادم
  bool get hasServerError => status == AuthSessionStatus.serverError;

  /// التحقق هل تعذر التحقق من أمان التطبيق
  bool get isAppCheckFailed => status == AuthSessionStatus.appCheckFailed;

  /// معرف العميل المسجل كنص
  String? get customerId => customer?.id.toString();

  /// استنساخ الحالة مع خيارات تصفير صريحة للحقول القابلة لـ null
  AuthSessionState copyWith({
    AuthSessionStatus? status,
    String? token,
    bool clearToken = false,
    CustomerModel? customer,
    bool clearCustomer = false,
    TwoFactorChallengePayload? twoFactorPayload,
    bool clearTwoFactorPayload = false,
    int? sessionGeneration,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? appCheckDiagnosticId,
    bool clearAppCheckDiagnosticId = false,
    bool? isBootstrapping,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      token: clearToken ? null : (token ?? this.token),
      customer: clearCustomer ? null : (customer ?? this.customer),
      twoFactorPayload: clearTwoFactorPayload
          ? null
          : (twoFactorPayload ?? this.twoFactorPayload),
      sessionGeneration: sessionGeneration ?? this.sessionGeneration,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      appCheckDiagnosticId: clearAppCheckDiagnosticId
          ? null
          : (appCheckDiagnosticId ?? this.appCheckDiagnosticId),
      isBootstrapping: isBootstrapping ?? this.isBootstrapping,
    );
  }
}
