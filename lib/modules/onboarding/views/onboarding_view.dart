import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_toggles.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/onboarding/controllers/onboarding_service.dart';
import 'package:rwnaqk_frontend/modules/onboarding/providers/onboarding_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة التهيئة الترحيبية للعميل [OnboardingScreen].
///
/// تمت هجرتها بنجاح إلى Riverpod 3 مع الحفاظ التام على دورة حياة المتحكمات والتصميم.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  late final PageController _pageCtrl;
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    if (!mounted) return;
    setState(() {
      _pageIndex = index;
    });
  }

  void _onSkip() {
    _onGetStarted();
  }

  void _onNext(bool isLast) {
    if (isLast) {
      _onGetStarted();
      return;
    }

    _pageCtrl.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  void _onGetStarted() {
    unawaited(
      ref.read(onboardingCompletionProvider.notifier).completeOnboarding(),
    );

    final session = ref.read(authSessionProvider);
    final destination = (session.isAuthenticated || session.isGuest)
        ? AppRoutes.main
        : AppRoutes.login;

    AppNav.offAllNamed(destination);
  }

  void _onHaveAccount() {
    unawaited(
      ref.read(onboardingCompletionProvider.notifier).completeOnboarding(),
    );
    AppNav.toNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(onboardingServiceProvider);
    final slides = service.slides;
    final isLast = service.isLastPage(
      currentIndex: _pageIndex,
      totalSlides: slides.length,
    );

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: AuthBlobBackground(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppDimensions.radius24),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  decoration: BoxDecoration(
                    color: context.card.withValues(
                      alpha: context.isDark ? .76 : .86,
                    ),
                    borderRadius: BorderRadius.circular(AppDimensions.radius24),
                    border: Border.all(
                      color: context.border.withValues(
                        alpha: context.isDark ? .30 : .50,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      children: [
                        _TopBar(isLast: isLast, onSkip: _onSkip),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _Content(
                            pageCtrl: _pageCtrl,
                            slides: slides,
                            onPageChanged: _onPageChanged,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _BottomBar(
                          pageIndex: _pageIndex,
                          totalSlides: slides.length,
                          isLast: isLast,
                          onNext: () => _onNext(isLast),
                          onHaveAccount: _onHaveAccount,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الشريط العلوي: أزرار التبديل + زر التخطي
class _TopBar extends StatelessWidget {
  final bool isLast;
  final VoidCallback onSkip;

  const _TopBar({required this.isLast, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppToggles(alignment: Alignment.centerLeft, enableShadow: false),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Tk.onboardingTitle.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                Tk.onboardingSubtitle.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.mutedForeground,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        if (!isLast)
          TextButton(
            onPressed: onSkip,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 40),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              splashFactory: NoSplash.splashFactory,
              foregroundColor: context.mutedForeground,
            ),
            child: Text(
              Tk.onboardingSkip.tr,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }
}

/// المحتوى الرئيسي: PageView للشرائح
class _Content extends StatelessWidget {
  final PageController pageCtrl;
  final List<OnboardingSlide> slides;
  final ValueChanged<int> onPageChanged;

  const _Content({
    required this.pageCtrl,
    required this.slides,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;

        final compact = h < 520;
        final veryCompact = h < 360;
        final iconSize = veryCompact ? 84.0 : (compact ? 112.0 : 148.0);
        final innerSize = veryCompact ? 64.0 : (compact ? 88.0 : 116.0);
        final titleSize = veryCompact ? 22.0 : (compact ? 25.0 : 30.0);
        final subSize = veryCompact ? 12.5 : (compact ? 13.5 : 15.0);

        return PageView.builder(
          controller: pageCtrl,
          onPageChanged: onPageChanged,
          itemCount: slides.length,
          physics: const BouncingScrollPhysics(),
          itemBuilder: (_, i) {
            final s = slides[i];

            return _OnboardingPage(
              icon: s.icon,
              title: s.titleKey.tr,
              subtitle: s.subtitleKey.tr,
              step:
                  '${(i + 1).toString().padLeft(2, '0')} / ${slides.length.toString().padLeft(2, '0')}',
              availableHeight: h,
              veryCompact: veryCompact,
              iconWrap: iconSize,
              iconInner: innerSize,
              titleSize: titleSize,
              subtitleSize: subSize,
            );
          },
        );
      },
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String step;
  final double availableHeight;
  final bool veryCompact;

  final double iconWrap;
  final double iconInner;
  final double titleSize;
  final double subtitleSize;

  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.step,
    required this.availableHeight,
    required this.veryCompact,
    required this.iconWrap,
    required this.iconInner,
    required this.titleSize,
    required this.subtitleSize,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: availableHeight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.primary.withValues(
                      alpha: context.isDark ? .18 : .08,
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: context.primary.withValues(
                        alpha: context.isDark ? .28 : .16,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          step,
                          style: TextStyle(
                            color: context.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: .7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: veryCompact ? 8 : 14),
                _IconBadge(icon: icon, size: iconWrap, inner: iconInner),
                SizedBox(height: veryCompact ? 14 : 22),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: titleSize,
                    fontWeight: FontWeight.w900,
                    color: context.foreground,
                    height: 1.10,
                  ),
                ),
                SizedBox(height: veryCompact ? 8 : 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: subtitleSize,
                      height: 1.55,
                      color: context.mutedForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final double inner;

  const _IconBadge({
    required this.icon,
    required this.size,
    required this.inner,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: BrandGradients.royalBurgundy,
        border: Border.all(
          color: BrandColors.gold.withValues(alpha: context.isDark ? .62 : .48),
          width: 1.4,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .08),
              border: Border.all(
                color: Colors.white.withValues(alpha: .20),
                width: 1.2,
              ),
            ),
            child: Icon(icon, color: BrandColors.gold, size: inner * 0.48),
          ),
        ],
      ),
    );
  }
}

/// الشريط السفلي: نقاط المؤشر + زر الإجراء الرئيسي + رابط تسجيل الدخول
class _BottomBar extends StatelessWidget {
  final int pageIndex;
  final int totalSlides;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onHaveAccount;

  const _BottomBar({
    required this.pageIndex,
    required this.totalSlides,
    required this.isLast,
    required this.onNext,
    required this.onHaveAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Dots(count: totalSlides, index: pageIndex),
        const SizedBox(height: 14),
        AppButton(
          text: (isLast ? Tk.onboardingGetStarted : Tk.onboardingNext).tr,
          onPressed: onNext,
          enableShadow: false,
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: onHaveAccount,
          style: TextButton.styleFrom(
            foregroundColor: context.mutedForeground,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          ),
          child: Text(
            Tk.onboardingHaveAccount.tr,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int index;

  const _Dots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final active = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsetsDirectional.only(end: 7),
          width: active ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: active
                ? context.primary
                : context.border.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(99),
          ),
        );
      }),
    );
  }
}
