import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';

/// زر فتح التصفية بأيقونة قمع واضحة ونص صريح وشارة دائرية متناسقة لعدد الفلاتر المفعّلة
class AppFilterButton extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  final int activeCount;

  const AppFilterButton({
    super.key,
    required this.onTap,
    this.size = 40,
    this.activeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final hasActive = activeCount > 0;
    final badgeText = activeCount > 9 ? '9+' : '$activeCount';

    return Center(
      child: Material(
        color: hasActive ? context.primary : context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: hasActive
                ? context.primary
                : context.border.withValues(alpha: 0.75),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: size,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    hasActive
                        ? Icons.filter_alt_rounded
                        : Icons.filter_alt_outlined,
                    color: hasActive
                        ? context.primaryForeground
                        : context.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    Tk.filterTitle.tr,
                    style: TextStyle(
                      color: hasActive
                          ? context.primaryForeground
                          : context.foreground,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  if (hasActive) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: badgeText.length == 1 ? 20 : null,
                      height: 20,
                      constraints: const BoxConstraints(
                        minWidth: 20,
                        minHeight: 20,
                        maxHeight: 20,
                      ),
                      padding: badgeText.length == 1
                          ? EdgeInsets.zero
                          : const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: context.primaryForeground,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          color: context.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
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
    );
  }
}
