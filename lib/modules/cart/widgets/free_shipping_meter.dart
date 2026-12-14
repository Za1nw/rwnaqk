import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/data/models/cart_quote_model.dart';

/// عداد عروض التوصيل التدريجي في شاشة السلة.
/// يعتمد على خيارات التوصيل القادمة من السيرفر وإجمالي السلة الفعلي بعد خصومات المنتجات (`net_subtotal`)،
/// ويعرض ملخصاً مدمجاً مع إمكانية فتح قائمة جميع العروض في نافذة سفلية عند تعددها.
class FreeShippingMeter extends StatelessWidget {
  final double netSubtotal;
  final double? offerThreshold;
  final String? offerMessage;
  final bool isOfferApplied;
  final List<CartDeliveryOptionModel> deliveryOptions;
  final bool isRefreshing;

  const FreeShippingMeter({
    super.key,
    required this.netSubtotal,
    this.offerThreshold,
    this.offerMessage,
    this.isOfferApplied = false,
    this.deliveryOptions = const [],
    this.isRefreshing = false,
  });

  static String _offerLabel(CartDeliveryOptionModel option) {
    final type = option.offerDiscountType;
    final value = option.offerDiscountValue ?? 0;
    if (type == 'free_shipping') {
      return 'توصيل مجاني';
    }
    if (type == 'percentage' && value > 0) {
      final pct = value == value.roundToDouble()
          ? value.toInt().toString()
          : value.toStringAsFixed(0);
      return 'خصم $pct% على التوصيل';
    }
    if (type == 'flat' && value > 0) {
      return 'خصم ${AppMoneyUtils.riyal(value)} على التوصيل';
    }
    return 'خصم التوصيل';
  }

  static bool _isOptionUnlocked(
    CartDeliveryOptionModel option,
    double netSubtotal,
  ) {
    final threshold = option.offerMinGrossSubtotal ?? 0;
    return option.offerApplied || netSubtotal >= threshold;
  }

