import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/modules/catalog/models/products_listing_state.dart';

/// ترويسة بصرية مخصّصة تحوّل شاشة المنتجات إلى تجربة مستقلة حسب السياق:
/// - `banner_offer`: غلاف عرض ترويجي قابل للطي مع صورة/تدرج ملكي وشارة ذهبية.
/// - `top_products`: طابع فاخر للأعلى تقييماً مع شارة تاج ونجوم.
/// - `most_popular`: طابع رائج للأكثر طلباً.
/// - `new_items`: طابع تحريري عصري للإصدارات الجديدة.
/// - `just_for_you`: طابع منتقى شخصياً.
/// - `flash_sale`: طابع عروض سريعة.
class ListingExperienceHeader extends StatelessWidget {
  final ProductsListingState state;
  final int cartCount;
  final bool isWide;
  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback onCart;

  const ListingExperienceHeader({
    super.key,
    required this.state,
    required this.cartCount,
    this.isWide = false,
    required this.onBack,
    required this.onSearch,
    required this.onCart,
  });

  static bool supports(String source) {
    return source == 'banner_offer' ||
        source == 'top_products' ||
        source == 'most_popular' ||
        source == 'new_items' ||
        source == 'just_for_you' ||
        source == 'flash_sale';
  }

  @override
  Widget build(BuildContext context) {
    final isOffer = state.source == 'banner_offer';
    final expandedHeight = isWide
        ? (isOffer ? 280.0 : 172.0)
        : (isOffer ? 196.0 : 146.0);
    final style = _ExperienceStyle.fromState(context, state);

    return SliverAppBar(
      pinned: true,
      elevation: 0,
      expandedHeight: expandedHeight,
      backgroundColor: style.pinnedBackground,
      surfaceTintColor: style.pinnedBackground,
      foregroundColor: style.foreground,
      titleSpacing: 4,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: _HeaderIconPill(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: onBack,
          isDarkBackdrop: style.isDarkBackdrop,
        ),
      ),
      actions: [
        _HeaderIconPill(
          icon: Icons.search_rounded,
          onTap: onSearch,
          isDarkBackdrop: style.isDarkBackdrop,
        ),
        const SizedBox(width: 8),
        Stack(
          clipBehavior: Clip.none,
          children: [
            _HeaderIconPill(
              icon: Icons.shopping_bag_outlined,
              onTap: onCart,
              isDarkBackdrop: style.isDarkBackdrop,
            ),
            if (cartCount > 0)
              PositionedDirectional(
                top: -2,
                end: -2,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: BrandColors.gold,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    cartCount > 99 ? '99+' : '$cartCount',
                    style: const TextStyle(
                      color: BrandColors.lightText,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 14),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        titlePadding: const EdgeInsetsDirectional.only(
          start: 56,
          end: 108,
          bottom: 14,
        ),
        background: _ExperienceHeroBackground(
          state: state,
          style: style,
          isWide: isWide,
        ),
      ),
    );
  }
}

/// بطاقة ترويسة عرضية متجاوبة للشاشات الكبيرة (تدعم العرض الجانبي في لوحتين أو العرض الأفقي).
class ListingExperienceBannerCard extends StatelessWidget {
  final ProductsListingState state;
  final bool isSidebar;

  const ListingExperienceBannerCard({
    super.key,
    required this.state,
    this.isSidebar = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = _ExperienceStyle.fromState(context, state);
    final imageUrl = state.contextBannerImageUrl?.trim() ?? '';
    final hasImage = state.source == 'banner_offer' && imageUrl.isNotEmpty;
    final subtitle = state.contextSubtitle?.trim() ?? '';

    if (isSidebar) {
      return Container(
        key: const ValueKey('listing_wide_banner_sidebar'),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: context.isDark
                ? BrandColors.gold.withValues(alpha: 0.28)
                : context.border.withValues(alpha: 0.75),
          ),
          boxShadow: [
            BoxShadow(
              color: context.shadow.withValues(
                alpha: context.isDark ? 0.22 : 0.06,
              ),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasImage)
              AspectRatio(
                aspectRatio: 1.12,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppNetworkImage(
                      url: imageUrl,
                      fit: BoxFit.cover,
                      backgroundColor: Colors.transparent,
                      errorWidget: const SizedBox.shrink(),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.45, 1.0],
                          colors: [
                            Colors.transparent,
                            context.card.withValues(alpha: 0.92),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 12,
                      start: 12,
                      child: _ExperiencePillBadge(style: style),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(18, hasImage ? 6 : 18, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!hasImage) ...[
                    _ExperiencePillBadge(style: style),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    state.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.foreground,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      height: 1.25,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsetsDirectional.only(start: 10),
                      decoration: const BoxDecoration(
                        border: BorderDirectional(
                          start: BorderSide(color: BrandColors.gold, width: 3),
                        ),
                      ),
                      child: Text(
                        subtitle,
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('listing_wide_banner_card'),
      decoration: BoxDecoration(
        gradient: style.gradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: style.pillBorderColor.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: context.shadow.withValues(
              alpha: context.isDark ? 0.24 : 0.08,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 6,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: _ExperiencePillAndTitle(
                      state: state,
                      style: style,
                      subtitle: subtitle,
                      titleSize: 23,
                    ),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      0,
                      12,
                      12,
                      12,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: AppNetworkImage(
                          url: imageUrl,
                          fit: BoxFit.cover,
                          backgroundColor: Colors.transparent,
                          errorWidget: const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: _ExperiencePillAndTitle(
                state: state,
                style: style,
                subtitle: subtitle,
                titleSize: 22,
              ),
            ),
    );
  }
}

class _ExperiencePillAndTitle extends StatelessWidget {
  final ProductsListingState state;
  final _ExperienceStyle style;
  final String subtitle;
  final double titleSize;

  const _ExperiencePillAndTitle({
    required this.state,
    required this.style,
    required this.subtitle,
    this.titleSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ExperiencePillBadge(style: style),
            if (state.source == 'top_products') ...[
              const SizedBox(width: 8),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded, size: 14, color: BrandColors.gold),
                  Icon(Icons.star_rounded, size: 14, color: BrandColors.gold),
                  Icon(Icons.star_rounded, size: 14, color: BrandColors.gold),
                  Icon(Icons.star_rounded, size: 14, color: BrandColors.gold),
                  Icon(Icons.star_rounded, size: 14, color: BrandColors.gold),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          state.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: style.foreground,
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
            height: 1.2,
          ),
        ),
        if (state.source == 'banner_offer' && subtitle.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: style.foreground.withValues(alpha: 0.86),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _ExperiencePillBadge extends StatelessWidget {
  final _ExperienceStyle style;

  const _ExperiencePillBadge({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.pillBackground,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: style.pillBorderColor, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 13, color: style.pillForeground),
          const SizedBox(width: 5),
          Text(
            style.pillLabel,
            style: TextStyle(
              color: style.pillForeground,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderIconPill extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isDarkBackdrop;

  const _HeaderIconPill({
    required this.icon,
    required this.onTap,
    required this.isDarkBackdrop,
  });

  @override
  Widget build(BuildContext context) {
    return AppActionIconButton(
      icon: icon,
      onTap: onTap,
      size: 38,
      iconSize: 19,
      backgroundColor: isDarkBackdrop
          ? Colors.black.withValues(alpha: 0.28)
          : context.card,
      borderColor: isDarkBackdrop
          ? Colors.white.withValues(alpha: 0.18)
          : context.border.withValues(alpha: 0.7),
      iconColor: isDarkBackdrop ? Colors.white : context.foreground,
    );
  }
}

class _ExperienceHeroBackground extends StatelessWidget {
  final ProductsListingState state;
  final _ExperienceStyle style;
  final bool isWide;

  const _ExperienceHeroBackground({
    required this.state,
    required this.style,
    this.isWide = false,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = state.contextBannerImageUrl?.trim() ?? '';
    final hasImage = state.source == 'banner_offer' && imageUrl.isNotEmpty;
    final subtitle = state.contextSubtitle?.trim() ?? '';

    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(decoration: BoxDecoration(gradient: style.gradient)),
        if (hasImage)
          AppNetworkImage(
            url: imageUrl,
            fit: BoxFit.cover,
            backgroundColor: Colors.transparent,
            errorWidget: const SizedBox.shrink(),
          ),
        if (hasImage)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 1.0],
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: isWide ? 0.12 : 0.25),
                  BrandColors.burgundyDark.withValues(
                    alpha: isWide ? 0.58 : 0.78,
                  ),
                ],
              ),
            ),
          )
        else
          PositionedDirectional(
            end: -28,
            top: -18,
            child: IgnorePointer(
              child: Container(
                width: 148,
                height: 148,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      style.glowColor.withValues(alpha: 0.22),
                      style.glowColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              isWide ? 32 : 18,
              52,
              isWide ? 32 : 18,
              isWide ? 22 : 16,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: isWide
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: style.pillBackground,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: style.pillBorderColor,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            style.icon,
                            size: 13,
                            color: style.pillForeground,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            style.pillLabel,
                            style: TextStyle(
                              color: style.pillForeground,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.source == 'top_products') ...[
                      const SizedBox(width: 8),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: BrandColors.gold,
                          ),
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: BrandColors.gold,
                          ),
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: BrandColors.gold,
                          ),
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: BrandColors.gold,
                          ),
                          Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: BrandColors.gold,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  state.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: isWide ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    color: style.foreground,
                    fontSize: isWide
                        ? (state.source == 'banner_offer' ? 25 : 22)
                        : (state.source == 'banner_offer' ? 21 : 19),
                    fontWeight: FontWeight.w900,
                    height: 1.18,
                  ),
                ),
                if (state.source == 'banner_offer' && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: isWide ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      color: style.foreground.withValues(alpha: 0.90),
                      fontSize: isWide ? 14 : 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ExperienceStyle {
  final LinearGradient gradient;
  final Color pinnedBackground;
  final Color foreground;
  final Color glowColor;
  final Color pillBackground;
  final Color pillForeground;
  final Color pillBorderColor;
  final IconData icon;
  final String pillLabel;
  final bool isDarkBackdrop;

  const _ExperienceStyle({
    required this.gradient,
    required this.pinnedBackground,
    required this.foreground,
    required this.glowColor,
    required this.pillBackground,
    required this.pillForeground,
    required this.pillBorderColor,
    required this.icon,
    required this.pillLabel,
    required this.isDarkBackdrop,
  });

  factory _ExperienceStyle.fromState(
    BuildContext context,
    ProductsListingState state,
  ) {
    switch (state.source) {
      case 'banner_offer':
        return _ExperienceStyle(
          gradient: BrandGradients.royalBurgundy,
          pinnedBackground: BrandColors.burgundyDark,
          foreground: Colors.white,
          glowColor: BrandColors.gold,
          pillBackground: BrandColors.gold,
          pillForeground: BrandColors.lightText,
          pillBorderColor: BrandColors.gold,
          icon: Icons.local_offer_rounded,
          pillLabel: state.contextBadge?.trim().isNotEmpty == true
              ? state.contextBadge!.trim()
              : 'عرض خاص',
          isDarkBackdrop: true,
        );
      case 'top_products':
        return _ExperienceStyle(
          gradient: BrandGradients.deepNight,
          pinnedBackground: BrandColors.deepNight,
          foreground: Colors.white,
          glowColor: BrandColors.gold,
          pillBackground: BrandColors.gold.withValues(alpha: 0.18),
          pillForeground: BrandColors.gold,
          pillBorderColor: BrandColors.gold.withValues(alpha: 0.55),
          icon: Icons.workspace_premium_rounded,
          pillLabel: 'الأعلى تقييماً',
          isDarkBackdrop: true,
        );
      case 'most_popular':
        return _ExperienceStyle(
          gradient: const LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color(0xFF4A0724), Color(0xFF7B0C3C)],
          ),
          pinnedBackground: const Color(0xFF4A0724),
          foreground: Colors.white,
          glowColor: BrandColors.gold,
          pillBackground: Colors.white.withValues(alpha: 0.14),
          pillForeground: BrandColors.gold,
          pillBorderColor: BrandColors.gold.withValues(alpha: 0.45),
          icon: Icons.local_fire_department_rounded,
          pillLabel: 'رائج الآن',
          isDarkBackdrop: true,
        );
      case 'new_items':
        final isDark = context.isDark;
        return _ExperienceStyle(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: isDark
                ? const [Color(0xFF24111F), Color(0xFF33091F)]
                : const [Color(0xFFFCF2F7), Color(0xFFF8E3ED)],
          ),
          pinnedBackground: isDark
              ? const Color(0xFF24111F)
              : const Color(0xFFFCF2F7),
          foreground: isDark ? Colors.white : BrandColors.lightText,
          glowColor: BrandColors.burgundy,
          pillBackground: BrandColors.burgundy,
          pillForeground: Colors.white,
          pillBorderColor: BrandColors.burgundy,
          icon: Icons.new_releases_outlined,
          pillLabel: 'جديد الموسم',
          isDarkBackdrop: isDark,
        );
      case 'just_for_you':
        return _ExperienceStyle(
          gradient: BrandGradients.royalBurgundy,
          pinnedBackground: BrandColors.burgundyDark,
          foreground: Colors.white,
          glowColor: BrandColors.gold,
          pillBackground: Colors.white.withValues(alpha: 0.14),
          pillForeground: Colors.white,
          pillBorderColor: Colors.white.withValues(alpha: 0.25),
          icon: Icons.favorite_rounded,
          pillLabel: 'اختياراتك',
          isDarkBackdrop: true,
        );
      case 'flash_sale':
      default:
        return _ExperienceStyle(
          gradient: BrandGradients.royalBurgundy,
          pinnedBackground: BrandColors.burgundyDark,
          foreground: Colors.white,
          glowColor: BrandColors.gold,
          pillBackground: BrandColors.gold,
          pillForeground: BrandColors.lightText,
          pillBorderColor: BrandColors.gold,
          icon: Icons.bolt_rounded,
          pillLabel: 'عروض سريعة',
          isDarkBackdrop: true,
        );
    }
  }
}
