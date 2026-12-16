import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/modules/notifications/providers/notifications_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_banner_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_categories_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_collections_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_flash_sale_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_inline_banners_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_just_for_you_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_most_popular_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_new_items_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_top_products_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/shop_top_bar.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(homeContentProvider.notifier);
    final cartCount = ref.watch(cartProvider).itemCount;
    final hasFlashSale = ref.watch(
      homeContentProvider.select(
        (s) =>
            s.flashSale.isNotEmpty || s.isSectionLoading(HomeSection.flashSale),
      ),
    );
    final hasTopBanners = ref.watch(
      homeContentProvider.select(
        (s) =>
            s.bannersFor(BannerPlacements.homeTop).isNotEmpty ||
            s.isSectionLoading(HomeSection.banners),
      ),
    );
    final hasSectionBanners = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.homeSections).isNotEmpty,
      ),
    );
    final hasCollections = ref.watch(
      homeContentProvider.select((s) => s.collections.isNotEmpty),
    );

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final hPadding = HomeLayout.horizontalPadding(w);
            final contentW = (w - (hPadding * 2)).clamp(
              0.0,
              HomeLayout.maxContentWidth,
            );

            final productW = AppBreakpoints.isCompact(contentW)
                ? 156.0
                : (AppBreakpoints.isLarge(contentW) ? 184.0 : 172.0);
            final horizontalListH = (productW / 0.84) + 128.0;

            final justCols = AppBreakpoints.productGridColumns(contentW);

            return RefreshIndicator(
              color: context.primary,
              backgroundColor: context.card,
              onRefresh: () async {
                await notifier.refreshHome();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                // Bottom padding ensures floating bottom nav bar never obscures last items
                padding: EdgeInsets.fromLTRB(
                  hPadding,
                  10,
                  hPadding,
                  110 + bottomInset,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: HomeLayout.maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Prestigious Top Header (Brand, Location, Search, Actions)
                        ShopTopBar(
                          title: Tk.homeTitle.tr,
                          searchHint: Tk.homeSearchProductsHint.tr,
                          controller: notifier.searchController,
                          onTapField: () {
                            ref
                                .read(productSearchProvider.notifier)
                                .clearQuery();
                            AppNav.toNamed(AppRoutes.search);
                          },
                          showBrandHeader: true,
                          locationText: () {
                            final activeAddress =
                                ref.watch(selectedAddressProvider) ??
                                ref.watch(defaultAddressProvider);
                            if (activeAddress == null ||
                                activeAddress.isEmpty) {
                              return Tk.homeSelectDeliveryAddress.tr;
                            }
                            final addressSummary =
                                activeAddress.address.trim().isNotEmpty
                                ? activeAddress.address.trim()
                                : activeAddress.formatted.trim();
                            return Tk.homeDeliverTo.trParams({
                              'address': addressSummary,
                            });
                          }(),
                          onLocationTap: () =>
                              AppNav.toNamed(AppRoutes.addresses),
                          onNotifications: () =>
                              AppNav.toNamed(AppRoutes.notifications),
                          unreadNotificationsCount:
                              ref
                                  .watch(notificationsProvider)
                                  .asData
                                  ?.value
                                  .unreadCount ??
                              0,
                          onCart: () => AppNav.toNamed(AppRoutes.cart),
                          cartCount: cartCount,
                        ),

                        if (hasTopBanners) ...[
                          const SizedBox(height: 14),

                          // 2. Promotional Banners Carousel (Hero Stage)
                          const HomeBannerSection(),
                        ],

                        const SizedBox(height: 14),

                        // 4. Quick Category Story Pills
                        const HomeCategoriesSection(),

                        if (hasCollections) ...[
                          const SizedBox(height: 18),
                          const HomeCollectionsSection(),
                        ],

                        const SizedBox(height: 18),

                        // 5. Flash Sale (يظهر فقط في حال وجود عروض تخفيضات سريعة)
                        if (hasFlashSale) ...[
                          HomeFlashSaleSection(
                            itemWidth: productW,
                            height: horizontalListH,
                          ),
                          const SizedBox(height: 22),
                        ],

                        // 6. Top Ranked Products Showcase (Ranked #1, #2, #3 Best Products)
                        HomeTopProductsSection(
                          itemWidth: productW,
                          height: horizontalListH,
                        ),

                        const SizedBox(height: 20),

                        // 9. New Arrivals
                        HomeNewItemsSection(
                          itemWidth: productW,
                          height: horizontalListH,
                        ),

                        if (hasSectionBanners) ...[
                          const SizedBox(height: 22),
                          const HomeInlineBannersSection(),
                        ],

                        const SizedBox(height: 22),

                        // 10. Most Popular Items
                        HomeMostPopularSection(
                          itemWidth: productW,
                          height: horizontalListH,
                        ),

                        const SizedBox(height: 22),

                        // 11. Personalized Recommendations Grid
                        HomeJustForYouSection(crossAxisCount: justCols),
                      ],
                    ),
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
