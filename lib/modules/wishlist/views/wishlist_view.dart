import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/wishlist_tab_animated_body.dart';
import 'package:rwnaqk_frontend/modules/wishlist/widgets/wishlist_top_bar.dart';

/// شاشة المفضلة [WishlistScreen].
///
/// تمت هجرتها بنجاح إلى Riverpod 3 كـ ConsumerWidget مع إزالة أي Obx أو GetView.
class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // جلب عناصر المفضلة الحقيقية من السيرفر بشكل كسول فقط عند دخول هذه الشاشة
    ref.read(wishlistProvider.notifier).ensureLoaded();

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPadding = w >= AppBreakpoints.large
                ? 28.0
                : (w >= AppBreakpoints.compact ? 22.0 : 18.0);

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    hPadding,
                    10,
                    hPadding,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WishlistTopBar(title: Tk.wishlistTitle.tr),
                      const SizedBox(height: 14),
                      const Expanded(
                        child: WishlistTabAnimatedBody(isWishlist: true),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
