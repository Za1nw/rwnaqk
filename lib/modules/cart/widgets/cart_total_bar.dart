import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_dimensions.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';

class CartTotalBar extends StatelessWidget {
  final double total;
  final VoidCallback onCheckout;
  final bool enabled;

  // Reusable customization
  final String totalLabel;
  final String checkoutText;
  final IconData? checkoutIcon;
  final Color? buttonBg;
  final Color? buttonFg;
  final bool outlinedButton;
  final String? helperText;
  final double buttonWidth;

  const CartTotalBar({
    super.key,
    required this.total,
    required this.onCheckout,
    required this.enabled,
    this.totalLabel = 'Total',
    this.checkoutText = 'Checkout',
    this.checkoutIcon,
    this.buttonBg,
    this.buttonFg,
    this.outlinedButton = false,
    this.helperText,
    this.buttonWidth = 175,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primaryColor = isDark ? BrandColors.gold : BrandColors.burgundy;
    final defaultBtnBg = buttonBg ?? primaryColor;
    final defaultBtnFg =
        buttonFg ?? (isDark ? AppColors.deepNight : Colors.white);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppDimensions.radius24),
        ),
        border: Border(
          top: BorderSide(
            color: isDark
                ? BrandColors.gold.withValues(alpha: 0.25)
                : BrandColors.burgundy.withValues(alpha: 0.12),
            width: 1.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: (isDark ? Colors.black : BrandColors.burgundy).withValues(
              alpha: isDark ? 0.38 : 0.08,
            ),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPad = w > 1120 ? (w - 1120) / 2 + 16.0 : 16.0;
            return Padding(
              padding: EdgeInsetsDirectional.fromSTEB(hPad, 10, hPad, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Total Details
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          totalLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white60
                                : AppColors.textSecondaryLight,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppMoneyUtils.riyal(total),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: primaryColor,
                            fontFamily: 'Cairo',
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (helperText != null &&
                            helperText!.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            helperText!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white54
                                  : const Color(0xFF8E7684),
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Primary Checkout Button
                  Flexible(
                    flex: 0,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: buttonWidth,
                        minWidth: 140,
                      ),
                      child: Opacity(
                        opacity: enabled ? 1.0 : 0.6,
                        child: AppButton(
                          text: checkoutText,
                          icon: checkoutIcon,
                          height: 48,
                          outlined: outlinedButton,
                          backgroundColor: defaultBtnBg,
                          foregroundColor: defaultBtnFg,
                          onPressed: onCheckout,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
