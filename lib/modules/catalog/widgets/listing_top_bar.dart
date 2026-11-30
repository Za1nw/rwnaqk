import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';

class ListingTopBar extends StatelessWidget {
  final String title;
  final int cartCount;

  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback onCart;

  const ListingTopBar({
    super.key,
    required this.title,
    this.cartCount = 0,
    required this.onBack,
    required this.onSearch,
    required this.onCart,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      elevation: 0,
      backgroundColor: context.background,
      surfaceTintColor: context.background,
      titleSpacing: 4,
      leading: IconButton(
        onPressed: onBack,
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: context.foreground),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: context.foreground,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
      actions: [
        AppActionIconButton(
          icon: Icons.search_rounded,
          onTap: onSearch,
          size: 38,
          iconSize: 19,
          backgroundColor: context.card,
          borderColor: context.border.withValues(alpha: 0.7),
          iconColor: context.foreground,
        ),
        const SizedBox(width: 8),
        Stack(
          clipBehavior: Clip.none,
          children: [
            AppActionIconButton(
              icon: Icons.shopping_bag_outlined,
              onTap: onCart,
              size: 38,
              iconSize: 19,
              backgroundColor: context.card,
              borderColor: context.border.withValues(alpha: 0.7),
              iconColor: context.foreground,
            ),
            if (cartCount > 0)
              PositionedDirectional(
                top: -2,
                end: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: context.primary,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    cartCount > 99 ? '99+' : '$cartCount',
                    style: TextStyle(
                      color: context.primaryForeground,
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
    );
  }
}
