import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/customer_profile_providers.dart';

/// بطاقة إعداد وإدارة المصادقة الثنائية (تطبيق المصادقة TOTP)
///
/// تصميم بوتيكي فاخر متوافق مع نظام هوية رَوْنَقُك الملكية ونظام الـ 3+3 Split OTP Pods
class ProfileTwoFactorCard extends ConsumerStatefulWidget {
  const ProfileTwoFactorCard({super.key});

  @override
  ConsumerState<ProfileTwoFactorCard> createState() =>
      _ProfileTwoFactorCardState();
}

class _ProfileTwoFactorCardState extends ConsumerState<ProfileTwoFactorCard>
    with SingleTickerProviderStateMixin {
  final GlobalKey<_TwoFactorSplitOtpGridState> _otpKey =
      GlobalKey<_TwoFactorSplitOtpGridState>();

  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnim;
  bool _showRecoveryCodes = false;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -12.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 12.0, end: -9.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -9.0, end: 9.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 9.0, end: -5.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -5.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(
      parent: _shakeController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _triggerShake() {
    _shakeController.forward(from: 0);
    HapticFeedback.heavyImpact();
  }

  Future<void> _confirmDisable(
      BuildContext context, VoidCallback onConfirm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'تعطيل المصادقة الثنائية',
          style: AppTextTheme.cairo(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: context.foreground,
          ),
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في تعطيل المصادقة الثنائية؟ سيؤدي ذلك لتقليل مستوى حماية حسابك.',
          style: AppTextTheme.cairo(
            fontSize: 13.5,
            height: 1.5,
            color: context.mutedForeground,
          ),
        ),
        actionsPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'إلغاء',
              style: AppTextTheme.cairo(
                color: context.mutedForeground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.destructive,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'تعطيل الحماية',
              style: AppTextTheme.cairo(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onConfirm();
    }
  }

  Future<void> _confirmRegenerateRecoveryCodes(
      BuildContext context, VoidCallback onConfirm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'تجديد رموز الاسترداد',
          style: AppTextTheme.cairo(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: context.foreground,
          ),
        ),
        content: Text(
          'سيؤدي هذا الإجراء لإلغاء جميع رموز الاسترداد الحالية وتوليد مجموعة جديدة تماماً. هل تريد المتابعة؟',
          style: AppTextTheme.cairo(
            fontSize: 13.5,
            height: 1.5,
            color: context.mutedForeground,
          ),
        ),
        actionsPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'إلغاء',
              style: AppTextTheme.cairo(
                color: context.mutedForeground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.primary,
              foregroundColor: context.primaryForeground,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'تأكيد التجديد',
              style: AppTextTheme.cairo(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onConfirm();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TwoFactorState>(twoFactorSettingsNotifierProvider,
        (previous, next) {
      if (next.hasError &&
          (previous == null || previous.errorTicks != next.errorTicks)) {
        _triggerShake();
      }
    });

    final state = ref.watch(twoFactorSettingsNotifierProvider);
    final notifier = ref.read(twoFactorSettingsNotifierProvider.notifier);

    final enabled = state.isEnabled;
    final busy = state.isLoading || state.isSubmitting;
    final canShowSetup = state.hasSetupData && !enabled;
    final setupKey = state.manualSetupKey;
    final recoveryCodes = state.recoveryCodes;
    final customer = ref.watch(currentCustomerProvider);
    final isDark = context.isDark;

    final qrData = state.qrCodeUrl.isNotEmpty
        ? state.qrCodeUrl
        : (setupKey.isNotEmpty
            ? 'otpauth://totp/Rawnaquk:${customer?.email ?? 'Customer'}?secret=$setupKey&issuer=Rawnaquk'
            : '');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: enabled
              ? context.success.withValues(alpha: 0.35)
              : (canShowSetup
                  ? context.accent.withValues(alpha: 0.35)
                  : context.border),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ==========================================
          // رأس البطاقة الرئيسي
          // ==========================================
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: enabled
                      ? context.success.withValues(alpha: 0.12)
                      : (canShowSetup
                          ? context.accent.withValues(alpha: 0.14)
                          : context.primary.withValues(alpha: 0.10)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: enabled
                        ? context.success.withValues(alpha: 0.25)
                        : (canShowSetup
                            ? context.accent.withValues(alpha: 0.25)
                            : context.primary.withValues(alpha: 0.18)),
                    width: 1,
                  ),
                ),
                child: Icon(
                  enabled
                      ? Icons.verified_user_rounded
                      : (canShowSetup
                          ? Icons.qr_code_2_rounded
                          : Icons.lock_outline_rounded),
                  color: enabled
                      ? context.success
                      : (canShowSetup ? context.accent : context.primary),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تطبيق المصادقة (TOTP)',
                      style: AppTextTheme.cairo(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: context.foreground,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: enabled
                                ? context.success
                                : (canShowSetup
                                    ? context.accent
                                    : context.mutedForeground),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          enabled
                              ? 'المصادقة الثنائية مفعلة بحسابك 🛡️'
                              : (canShowSetup
                                  ? 'بانتظار ربط التطبيق وتأكيد الرمز ⏳'
                                  : 'غير مفعلة'),
                          style: AppTextTheme.cairo(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: enabled
                                ? context.success
                                : (canShowSetup
                                    ? context.accent
                                    : context.mutedForeground),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (busy)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.primary,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // النص التوضيحي
          Text(
            enabled
                ? 'حسابك محمي بنجاح. سيُطلب منك إدخال رمز التحقق المؤقت من تطبيق المصادقة لديك عند كل تسجيل دخول.'
                : (canShowSetup
                    ? 'يرجى إكمال خطوتَي الربط والتأكيد التاليتين لتفعيل الحماية لحسابك:'
                    : 'أضف طبقة حماية إضافية لحسابك تتطلب إدخال رمز أمان مؤقت من تطبيق المصادقة (مثل Google Authenticator أو Microsoft Authenticator) عند تسجيل الدخول.'),
            style: AppTextTheme.cairo(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: context.mutedForeground,
              height: 1.5,
            ),
          ),

          // ==========================================
          // حالة غير مفعلة: استعراض المزايا
          // ==========================================
          if (!enabled && !canShowSetup) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : context.primary.withValues(alpha: 0.025),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: context.border,
                  width: 1,
                ),
              ),
              child: Column(
                children: [
                  _buildBenefitRow(
                    context,
                    icon: Icons.shield_outlined,
                    title: 'حماية قوية من الاختراق',
                    subtitle:
                        'حتى لو تسربت كلمة مرورك، لن يتمكن أحد من الدخول بدون الرمز.',
                  ),
                  const Divider(height: 16, thickness: 0.8),
                  _buildBenefitRow(
                    context,
                    icon: Icons.offline_bolt_outlined,
                    title: 'يعمل دون اتصال بالإنترنت',
                    subtitle:
                        'تطبيق المصادقة ينشئ الرموز محلياً على هاتفك في أي وقت.',
                  ),
                  const Divider(height: 16, thickness: 0.8),
                  _buildBenefitRow(
                    context,
                    icon: Icons.apps_rounded,
                    title: 'متوافق مع التطبيقات العالمية',
                    subtitle:
                        'Google Authenticator، Microsoft Authenticator، 1Password.',
                  ),
                ],
              ),
            ),
          ],

          // ==========================================
          // حالة الإعداد الجاري: خطوات الربط والتأكيد
          // ==========================================
          if (canShowSetup) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.03)
                    : context.primary.withValues(alpha: 0.025),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: context.border,
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // رأس الخطوة 1
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.primary.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          '١',
                          style: AppTextTheme.cairo(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: context.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الخطوة الأولى: مسح الرمز أو إدخال المفتاح',
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: context.foreground,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'افتح تطبيق المصادقة لديك، وامسح رمز الاستجابة السريعة (QR) أو انسخ المفتاح أدناه:',
                              style: AppTextTheme.cairo(
                                fontSize: 11.5,
                                color: context.mutedForeground,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // كرت رمز الـ QR
                  if (qrData.isNotEmpty) ...[
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.06,
                              ),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(
                            color: context.border,
                            width: 1,
                          ),
                        ),
                        child: QrImageView(
                          data: qrData,
                          version: QrVersions.auto,
                          size: 150.0,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: context.primary.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: context.primary.withValues(alpha: 0.15),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 14,
                              color: context.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'امسح الرمز مباشرة بكاميرا تطبيق المصادقة',
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: context.foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: context.border,
                            thickness: 1,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'أو انسخ المفتاح السري يدوياً',
                            style: AppTextTheme.cairo(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.mutedForeground,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: context.border,
                            thickness: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  // كبسولة المفتاح السري مع زر النسخ
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1B0A16) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: SelectableText(
                              setupKey.isNotEmpty
                                  ? setupKey
                                  : 'جاري توليد المفتاح...',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                                color: context.foreground,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: setupKey.isEmpty
                              ? null
                              : () {
                                  Clipboard.setData(
                                    ClipboardData(text: setupKey),
                                  );
                                  HapticFeedback.lightImpact();
                                  AppNotifier.copied(
                                    title: 'تم نسخ مفتاح الإعداد السري',
                                  );
                                },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: context.primary.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: context.primary.withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'نسخ',
                                  style: AppTextTheme.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: context.primary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: context.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // رأس الخطوة 2
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.primary.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.primary.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          '٢',
                          style: AppTextTheme.cairo(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: context.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الخطوة الثانية: أدخل رمز التحقق للتفعيل',
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: context.foreground,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'أدخل الرمز المكون من 6 أرقام الظاهر في تطبيق المصادقة لديك:',
                              style: AppTextTheme.cairo(
                                fontSize: 11.5,
                                color: context.mutedForeground,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // خانات الإدخال العصرية المنقسمة 3+3 المحمية ضد أي Overflow
                  AnimatedBuilder(
                    animation: _shakeAnim,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(_shakeAnim.value, 0),
                        child: child,
                      );
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: _TwoFactorSplitOtpGrid(
                            key: _otpKey,
                            enabled: !busy,
                            hasError: state.hasError,
                            onChanged: notifier.setSetupCode,
                            onCompleted: (code) {
                              notifier.setSetupCode(code);
                              if (!busy) {
                                notifier.confirmSetup();
                              }
                            },
                          ),
                        ),
                        if (state.hasError) ...[
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 14,
                                color: context.destructive,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'رمز التحقق غير صحيح، أدخل الرمز الظاهر بتطبيق المصادقة',
                                  textAlign: TextAlign.center,
                                  style: AppTextTheme.cairo(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: context.destructive,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // أزرار التأكيد أو الإلغاء
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: busy || !state.canConfirmCode
                          ? null
                          : notifier.confirmSetup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.primary,
                        foregroundColor: context.primaryForeground,
                        disabledBackgroundColor:
                            context.primary.withValues(alpha: 0.35),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: context.primaryForeground,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'تأكيد وربط تطبيق المصادقة',
                                  style: AppTextTheme.cairo(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            _otpKey.currentState?.clear();
                            notifier.disable('');
                          },
                    child: Text(
                      'إلغاء الإعداد',
                      style: AppTextTheme.cairo(
                        fontSize: 12.5,
                        color: context.mutedForeground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ==========================================
          // حالة التفعيل: رموز الاسترداد
          // ==========================================
          if (enabled && recoveryCodes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : context.primary.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: context.border,
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: context.primary.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: context.primary.withValues(alpha: 0.20),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.vpn_key_outlined,
                          size: 18,
                          color: context.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'رموز الاسترداد الاحتياطية (${recoveryCodes.length} رموز)',
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: context.foreground,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'تستخدم لتسجيل الدخول عند فقدان هاتفك أو تعذر فتح التطبيق',
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                color: context.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _showRecoveryCodes
                            ? 'إخفاء الرموز'
                            : 'عرض الرموز',
                        icon: Icon(
                          _showRecoveryCodes
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 19,
                          color: context.primary,
                        ),
                        onPressed: () {
                          setState(() {
                            _showRecoveryCodes = !_showRecoveryCodes;
                          });
                        },
                      ),
                    ],
                  ),
                  if (_showRecoveryCodes) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: recoveryCodes.map((code) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E0D1A)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: context.border,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            code,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                              color: context.foreground,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () {
                                  Clipboard.setData(
                                    ClipboardData(
                                        text: recoveryCodes.join('\n')),
                                  );
                                  HapticFeedback.lightImpact();
                                  AppNotifier.copied(
                                    title:
                                        'تم نسخ كافة رموز الاسترداد الاحتياطية',
                                  );
                                },
                          icon: Icon(
                            Icons.copy_rounded,
                            size: 15,
                            color: context.primary,
                          ),
                          label: Text(
                            'نسخ جميع الرموز',
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: context.primary,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            side: BorderSide(
                              color: context.primary.withValues(alpha: 0.3),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => _confirmRegenerateRecoveryCodes(
                                    context,
                                    notifier.regenerateRecoveryCodes,
                                  ),
                          icon: Icon(
                            Icons.refresh_rounded,
                            size: 15,
                            color: context.mutedForeground,
                          ),
                          label: Text(
                            'تجديد الرموز',
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: context.mutedForeground,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            side: BorderSide(
                              color: context.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // ==========================================
          // زر التفعيل الأولي أو التعطيل النهائي
          // ==========================================
          if (!canShowSetup) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: enabled
                  ? OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => _confirmDisable(
                                context,
                                () => notifier.disable(''),
                              ),
                      icon: Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: context.destructive,
                      ),
                      label: Text(
                        'تعطيل المصادقة الثنائية',
                        style: AppTextTheme.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: context.destructive,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: context.destructive.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    )
                  : ElevatedButton.icon(
                      onPressed: busy ? null : notifier.enable,
                      icon: const Icon(
                        Icons.shield_rounded,
                        size: 18,
                      ),
                      label: Text(
                        'بدء إعداد وتفعيل المصادقة الثنائية',
                        style: AppTextTheme.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.primary,
                        foregroundColor: context.primaryForeground,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBenefitRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: context.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 17,
            color: context.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextTheme.cairo(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: context.foreground,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTextTheme.cairo(
                  fontSize: 11,
                  color: context.mutedForeground,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// شبكة مربعات إدخال كود المصادقة الثنائية العصرية المنقسمة 3+3 مع الحماية الكاملة ضد الـ Overflow
class _TwoFactorSplitOtpGrid extends StatefulWidget {
  const _TwoFactorSplitOtpGrid({
    super.key,
    required this.onChanged,
    this.onCompleted,
    this.enabled = true,
    this.hasError = false,
  });

  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final bool hasError;

  @override
  State<_TwoFactorSplitOtpGrid> createState() => _TwoFactorSplitOtpGridState();
}

class _TwoFactorSplitOtpGridState extends State<_TwoFactorSplitOtpGrid>
    with SingleTickerProviderStateMixin {
  static const int _cellCount = 6;
  static const String _arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const String _easternArabicDigits = '۰۱۲۳۴۵۶۷۸۹';

  final List<TextEditingController> _controllers =
      List.generate(_cellCount, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = [];
  final List<int> _pulseTicks = List.filled(_cellCount, 0);

  late final AnimationController _cursorAnimController;
  late final Animation<double> _cursorFade;

  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();

    _cursorAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);

    _cursorFade = CurvedAnimation(
      parent: _cursorAnimController,
      curve: Curves.easeInOut,
    );

    for (var i = 0; i < _cellCount; i++) {
      final index = i;
      final node = FocusNode(
        debugLabel: 'TwoFactorSplitOtpBox_$index',
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace) {
            if (_controllers[index].text.isEmpty && index > 0) {
              _isSyncing = true;
              _controllers[index - 1].text = '';
              _isSyncing = false;
              _focusNodes[index - 1].requestFocus();
              _emit();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
      );

      node.addListener(_handleFocusChanged);
      _focusNodes.add(node);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled && _focusNodes.isNotEmpty) {
        _focusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _cursorAnimController.dispose();
    for (final node in _focusNodes) {
      node.removeListener(_handleFocusChanged);
      node.dispose();
    }
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void clear() {
    _isSyncing = true;
    for (final c in _controllers) {
      c.clear();
    }
    _isSyncing = false;
    _emit();
    if (_focusNodes.isNotEmpty) {
      _focusNodes[0].requestFocus();
    }
  }

  String _normalizeDigits(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final character = String.fromCharCode(rune);
      final arabicIndex = _arabicIndicDigits.indexOf(character);
      if (arabicIndex != -1) {
        buffer.write(arabicIndex);
        continue;
      }
      final easternIndex = _easternArabicDigits.indexOf(character);
      if (easternIndex != -1) {
        buffer.write(easternIndex);
        continue;
      }
      if (RegExp(r'[0-9]').hasMatch(character)) {
        buffer.write(character);
      }
    }
    return buffer.toString();
  }

  void _emit() {
    final code = _controllers.map((c) => c.text).join();
    widget.onChanged(code);
    if (code.length == _cellCount) {
      widget.onCompleted?.call(code);
    }
  }

  int _firstEmptyIndex() {
    for (var i = 0; i < _cellCount; i++) {
      if (_controllers[i].text.isEmpty) {
        return i;
      }
    }
    return _cellCount - 1;
  }

  void _pasteCode(String digits, {int startIndex = 0}) {
    if (digits.isEmpty) return;
    _isSyncing = true;
    for (var i = 0; i < _cellCount; i++) {
      if (i >= startIndex && (i - startIndex) < digits.length) {
        _controllers[i].text = digits[i - startIndex];
        _pulseTicks[i]++;
      }
    }
    _isSyncing = false;
    _emit();

    final nextIndex = (startIndex + digits.length).clamp(0, _cellCount - 1);
    if (digits.length >= _cellCount) {
      FocusScope.of(context).unfocus();
      HapticFeedback.mediumImpact();
    } else {
      _focusNodes[nextIndex].requestFocus();
      HapticFeedback.lightImpact();
    }
  }

  void _handleChanged(int index, String value) {
    if (_isSyncing) return;

    final normalized = _normalizeDigits(value);

    // حالة اللصق المباشر
    if (normalized.length > 1) {
      _pasteCode(normalized, startIndex: index);
      return;
    }

    if (normalized.isNotEmpty) {
      final singleChar = normalized[normalized.length - 1];
      _isSyncing = true;
      _controllers[index].text = singleChar;
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      _isSyncing = false;

      setState(() {
        _pulseTicks[index]++;
      });
      HapticFeedback.lightImpact();

      // الانتقال الفوري التلقائي للخانة التالية
      if (index < _cellCount - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
        HapticFeedback.mediumImpact();
      }
    } else {
      _isSyncing = true;
      _controllers[index].text = '';
      _isSyncing = false;
    }

    _emit();
  }

  Widget _buildBox(int index, double boxWidth, double boxHeight) {
    final isFocused = _focusNodes[index].hasFocus;
    final hasValue = _controllers[index].text.isNotEmpty;
    final isDark = context.isDark;
    final hasError = widget.hasError;

    final Color borderColor = hasError
        ? context.destructive
        : (isFocused
            ? context.primary
            : (hasValue
                ? context.primary.withValues(alpha: 0.6)
                : context.border));

    final Color bgColor = hasError
        ? (isDark ? const Color(0xFF2E0D12) : const Color(0xFFFFF0F2))
        : (isFocused
            ? (isDark ? const Color(0xFF2E1225) : const Color(0xFFFFF7FB))
            : (hasValue
                ? (isDark ? context.card : Colors.white)
                : (isDark
                    ? const Color(0xFF1B0A16)
                    : const Color(0xFFFCF8FA))));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: boxWidth,
      height: boxHeight,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
          width: hasError ? 2.0 : (isFocused ? 2.0 : 1.2),
        ),
        boxShadow: hasError
            ? [
                BoxShadow(
                  color: context.destructive.withValues(alpha: 0.28),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ]
            : (isFocused
                ? [
                    BoxShadow(
                      color: context.primary.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : (hasValue
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.25 : 0.04,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // نقطة دلالية ناعمة جداً في الخانات الفارغة غير المحددة
          if (!isFocused && !hasValue)
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasError
                    ? context.destructive.withValues(alpha: 0.45)
                    : context.mutedForeground.withValues(alpha: 0.35),
              ),
            ),

          // مؤشر الكتابة الوامض عندما تكون الخانة محددة وفارغة
          if (isFocused && !hasValue)
            FadeTransition(
              opacity: _cursorFade,
              child: Container(
                width: 2,
                height: boxHeight * 0.42,
                decoration: BoxDecoration(
                  color: hasError ? context.destructive : context.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

          // انميشن الارتداد للرقم المكتوب
          TweenAnimationBuilder<double>(
            key: ValueKey(_pulseTicks[index]),
            tween: Tween<double>(begin: 0.72, end: 1.0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) {
              return Transform.scale(
                scale: hasValue ? scale : 1.0,
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  maxLength: 2,
                  maxLines: 1,
                  showCursor: false,
                  style: AppTextTheme.cairo(
                    color: hasError ? context.destructive : context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: boxHeight * 0.42,
                    height: 1.1,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]')),
                  ],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) => _handleChanged(index, val),
                  onTap: () {
                    final target = _firstEmptyIndex();
                    if (target < index) {
                      _focusNodes[target].requestFocus();
                    }
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// الفاصل البصري الأنيق بين أول 3 أرقام وآخر 3 أرقام
  Widget _buildMiddleDivider(BuildContext context, double margin) {
    return Container(
      width: 10,
      height: 2.5,
      margin: EdgeInsets.symmetric(horizontal: margin),
      decoration: BoxDecoration(
        color: context.mutedForeground.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final gap = availableWidth < 330 ? 4.0 : 6.0;
        const dividerWidth = 10.0;
        final dividerMargin = availableWidth < 330 ? 3.0 : 5.0;
        final totalNonBoxSpace = (4 * gap) + dividerWidth + (dividerMargin * 2);
        final boxWidth = ((availableWidth - totalNonBoxSpace) / _cellCount)
            .floorToDouble()
            .clamp(28.0, 48.0);
        final boxHeight = (boxWidth * 1.25).clamp(38.0, 56.0);

        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            textDirection: TextDirection.ltr,
            children: [
              // المجموعة الأولى (3 أرقام)
              _buildBox(0, boxWidth, boxHeight),
              SizedBox(width: gap),
              _buildBox(1, boxWidth, boxHeight),
              SizedBox(width: gap),
              _buildBox(2, boxWidth, boxHeight),

              // الفاصل الأوسط (Dash)
              _buildMiddleDivider(context, dividerMargin),

              // المجموعة الثانية (3 أرقام)
              _buildBox(3, boxWidth, boxHeight),
              SizedBox(width: gap),
              _buildBox(4, boxWidth, boxHeight),
              SizedBox(width: gap),
              _buildBox(5, boxWidth, boxHeight),
            ],
          ),
        );
      },
    );
  }
}
