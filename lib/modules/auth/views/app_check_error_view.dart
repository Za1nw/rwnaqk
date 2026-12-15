import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة خطأ التحقق من أمان التطبيق [AppCheckErrorScreen]
///
/// تظهر عند فشل فحص أمان التطبيق عبر Firebase App Check
/// وتمنع اختراق الجلسات دون خلطها مع أخطاء انقطاع الإنترنت أو تعطل السيرفر
class AppCheckErrorScreen extends ConsumerStatefulWidget {
  const AppCheckErrorScreen({super.key});

  @override
  ConsumerState<AppCheckErrorScreen> createState() =>
      _AppCheckErrorScreenState();
}

class _AppCheckErrorScreenState extends ConsumerState<AppCheckErrorScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  bool _isRetrying = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );

    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleRetry() async {
    if (_isRetrying) return;
    HapticFeedback.lightImpact();

    setState(() => _isRetrying = true);

    final success = await ref
        .read(authSessionProvider.notifier)
        .retryBootstrap();

    if (!mounted) return;

    setState(() => _isRetrying = false);

    if (success) {
      AppNotifier.success('تم التحقق من أمان التطبيق بنجاح.');
    } else {
      AppNotifier.error(
        'تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة لاحقاً.',
      );
    }
  }

  Future<void> _handleLogout() async {
    HapticFeedback.lightImpact();
    await ref.read(authSessionProvider.notifier).logout();
    AppNav.offAllNamed(AppRoutes.login);
  }

  Future<void> _handleCopyDiagnosticId(String diagnosticId) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: diagnosticId));
    if (!mounted) return;
    AppNotifier.success('تم نسخ رقم التشخيص.');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final session = ref.watch(authSessionProvider);
    final diagnosticId = session.appCheckDiagnosticId?.trim();
    final hasDiagnosticId = diagnosticId != null && diagnosticId.isNotEmpty;
    final isLoggedIn =
        (session.token ?? '').trim().isNotEmpty || session.customer != null;

    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: AuthCenteredContainer(
            maxWidth: 480,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 1. أيقونة درع الأمان الملكية المتوهجة
                    _buildHeroIcon(context, isDark),

                    const SizedBox(height: 28),

                    // 2. العنوان الرئيسي
                    Text(
                      'تعذّر التحقق من أمان التطبيق',
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: context.foreground,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 3. الشرح والتفاصيل
                    Text(
                      (session.errorMessage != null &&
                              session.errorMessage!.trim().isNotEmpty)
                          ? session.errorMessage!.trim()
                          : 'لم نتمكن من التحقق من سلامة وأمان بيئة التشغيل عبر نظام الحماية المعتمد.\nيرجى إعادة المحاولة، أو التأكد من تحديث التطبيق لأحدث إصدار.',
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: context.mutedForeground,
                        height: 1.6,
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (hasDiagnosticId) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.muted.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.border.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'رقم التشخيص: $diagnosticId',
                              textDirection: TextDirection.ltr,
                              style: AppTextTheme.cairo(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: context.foreground,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: () =>
                                  _handleCopyDiagnosticId(diagnosticId),
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: Text(
                                'نسخ رقم التشخيص',
                                style: AppTextTheme.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ] else
                      const SizedBox(height: 20),

                    // 4. زر إعادة المحاولة
                    AppButton(
                      text: 'إعادة المحاولة',
                      icon: Icons.refresh_rounded,
                      isLoading: _isRetrying,
                      onPressed: _handleRetry,
                    ),

                    if (isLoggedIn) ...[
                      const SizedBox(height: 16),

                      // 5. زر تسجيل الخروج / التبديل لحساب آخر (يظهر فقط للمستخدم المسجل)
                      TextButton.icon(
                        onPressed: _isRetrying ? null : _handleLogout,
                        icon: const Icon(Icons.logout_rounded, size: 17),
                        label: Text(
                          'تسجيل الخروج أو استخدام حساب آخر',
                          style: AppTextTheme.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: context.mutedForeground,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroIcon(BuildContext context, bool isDark) {
    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF4A1028), const Color(0xFF280614)]
              : [const Color(0xFF6B0B36), const Color(0xFF3F041F)],
        ),
        border: Border.all(
          color: BrandColors.gold.withValues(alpha: isDark ? 0.5 : 0.4),
          width: 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B0B36)
                .withValues(alpha: isDark ? 0.40 : 0.25),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Center(
        child: Icon(Icons.security_rounded, size: 46, color: BrandColors.gold),
      ),
    );
  }
}
