import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/customer_profile_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/profile/profile_two_factor_card.dart';

/// شاشة المصادقة الثنائية (التحقق بخطوتين عبر تطبيق المصادقة TOTP)
///
/// تجربة بوتيكية فاخرة تتوافق مع نظام التصميم Cairo والهوية الملكية لرَوْنَقُك
class TwoFactorAndPasskeysScreen extends ConsumerWidget {
  const TwoFactorAndPasskeysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final state = ref.watch(twoFactorSettingsNotifierProvider);
    final isEnabled = state.isEnabled;

    return Scaffold(
      backgroundColor: context.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'المصادقة الثنائية',
          style: AppTextTheme.cairo(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: context.foreground,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: context.foreground,
            size: 20,
          ),
          onPressed: () => AppNav.back(),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ==========================================
                // هيدر أمان الحساب الملكي العصري
                // ==========================================
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isEnabled
                          ? context.success.withValues(alpha: 0.3)
                          : context.border,
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.28 : 0.04,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: isEnabled
                              ? LinearGradient(
                                  colors: isDark
                                      ? [
                                          const Color(0xFF0F3820),
                                          const Color(0xFF071F12),
                                        ]
                                      : [
                                          Colors.white,
                                          context.success.withValues(
                                            alpha: 0.15,
                                          ),
                                        ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : LinearGradient(
                                  colors: isDark
                                      ? [
                                          const Color(0xFF380C23),
                                          const Color(0xFF1B0713),
                                        ]
                                      : [Colors.white, AppColors.burgundy50],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                          border: Border.all(
                            color: isEnabled
                                ? context.success.withValues(alpha: 0.35)
                                : context.primary.withValues(alpha: 0.3),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  (isEnabled
                                          ? context.success
                                          : context.primary)
                                      .withValues(alpha: isDark ? 0.25 : 0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            isEnabled
                                ? Icons.verified_user_rounded
                                : Icons.security_rounded,
                            color: isEnabled
                                ? context.success
                                : context.primary,
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'التحقق بخطوتين (2FA)',
                                  style: AppTextTheme.cairo(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: context.foreground,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isEnabled
                                        ? context.success.withValues(
                                            alpha: 0.12,
                                          )
                                        : (state.hasSetupData
                                              ? context.accent.withValues(
                                                  alpha: 0.15,
                                                )
                                              : context.mutedForeground
                                                    .withValues(alpha: 0.10)),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isEnabled
                                          ? context.success.withValues(
                                              alpha: 0.3,
                                            )
                                          : (state.hasSetupData
                                                ? context.accent.withValues(
                                                    alpha: 0.3,
                                                  )
                                                : context.mutedForeground
                                                      .withValues(alpha: 0.2)),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    isEnabled
                                        ? 'مفعلة'
                                        : (state.hasSetupData
                                              ? 'قيد الإعداد'
                                              : 'غير مفعلة'),
                                    style: AppTextTheme.cairo(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: isEnabled
                                          ? context.success
                                          : (state.hasSetupData
                                                ? context.accent
                                                : context.mutedForeground),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isEnabled
                                  ? 'حسابك محمي بنجاح برمز سري مؤقت من تطبيق المصادقة لديك'
                                  : 'أضف طبقة أمان إضافية لحماية حسابك عبر تطبيق المصادقة TOTP',
                              style: AppTextTheme.cairo(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: context.mutedForeground,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ==========================================
                // بطاقة المصادقة الثنائية (TOTP / Two-Factor)
                // ==========================================
                const ProfileTwoFactorCard(),

                const SizedBox(height: 36),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
