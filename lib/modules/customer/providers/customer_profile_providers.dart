import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/services/auth/customer_auth_api_service.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/customer/controllers/two_factor_settings_service.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

// ==========================================
// 1. THEME MODE PROVIDER
// ==========================================

const String kAppThemeModeStorageKey = 'app_theme_mode';

final appThemeModeProvider = NotifierProvider<AppThemeModeNotifier, ThemeMode>(
  AppThemeModeNotifier.new,
);

class AppThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    return _readInitialSavedTheme();
  }

  ThemeMode _readInitialSavedTheme() {
    try {
      final prefs = ref.read(sharedPreferencesInstanceProvider);
      final val = prefs?.getString(kAppThemeModeStorageKey);
      if (val == 'dark') return ThemeMode.dark;
      if (val == 'light') return ThemeMode.light;
      return ThemeMode.system;
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = ref.read(sharedPreferencesInstanceProvider);
      if (prefs != null) {
        final val = mode == ThemeMode.dark
            ? 'dark'
            : (mode == ThemeMode.light ? 'light' : 'system');
        await prefs.setString(kAppThemeModeStorageKey, val);
      }
    } catch (_) {}
  }
}

// ==========================================
// 2. CUSTOMER SETTINGS PROVIDER
// ==========================================

class CustomerSettingsState {
  const CustomerSettingsState({
    this.isUpdatingNotifications = false,
    this.selectedCurrency = 'YER',
    this.isLoggingOut = false,
  });

  final bool isUpdatingNotifications;
  final String selectedCurrency;
  final bool isLoggingOut;

  CustomerSettingsState copyWith({
    bool? isUpdatingNotifications,
    String? selectedCurrency,
    bool? isLoggingOut,
  }) {
    return CustomerSettingsState(
      isUpdatingNotifications:
          isUpdatingNotifications ?? this.isUpdatingNotifications,
      selectedCurrency: selectedCurrency ?? this.selectedCurrency,
      isLoggingOut: isLoggingOut ?? this.isLoggingOut,
    );
  }
}

final customerSettingsProvider =
    NotifierProvider<CustomerSettingsNotifier, CustomerSettingsState>(
      CustomerSettingsNotifier.new,
    );

class CustomerSettingsNotifier extends Notifier<CustomerSettingsState> {
  @override
  CustomerSettingsState build() => const CustomerSettingsState();

  Future<void> updateNotificationsPermission(bool enabled) async {
    if (state.isUpdatingNotifications) return;
    state = state.copyWith(isUpdatingNotifications: true);

    try {
      final messagingService = ref.read(firebaseMessagingServiceProvider);
      if (enabled) {
        final settings = await messagingService
            .requestNotificationPermissions();
        final isAuthorized =
            settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;

        if (isAuthorized) {
          AppNotifier.success('تم تفعيل إشعارات المتجر', isKey: false);
        } else {
          AppNotifier.warning(
            'لم يتم منح إذن الإشعارات. يمكنك تغييره من إعدادات التطبيق.',
            isKey: false,
          );
        }
      } else {
        await messagingService.openAppNotificationSettings();
      }
    } catch (error) {
      debugPrint('[Settings] Notification permission update failed: $error');
      AppNotifier.error(
        'تعذر تحديث إذن الإشعارات. تحقق من إعدادات التطبيق وحاول مجددًا.',
        isKey: false,
      );
    } finally {
      state = state.copyWith(isUpdatingNotifications: false);
      ref.invalidate(notificationPermissionProvider);
    }
  }

  void setCurrency(String currency) {
    state = state.copyWith(selectedCurrency: currency);
    AppNotifier.info('تم تغيير العملة المعتمدة إلى $currency', isKey: false);
  }

  Future<void> logout() async {
    state = state.copyWith(isLoggingOut: true);
    try {
      await ref.read(authSessionProvider.notifier).logout();
    } catch (e) {
      AppNotifier.errorFrom(e);
    } finally {
      state = state.copyWith(isLoggingOut: false);
    }
  }
}

// ==========================================
// 3. PROFILE STATS & INFO PROVIDER
// ==========================================

