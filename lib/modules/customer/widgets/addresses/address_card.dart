import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';

/// بطاقة عرض عنوان الشحن والتوصيل الفاخرة العصرية
class AddressCard extends StatelessWidget {
  final ShippingAddress address;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const AddressCard({
    super.key,
    required this.address,
    required this.onSetDefault,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDefault = address.isDefault;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B0E19) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDefault
              ? (isDark
                  ? BrandColors.gold.withValues(alpha: 0.35)
                  : BrandColors.burgundy.withValues(alpha: 0.22))
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFF0EBEF)),
          width: isDefault ? 1.3 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: isDefault
                ? (isDark
                    ? BrandColors.gold.withValues(alpha: 0.08)
                    : BrandColors.burgundy.withValues(alpha: 0.06))
                : Colors.black.withValues(alpha: isDark ? 0.25 : 0.035),
            blurRadius: isDefault ? 16 : 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. رأس البطاقة: الأيقونة، اسم المدينة، التصنيف وشارة الافتراضي
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                // أيقونة نوع العنوان (المنزل، العمل، أو موقع عام)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark
                        ? (isDefault
                            ? BrandColors.gold.withValues(alpha: 0.15)
                            : Colors.white.withValues(alpha: 0.07))
                        : (isDefault
                            ? BrandColors.burgundy.withValues(alpha: 0.09)
                            : const Color(0xFFF7F3F6)),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    _getLabelIcon(address.label),
                    size: 21,
                    color: isDark
                        ? (isDefault ? BrandColors.gold : Colors.white70)
                        : (isDefault ? BrandColors.burgundy : const Color(0xFF6E0131)),
                  ),
                ),
                const SizedBox(width: 12),

                // اسم المدينة والتصنيف والمديرية
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              address.city.isNotEmpty
                                  ? '${address.city}، ${address.country}'
                                  : address.country,
                              style: AppTextTheme.cairo(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E0A17),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (address.label != null && address.label!.trim().isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? BrandColors.gold.withValues(alpha: 0.15)
                                    : BrandColors.burgundy.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                address.label!.trim(),
                                style: AppTextTheme.cairo(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? BrandColors.gold : BrandColors.burgundy,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (address.postcode.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'المديرية: ${address.postcode.trim()}',
                          style: AppTextTheme.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white54
                                : const Color(0xFF8A7784),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),

                // شارة العنوان الافتراضي
                if (isDefault)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? BrandColors.gold.withValues(alpha: 0.16)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark
                            ? BrandColors.gold.withValues(alpha: 0.45)
                            : const Color(0xFFFDE68A),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: isDark ? BrandColors.gold : const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'الافتراضي',
                          style: AppTextTheme.cairo(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? BrandColors.gold : const Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // 2. تفاصيل العنوان المكتوب
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              address.address,
              style: AppTextTheme.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFFD6CED4) : const Color(0xFF42303B),
                height: 1.45,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(height: 8),

          // 3. شريط الشارات الذكية (تغطية جغرافية، موقع GPS، شريحة توصيل) - باستخدام Wrap لحماية كاملة من الـ Overflow
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // شارة GPS دقيق
                if (address.latitude != null && address.longitude != null)
                  _buildGpsBadge(isDark),

                // شارة حالة التغطية
                _buildCoverageBadge(address, isDark),

                // شارة شريحة التوصيل إن وُجدت
                if (address.deliveryTier != null)
                  _buildDeliveryTierBadge(address.deliveryTier!, isDark),
              ],
            ),
          ),

          // 4. بيانات المستلم ورقم الهاتف (إن وُجدت)
          if ((address.contactName != null && address.contactName!.trim().isNotEmpty) ||
              (address.phone != null && address.phone!.trim().isNotEmpty)) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.035)
                      : const Color(0xFFF9F7F8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 13.5,
                      color: isDark ? Colors.white60 : const Color(0xFF786270),
                    ),
                    const SizedBox(width: 5),
                    if (address.contactName != null && address.contactName!.trim().isNotEmpty)
                      Flexible(
                        child: Text(
                          address.contactName!.trim(),
                          style: AppTextTheme.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white : const Color(0xFF26141E),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (address.contactName != null &&
                        address.contactName!.trim().isNotEmpty &&
                        address.phone != null &&
                        address.phone!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          '•',
                          style: TextStyle(
                            color: isDark ? Colors.white30 : const Color(0xFFB0A2AC),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (address.phone != null && address.phone!.trim().isNotEmpty) ...[
                      Icon(
                        Icons.phone_outlined,
                        size: 12,
                        color: isDark ? Colors.white60 : const Color(0xFF786270),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        address.phone!.trim(),
                        textDirection: TextDirection.ltr,
                        style: AppTextTheme.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : const Color(0xFF5A4452),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 10),
          Divider(
            height: 1,
            thickness: 0.7,
            color: isDark
                ? Colors.white.withValues(alpha: 0.07)
                : const Color(0xFFF0EBEF),
          ),

          // 5. شريط الإجراءات السفلي (التعيين كافتراضي، التعديل، الحذف)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                if (!isDefault)
                  InkWell(
                    onTap: onSetDefault,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                            color: isDark ? BrandColors.gold : BrandColors.burgundy,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'تعيين كافتراضي',
                            style: AppTextTheme.cairo(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? BrandColors.gold : BrandColors.burgundy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: isDark ? BrandColors.gold : BrandColors.burgundy,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'العنوان المعتمد لطلباتك',
                        style: AppTextTheme.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark ? BrandColors.gold : BrandColors.burgundy,
                        ),
                      ),
                    ],
                  ),

                const Spacer(),

                // زر التعديل العصري
                _ActionButton(
                  icon: Icons.edit_outlined,
                  tooltip: Tk.commonEdit.tr,
                  isDark: isDark,
                  onTap: onEdit,
                ),
                const SizedBox(width: 6),

                // زر الحذف العصري
                _ActionButton(
                  icon: Icons.delete_outline_rounded,
                  tooltip: Tk.commonDelete.tr,
                  isDark: isDark,
                  isDestructive: true,
                  onTap: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// أيقونة تمييز نوع العنوان تلقائياً
  IconData _getLabelIcon(String? label) {
    final l = (label ?? '').trim().toLowerCase();
    if (l.contains('منزل') || l.contains('بيت') || l.contains('home')) {
      return Icons.home_rounded;
    } else if (l.contains('عمل') || l.contains('مكتب') || l.contains('work') || l.contains('office')) {
      return Icons.business_center_rounded;
    } else if (l.contains('استراحة') || l.contains('شاليه')) {
      return Icons.weekend_rounded;
    }
    return Icons.location_on_rounded;
  }

  /// شارة حالة التغطية الجغرافية المستلمة من السيرفر
  Widget _buildCoverageBadge(ShippingAddress address, bool isDark) {
    final isOutOfCoverage =
        !address.isServiceable || address.coverageStatus == 'out_of_coverage';
    final isFullCoverage = address.coverageStatus == 'in_district';

    final Color bgColor;
    final Color textColor;
    final Color borderColor;
    final IconData icon;
    final String text;

    if (isOutOfCoverage) {
      bgColor = isDark ? const Color(0xFF381515) : const Color(0xFFFEF2F2);
      textColor = const Color(0xFFEF4444);
      borderColor = const Color(0xFFFCA5A5).withValues(alpha: 0.5);
      icon = Icons.cancel_outlined;
      text = 'خارج التغطية';
    } else if (isFullCoverage) {
      bgColor = isDark ? const Color(0xFF0F3222) : const Color(0xFFF0FDF4);
      textColor = const Color(0xFF16A34A);
      borderColor = const Color(0xFF86EFAC).withValues(alpha: 0.5);
      icon = Icons.check_circle_outline_rounded;
      text = 'تغطية كاملة';
    } else {
      bgColor = isDark ? const Color(0xFF32230D) : const Color(0xFFFFFBEB);
      textColor = const Color(0xFFD97706);
      borderColor = const Color(0xFFFDE68A).withValues(alpha: 0.5);
      icon = Icons.info_outline_rounded;
      text = 'تغطية بالمحافظة';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11.5, color: textColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  /// شارة تثبيت الموقع الدقيق عبر الـ GPS
  Widget _buildGpsBadge(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0D3123) : const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFF6EE7B7).withValues(alpha: 0.5),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.location_searching_rounded,
            size: 11,
            color: Color(0xFF059669),
          ),
          const SizedBox(width: 4),
          Text(
            'موقع دقيق (GPS)',
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFF34D399) : const Color(0xFF047857),
            ),
          ),
        ],
      ),
    );
  }

  /// شارة شريحة التوصيل ورسومها
  Widget _buildDeliveryTierBadge(Map<String, dynamic> tier, bool isDark) {
    final name = tier['name']?.toString() ?? 'شريحة التوصيل';
    final rawPrice = tier['price'];
    final priceNum = rawPrice != null ? num.tryParse(rawPrice.toString()) : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            size: 12,
            color: BrandColors.burgundy,
          ),
          const SizedBox(width: 4),
          Text(
            name,
            style: AppTextTheme.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
            ),
          ),
          if (priceNum != null) ...[
            const SizedBox(width: 4),
            Text(
              '• ${AppMoneyUtils.riyal(priceNum)}',
              style: AppTextTheme.cairo(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: BrandColors.burgundy,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// زر إجراء مدمج وناعم بتصميم دائري مريح
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool isDark;
  final bool isDestructive;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.isDark,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color iconColor;

    if (isDestructive) {
      bgColor = isDark ? const Color(0xFF3A1818) : const Color(0xFFFEF2F2);
      iconColor = const Color(0xFFDC2626);
    } else {
      bgColor = isDark ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFF7F3F6);
      iconColor = isDark ? Colors.white70 : const Color(0xFF5A4452);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDestructive
                  ? const Color(0xFFFCA5A5).withValues(alpha: 0.3)
                  : (isDark ? Colors.white10 : const Color(0xFFECE5EA)),
              width: 0.7,
            ),
          ),
          child: Icon(
            icon,
            size: 16.5,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}
