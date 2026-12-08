import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// Compatibility page for stale links; Customer authentication now verifies by SMS.
class EmailVerificationScreen extends ConsumerWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: AuthCenteredContainer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.phone_android_rounded,
                  size: 48,
                  color: context.primary,
                ),
                const SizedBox(height: 18),
                Text(
                  'التحقق من الحساب يتم عبر رقم الهاتف',
                  textAlign: TextAlign.center,
                  style: AppTextTheme.cairo(
                    color: context.foreground,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'البريد الإلكتروني اختياري ولا يُستخدم لتسجيل الدخول أو التحقق. ارجع إلى تسجيل الدخول برقم هاتفك.',
                  textAlign: TextAlign.center,
                  style: AppTextTheme.cairo(
                    color: context.mutedForeground,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 24),
                AppButton(
                  text: Tk.loginTitle.tr,
                  onPressed: () => AppNav.offAllNamed(AppRoutes.login),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