class ProfileStatsItem {
  const ProfileStatsItem({
    required this.label,
    required this.value,
    required this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;

  String get labelKey => label;
}

class ProfileInfoItem {
  const ProfileInfoItem({
    required this.title,
    required this.value,
    required this.icon,
    this.isCopyable = false,
    this.isVerified = false,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final bool isCopyable;
  final bool isVerified;
  final VoidCallback? onTap;

  String get titleKey => title;
}

class CustomerProfileData {
  const CustomerProfileData({
    required this.name,
    required this.phone,
    required this.email,
    required this.avatarUrl,
    required this.membershipTier,
    required this.membershipBadge,
    required this.membershipPerk,
    required this.stats,
    required this.infoItems,
  });

  final String name;
  final String phone;
  final String email;
  final String avatarUrl;
  final String membershipTier;
  final String membershipBadge;
  final String membershipPerk;
  final List<ProfileStatsItem> stats;
  final List<ProfileInfoItem> infoItems;
}

final customerProfileDataProvider = Provider<CustomerProfileData>((ref) {
  final customer = ref.watch(currentCustomerProvider);
  final ordersCount = ref.watch(ordersProvider).orders.length;

  final firstName = customer?.firstName?.trim();
  final fullName = customer?.fullName?.trim();
  final String displayName = (firstName != null && firstName.isNotEmpty)
      ? firstName
      : ((fullName != null && fullName.isNotEmpty)
            ? fullName.split(RegExp(r'\s+')).first
            : (customer != null ? 'مستخدم' : 'زائر'));
  final String fullDisplayName = (customer?.displayName.isNotEmpty == true)
      ? customer!.displayName
      : displayName;

  final phone = customer?.phone;
  final String displayPhone = (phone != null && phone.isNotEmpty)
      ? phone
      : (customer != null ? 'لم يتم ربط رقم الهاتف' : '');

  final email = customer?.email;
  final String displayEmail = (email != null && email.isNotEmpty) ? email : '';

  final normalizedGender = customer?.gender?.trim().toLowerCase();
  final String displayGender = switch (normalizedGender) {
    'male' || 'ذكر' => 'ذكر',
    'female' || 'أنثى' => 'أنثى',
    _ => 'غير محدد',
  };

  final rawDob = customer?.dateOfBirth?.trim();
  final String displayDateOfBirth = (rawDob != null && rawDob.isNotEmpty)
      ? rawDob
      : 'غير محدد';

  final stats = [
    ProfileStatsItem(
      label: 'الطلبات',
      value: '$ordersCount',
      icon: Icons.local_shipping_outlined,
      onTap: () => AppNav.toNamed(AppRoutes.orders),
    ),
    ProfileStatsItem(
      label: 'القسائم',
      value: '0 كود',
      icon: Icons.confirmation_number_outlined,
    ),
  ];

  final infoItems = [
    ProfileInfoItem(
      title: 'الاسم بالكامل',
      value: fullDisplayName,
      icon: Icons.person_outline_rounded,
    ),
    ProfileInfoItem(
      title: 'رقم الهاتف',
      value: displayPhone,
      icon: Icons.phone_outlined,
    ),
    ProfileInfoItem(
      title: 'البريد الإلكتروني',
      value: displayEmail,
      icon: Icons.mail_outline_rounded,
    ),
    ProfileInfoItem(
      title: 'الجنس',
      value: displayGender,
      icon: Icons.wc_rounded,
    ),
    ProfileInfoItem(
      title: 'تاريخ الميلاد',
      value: displayDateOfBirth,
      icon: Icons.cake_outlined,
    ),
  ];

  return CustomerProfileData(
    name: displayName,
    phone: displayPhone,
    email: displayEmail,
    avatarUrl: customer?.avatarUrl ?? '',
    membershipTier: '',
    membershipBadge: '',
    membershipPerk: '',
    stats: stats,
    infoItems: infoItems,
  );
});

// ==========================================
// 4. TWO-FACTOR SETTINGS PROVIDER
// ==========================================

class TwoFactorState {
  const TwoFactorState({
    this.isEnabled = false,
    this.requiresConfirmation = false,
    this.hasSetupData = false,
    this.manualSetupKey = '',
    this.qrCodeUrl = '',
    this.setupCode = '',
    this.recoveryCodes = const <String>[],
    this.isLoading = false,
    this.isSubmitting = false,
    this.hasError = false,
    this.errorTicks = 0,
  });

  final bool isEnabled;
  final bool requiresConfirmation;
  final bool hasSetupData;
  final String manualSetupKey;
  final String qrCodeUrl;
  final String setupCode;
  final List<String> recoveryCodes;
  final bool isLoading;
  final bool isSubmitting;
  final bool hasError;
  final int errorTicks;

  bool get canConfirmCode => setupCode.trim().length == 6;

  TwoFactorState copyWith({
    bool? isEnabled,
    bool? requiresConfirmation,
    bool? hasSetupData,
    String? manualSetupKey,
    String? qrCodeUrl,
    String? setupCode,
    List<String>? recoveryCodes,
    bool? isLoading,
    bool? isSubmitting,
    bool? hasError,
    int? errorTicks,
  }) {
    return TwoFactorState(
      isEnabled: isEnabled ?? this.isEnabled,
      requiresConfirmation: requiresConfirmation ?? this.requiresConfirmation,
      hasSetupData: hasSetupData ?? this.hasSetupData,
      manualSetupKey: manualSetupKey ?? this.manualSetupKey,
      qrCodeUrl: qrCodeUrl ?? this.qrCodeUrl,
      setupCode: setupCode ?? this.setupCode,
      recoveryCodes: recoveryCodes ?? this.recoveryCodes,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      hasError: hasError ?? this.hasError,
      errorTicks: errorTicks ?? this.errorTicks,
    );
  }
}

final twoFactorSettingsNotifierProvider =
    NotifierProvider<TwoFactorSettingsNotifier, TwoFactorState>(
      TwoFactorSettingsNotifier.new,
    );

class TwoFactorSettingsNotifier extends Notifier<TwoFactorState> {
  late final TwoFactorSettingsService _service;

  @override
  TwoFactorState build() {
    _service = TwoFactorSettingsService(
      CustomerAuthApiService(dio: ref.read(apiClientProvider).dio),
      getToken: () => ref.read(authSessionProvider).token ?? '',
    );
    Future.microtask(loadStatus);
    return const TwoFactorState();
  }

  void setSetupCode(String code) {
    const arabic = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var normalized = code.trim().replaceAll(' ', '').replaceAll('-', '');
    for (int i = 0; i < arabic.length; i++) {
      normalized = normalized.replaceAll(arabic[i], '$i');
    }
    state = state.copyWith(setupCode: normalized, hasError: false);
  }

  Future<void> loadStatus() async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true);
    try {
      final res = await _service.fetchStatus();
      List<String> codes = const [];
      if (res.enabled) {
        codes = await _service.fetchRecoveryCodes();
      }
      state = state.copyWith(
        isEnabled: res.enabled,
        requiresConfirmation: res.requiresConfirmation,
        hasSetupData: res.hasSetupData,
        manualSetupKey: res.manualSetupKey ?? '',
        qrCodeUrl: res.qrCodeUrl ?? '',
        recoveryCodes: codes,
      );
    } catch (_) {
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> enable() async {
    if (state.isSubmitting) return;
    state = state.copyWith(isSubmitting: true);
    try {
      final res = await _service.enable();
      state = state.copyWith(
        isEnabled: res.enabled,
        requiresConfirmation: res.requiresConfirmation,
        hasSetupData: res.hasSetupData,
        manualSetupKey: res.manualSetupKey ?? '',
        qrCodeUrl: res.qrCodeUrl ?? '',
        recoveryCodes: res.recoveryCodes,
      );
      if (res.requiresConfirmation) {
        AppNotifier.success(Tk.profileTwoFactorSetupPending);
      }
    } catch (e) {
      AppNotifier.errorFrom(e);
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> confirmSetup() async {
    if (state.isSubmitting || !state.canConfirmCode) return;
    state = state.copyWith(isSubmitting: true, hasError: false);
    try {
      final msg = await _service.confirm(code: state.setupCode);
      AppNotifier.success(msg, isKey: false);
      await loadStatus();
    } catch (e) {
      AppNotifier.errorFrom(e);
      state = state.copyWith(hasError: true, errorTicks: state.errorTicks + 1);
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> disable([String? password]) async {
    if (state.isSubmitting) return;
    state = state.copyWith(isSubmitting: true);
    try {
      final msg = await _service.disable();
      AppNotifier.success(msg, isKey: false);
      await loadStatus();
    } catch (e) {
      AppNotifier.errorFrom(e);
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }

  Future<void> regenerateRecoveryCodes() async {
    if (state.isSubmitting) return;
    state = state.copyWith(isSubmitting: true);
    try {
      final codes = await _service.regenerateRecoveryCodes();
      state = state.copyWith(recoveryCodes: codes);
      AppNotifier.success('تم تجديد رموز الاسترداد بنجاح', isKey: false);
    } catch (e) {
      AppNotifier.errorFrom(e);
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }
}
