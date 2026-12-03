import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

/// مؤشر خطوات الشراء الأربع، مصمم ليلائم عرض الهاتف مع اتجاه RTL.
class CartCheckoutStepper extends StatelessWidget {
  final int currentStep;

  const CartCheckoutStepper({super.key, required this.currentStep});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    const titles = ['السلة', 'التوصيل', 'الدفع', 'التأكيد'];
    const icons = [
      Icons.shopping_bag_outlined,
      Icons.local_shipping_outlined,
      Icons.payment_rounded,
      Icons.check_circle_outline_rounded,
    ];
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF24111F) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.borderDark : const Color(0xFFEDE3EA),
        ),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: BrandColors.burgundy.withValues(alpha: .04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < titles.length; i++) ...[
            Expanded(
              child: _StepItem(
                title: titles[i],
                icon: icons[i],
                number: i + 1,
                active: currentStep == i + 1,
                completed: currentStep > i + 1,
                dark: isDark,
              ),
            ),
            if (i < titles.length - 1)
              Container(
                width: 10,
                height: 2,
                margin: const EdgeInsets.only(bottom: 17),
                decoration: BoxDecoration(
                  color: currentStep > i + 1
                      ? const Color(0xFF059669)
                      : context.border.withValues(alpha: .5),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.title,
    required this.icon,
    required this.number,
    required this.active,
    required this.completed,
    required this.dark,
  });
  final String title;
  final IconData icon;
  final int number;
  final bool active;
  final bool completed;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final accent = dark ? BrandColors.gold : BrandColors.burgundy;
    final textColor = active
        ? accent
        : (completed
              ? const Color(0xFF059669)
              : (dark ? const Color(0xFFC8B9C1) : const Color(0xFF78606C)));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: active
                ? accent
                : (completed
                      ? const Color(0xFF059669)
                      : (dark
                            ? Colors.white.withValues(alpha: .08)
                            : const Color(0xFFF3ECF0))),
            shape: BoxShape.circle,
            border: active
                ? Border.all(color: accent.withValues(alpha: .35), width: 2)
                : null,
          ),
          child: Icon(
            completed ? Icons.check_rounded : icon,
            size: 15,
            color: active
                ? (dark ? BrandColors.deepNight : Colors.white)
                : (completed ? Colors.white : textColor),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textColor,
            fontSize: 10,
            fontWeight: active ? FontWeight.w900 : FontWeight.w700,
            fontFamily: 'Cairo',
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
