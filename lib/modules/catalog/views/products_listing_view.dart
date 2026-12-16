import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/active_filters_strip.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_controls_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_grid.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_banners_slider.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_experience_header.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_loading_more.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_sort_sheet.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_states.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_subcategories_bar.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_top_bar.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class ProductsListingScreen extends ConsumerStatefulWidget {
  const ProductsListingScreen({super.key});

  @override
  ConsumerState<ProductsListingScreen> createState() =>
      _ProductsListingScreenState();
}

class _ProductsListingScreenState extends ConsumerState<ProductsListingScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(productsListingProvider.notifier).initFromArgs(args);
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      ref.read(productsListingProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openFilters(BuildContext context) async {
    final state = ref.read(productsListingProvider);
    final repo = ref.read(productsRepositoryProvider);
    final result = await showModalBottomSheet<AppFilterResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppFilterSheet(
        initial: state.filterResult,
        facets: state.facets,
        initialCategoryContextId: state.categoryId != null
            ? int.tryParse(state.categoryId!)
            : null,
        onLoadCategories: (parentId) => AppFilterUtils.loadCategoryLevel(
          repo,
          parentId,
          facetCounts: state.facets?.categories,
        ),
        onResolveCategoryAncestors: (categoryId) =>
            AppFilterUtils.loadCategoryAncestors(
              repo,
              categoryId,
              facetCounts: state.facets?.categories,
            ),
        onLoadBrands: (query) => AppFilterUtils.loadBrands(repo, search: query),
      ),
    );

    if (result != null) {
      ref.read(productsListingProvider.notifier).setFilter(result);
    }
  }

  Future<void> _openSort(BuildContext context) async {
    final current = ref.read(productsListingProvider).sort;
    final selected = await ListingSortSheet.show(context, current: current);
    if (selected != null) {
      ref.read(productsListingProvider.notifier).setSort(selected);
    }
  }

  String? _contextLabelForSource(String source) {
    switch (source) {
      case 'new_items':
        return 'وصل حديثاً';
      case 'most_popular':
        return 'الأكثر طلباً';
      case 'top_products':
        return 'أفضل المنتجات';
      case 'just_for_you':
        return 'مختارة لك';
      case 'flash_sale':
        return 'عروض سريعة';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(productsListingProvider);
    final notifier = ref.read(productsListingProvider.notifier);
    final cartCount = ref.watch(cartProvider.select((s) => s.itemCount));
    final rawListingBanners = ref.watch(
      homeContentProvider.select(
        (s) => s.bannersFor(BannerPlacements.productsListing),
      ),
    );
    final listingBanners = filterValidBanners(
      rawListingBanners,
      excludeCategoryId: state.categoryId,
    );

    final currentCategoryInt = state.categoryId != null
        ? int.tryParse(state.categoryId!)
        : null;
    final subcategoriesAsync = currentCategoryInt != null
        ? ref.watch(listingSubcategoriesProvider(currentCategoryInt))
        : null;
    final subcategories = subcategoriesAsync?.value ?? const [];

    final isLoading = state.isLoading;
    final error = state.errorMessage;
    final items = state.items;
    final displayCount = state.totalCount ?? items.length;
    final showGrid = !isLoading && error == null && items.isNotEmpty;
    final showListingBanners =
        state.source != 'banner_offer' &&
        listingBanners.isNotEmpty &&
        error == null;

    final hasExperienceHeader = ListingExperienceHeader.supports(state.source);

    return Scaffold(
      backgroundColor: context.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;

          return SafeArea(
            top: !hasExperienceHeader,
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isWide ? 1200 : double.infinity,
                ),
                child: RefreshIndicator(
                  color: context.primary,
                  backgroundColor: context.card,
                  onRefresh: () => notifier.refreshList(forceRefresh: true),
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    slivers: [
                      if (hasExperienceHeader)
                        ListingExperienceHeader(
                          state: state,
                          cartCount: cartCount,
                          isWide: isWide,
                          onBack: () => Navigator.of(context).pop(),
                          onSearch: () => AppNav.toNamed(AppRoutes.search),
                          onCart: () => AppNav.toNamed(AppRoutes.cart),
                        )
                      else
                        ListingTopBar(
                          title: state.title,
                          cartCount: cartCount,
                          onBack: () => Navigator.of(context).pop(),
                          onSearch: () => AppNav.toNamed(AppRoutes.search),
                          onCart: () => AppNav.toNamed(AppRoutes.cart),
                        ),
                      if (subcategories.isNotEmpty)
                        SliverToBoxAdapter(
                          child: ListingSubcategoriesBar(
                            categories: subcategories,
                            onSelect: (cat) {
                              notifier.selectCategory(
                                cat.id.toString(),
                                title: cat.name,
                              );
                            },
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: ListingControlsBar(
                          count: displayCount,
                          isLoading: isLoading,
                          sort: state.sort,
                          filterCount: state.activeFilterCount,
                          contextLabel: hasExperienceHeader
                              ? null
                              : _contextLabelForSource(state.source),
                          onSortTap: () => _openSort(context),
                          onFilterTap: () => _openFilters(context),
                        ),
                      ),
                      if (state.filterResult != null &&
                          state.activeFilterCount > 0)
                        SliverToBoxAdapter(
                          child: ActiveFiltersStrip(
                            filter: state.filterResult!,
                            facets: state.facets,
                            resultsCount: isLoading ? null : displayCount,
                            onUpdateFilter: notifier.setFilter,
                            onClearAll: notifier.clearFilters,
                            onOpenFilterSheet: () => _openFilters(context),
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              16,
                              4,
                              16,
                              6,
                            ),
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 8)),
                      if (showListingBanners)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: ListingBannersSlider(
                              banners: listingBanners,
                            ),
                          ),
                        ),
                      if (isLoading)
                        const ListingSkeletonSliver()
                      else if (error != null)
                        ListingErrorSliver(
                          message: error,
                          onRetry: () =>
                              notifier.refreshList(forceRefresh: true),
                        )
                      else if (items.isEmpty)
                        ListingEmptySliver(
                          hasActiveFilters: state.activeFilterCount > 0,
                          onClearFilters: notifier.clearFilters,
                          onRefresh: () =>
                              notifier.refreshList(forceRefresh: true),
                        )
                      else
                        ListingGridSliver(items: items, source: state.source),
                      if (showGrid)
                        ListingLoadingMoreSliver(
                          isLoadingMore: state.isLoadingMore,
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