  @override
  Widget build(BuildContext context) {
    final eligible =
        deliveryOptions
            .where(
              (o) => o.isOfferEligible && (o.offerMinGrossSubtotal ?? 0) > 0,
            )
            .toList()
          ..sort((a, b) {
            final cmp = (a.offerMinGrossSubtotal ?? 0).compareTo(
              b.offerMinGrossSubtotal ?? 0,
            );
            if (cmp != 0) return cmp;
            if (a.offerDiscountType == 'free_shipping' &&
                b.offerDiscountType != 'free_shipping') {
              return 1;
            }
            if (b.offerDiscountType == 'free_shipping' &&
                a.offerDiscountType != 'free_shipping') {
              return -1;
            }
            return 0;
          });

    final unlockedOffers = <CartDeliveryOptionModel>[];
    final lockedOffers = <CartDeliveryOptionModel>[];
    for (final option in eligible) {
      if (_isOptionUnlocked(option, netSubtotal)) {
        unlockedOffers.add(option);
      } else {
        lockedOffers.add(option);
      }
    }

    final double? effectiveThreshold;
    final bool hasUnlockedAny;
    final bool isAllUnlocked;
    final String headline;
    final String subtitle;

    if (eligible.isNotEmpty) {
      hasUnlockedAny = unlockedOffers.isNotEmpty;
      final nextOffer = lockedOffers.isNotEmpty ? lockedOffers.first : null;
      final bestUnlocked = unlockedOffers.isNotEmpty
          ? unlockedOffers.last
          : null;

      if (nextOffer != null) {
        isAllUnlocked = false;
        effectiveThreshold = nextOffer.offerMinGrossSubtotal;
        final remaining = (effectiveThreshold! - netSubtotal).clamp(
          0.0,
          effectiveThreshold,
        );
        final nextLabel = _offerLabel(nextOffer);

        if (hasUnlockedAny && bestUnlocked != null) {
          headline =
              'أضف بـ ${AppMoneyUtils.riyal(remaining)} للترقية إلى $nextLabel';
          subtitle =
              'تم فتح ${_offerLabel(bestUnlocked)} • العرض التالي عبر ${nextOffer.displayName}';
        } else {
          headline =
              'أضف بـ ${AppMoneyUtils.riyal(remaining)} للحصول على $nextLabel';
          final higherFree = lockedOffers
              .cast<CartDeliveryOptionModel?>()
              .firstWhere(
                (o) =>
                    o != null &&
                    o.deliveryTypeId != nextOffer.deliveryTypeId &&
                    o.offerDiscountType == 'free_shipping',
                orElse: () => null,
              );
          subtitle =
              higherFree != null &&
                  (higherFree.offerMinGrossSubtotal ?? 0) > effectiveThreshold
              ? 'والتوصيل المجاني يبدأ من ${AppMoneyUtils.riyal(higherFree.offerMinGrossSubtotal!)}'
              : 'عروض التوصيل تبدأ من ${AppMoneyUtils.riyal(effectiveThreshold)} لإجمالي سلتك الفعلي';
        }
      } else {
        isAllUnlocked = true;
        effectiveThreshold =
            bestUnlocked?.offerMinGrossSubtotal ?? offerThreshold;
        final hasFreeShipping = unlockedOffers.any(
          (o) => o.offerDiscountType == 'free_shipping',
        );
        headline = hasFreeShipping
            ? 'مبروك، تأهلت للتوصيل المجاني'
            : 'مبروك، تأهلت لأفضل عرض توصيل';
        final serverMsg =
            bestUnlocked?.offerMessage?.trim() ?? offerMessage?.trim();
        subtitle = (serverMsg != null && serverMsg.isNotEmpty)
            ? serverMsg
            : 'اختر طريقة التوصيل المشمولة بالعرض في الخطوة التالية';
      }
    } else {
      final threshold = offerThreshold;
      if (threshold == null || threshold <= 0) {
        return const SizedBox.shrink();
      }
      effectiveThreshold = threshold;
      isAllUnlocked = isOfferApplied || netSubtotal >= threshold;
      hasUnlockedAny = isAllUnlocked;
      final remaining = (threshold - netSubtotal).clamp(0.0, threshold);
      headline = isAllUnlocked
          ? 'مبروك، تأهلت لخصم التوصيل'
          : 'أضف بـ ${AppMoneyUtils.riyal(remaining)} للحصول على خصم التوصيل';
      subtitle = isAllUnlocked
          ? ((offerMessage != null && offerMessage!.trim().isNotEmpty)
                ? offerMessage!.trim()
                : 'اختر طريقة التوصيل المشمولة بالعرض في الخطوة التالية')
          : 'عروض التوصيل تبدأ من ${AppMoneyUtils.riyal(threshold)} لإجمالي سلتك الفعلي';
    }

    final threshold = effectiveThreshold;
    if (threshold == null || threshold <= 0) {
      return const SizedBox.shrink();
    }

    final isDark = context.isDark;
    final progress = isAllUnlocked
        ? 1.0
        : (netSubtotal / threshold).clamp(0.0, 1.0);
    final percent = (progress * 100).round();

    final successColor = isDark ? AppColors.successDark : AppColors.success;
    final accentColor = isAllUnlocked
        ? successColor
        : (isDark ? BrandColors.gold : BrandColors.burgundy);
    final cardSurface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final cardBg = isAllUnlocked
        ? Color.alphaBlend(
            successColor.withValues(alpha: isDark ? 0.14 : 0.08),
            cardSurface,
          )
        : cardSurface;
    final borderColor = isAllUnlocked
        ? successColor.withValues(alpha: isDark ? 0.42 : 0.32)
        : (isDark ? AppColors.borderDark : AppColors.borderLight);

    return Semantics(
      container: true,
      label: '$headline. $subtitle',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    isAllUnlocked
                        ? Icons.verified_rounded
                        : (hasUnlockedAny
                              ? Icons.local_shipping_rounded
                              : Icons.local_shipping_outlined),
                    size: 20,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isAllUnlocked
                              ? successColor
                              : (isDark
                                    ? AppColors.textPrimaryDark
                                    : AppColors.textPrimaryLight),
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          fontFamily: 'Cairo',
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isAllUnlocked
                              ? successColor.withValues(alpha: 0.90)
                              : (isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight),
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                          fontFamily: 'Cairo',
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isRefreshing) ...[
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        '$percent%',
                        style: TextStyle(
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: progress),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              builder: (context, animatedProgress, _) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final fillWidth = (constraints.maxWidth * animatedProgress)
                        .clamp(0.0, constraints.maxWidth);
                    return Stack(
                      alignment: AlignmentDirectional.centerStart,
                      children: [
                        Container(
                          height: 7,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.10)
                                : AppColors.borderLight,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        Container(
                          height: 7,
                          width: fillWidth,
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
            if (eligible.length > 1) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      unlockedOffers.isEmpty
                          ? '${eligible.length} عروض توصيل متاحة حسب قيمة السلة'
                          : 'تم فتح ${unlockedOffers.length} من ${eligible.length} عروض توصيل',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _showOffersSheet(
                        context,
                        eligible: eligible,
                        netSubtotal: netSubtotal,
                        isDark: isDark,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'عرض العروض (${eligible.length})',
                              style: TextStyle(
                                color: accentColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 16,
                              color: accentColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showOffersSheet(
    BuildContext context, {
    required List<CartDeliveryOptionModel> eligible,
    required double netSubtotal,
    required bool isDark,
  }) {
    final successColor = isDark ? AppColors.successDark : AppColors.success;
    final accentColor = isDark ? BrandColors.gold : BrandColors.burgundy;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.backgroundLight,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.20)
                        : AppColors.borderLight,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 20,
                      color: accentColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'عروض خصم التوصيل',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.textPrimaryDark
                                  : AppColors.textPrimaryLight,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          Text(
                            'إجمالي سلتك الفعلي: ${AppMoneyUtils.riyal(netSubtotal)}',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                      tooltip: 'إغلاق',
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 18, 22),
                  itemCount: eligible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final option = eligible[index];
                    final threshold = option.offerMinGrossSubtotal ?? 0;
                    final unlocked = _isOptionUnlocked(option, netSubtotal);
                    final remaining = (threshold - netSubtotal).clamp(
                      0.0,
                      threshold,
                    );
                    final rowColor = unlocked ? successColor : accentColor;

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: unlocked
                            ? successColor.withValues(
                                alpha: isDark ? 0.14 : 0.08,
                              )
                            : (isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : AppColors.surfaceLight),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: unlocked
                              ? successColor.withValues(alpha: 0.35)
                              : (isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderLight),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            unlocked
                                ? Icons.check_circle_rounded
                                : Icons.lock_outline_rounded,
                            size: 19,
                            color: rowColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _offerLabel(option),
                                  style: TextStyle(
                                    color: unlocked
                                        ? successColor
                                        : (isDark
                                              ? AppColors.textPrimaryDark
                                              : AppColors.textPrimaryLight),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  option.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.textSecondaryDark
                                        : AppColors.textSecondaryLight,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                unlocked
                                    ? 'مفتوح'
                                    : 'الحد ${AppMoneyUtils.riyal(threshold)}',
                                style: TextStyle(
                                  color: unlocked
                                      ? successColor
                                      : (isDark
                                            ? AppColors.textPrimaryDark
                                            : AppColors.textPrimaryLight),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              Text(
                                unlocked
                                    ? 'من ${AppMoneyUtils.riyal(threshold)}'
                                    : 'متبقي ${AppMoneyUtils.riyal(remaining)}',
                                style: TextStyle(
                                  color: isDark
                                      ? AppColors.textSecondaryDark
                                      : AppColors.textSecondaryLight,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// عنصر تمهيدي يظهر فوراً أثناء تحميل عروض التوصيل لأول مرة قبل توفر كاش محلي.
class FreeShippingMeterSkeleton extends StatelessWidget {
  const FreeShippingMeterSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accentColor = isDark ? BrandColors.gold : BrandColors.burgundy;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_shipping_outlined, size: 20, color: accentColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'جاري التحقق من عروض التوصيل المتاحة لسلتك...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark
                        ? AppColors.textPrimaryDark
                        : AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 7,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.10)
                  : AppColors.borderLight,
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
          ),
        ],
      ),
    );
  }
}
