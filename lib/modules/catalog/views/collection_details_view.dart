import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/collections_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/listing_grid.dart';

/// شاشة تفاصيل التشكيلة بتصميم افتتاحي (Editorial Lookbook) مع Hero Image
/// ومعلومات التشكيلة وشبكة المنتجات المشتركة.
class CollectionDetailsView extends ConsumerStatefulWidget {
  final String slug;

  const CollectionDetailsView({super.key, required this.slug});

  @override
  ConsumerState<CollectionDetailsView> createState() =>
      _CollectionDetailsViewState();
}

class _CollectionDetailsViewState extends ConsumerState<CollectionDetailsView> {
  final _scrollController = ScrollController();
  final _productsHeaderKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      ref
          .read(collectionDetailsProvider(widget.slug).notifier)
          .loadMoreProducts();
    }
  }

  void _scrollToProducts() {
    final targetContext = _productsHeaderKey.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collectionDetailsProvider(widget.slug));
    final notifier = ref.read(collectionDetailsProvider(widget.slug).notifier);
    final showShopCta = state.collection != null && state.products.isNotEmpty;

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: showShopCta
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _scrollToProducts,
                    icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                    label: Text(
                      Tk.collectionsShopAction.tr,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: context.primary,
                      foregroundColor: context.primaryForeground,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: _buildBody(context, state, notifier),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CollectionDetailsState state,
    CollectionDetailsNotifier notifier,
  ) {
    if (state.isLoading && state.collection == null) {
      return const _CollectionDetailsSkeleton();
    }

    if (state.errorMessage != null && state.collection == null) {
      return Scaffold(
        backgroundColor: context.background,
        appBar: AppBar(
          backgroundColor: context.background,
          surfaceTintColor: Colors.transparent,
        ),
        body: AppErrorState(
          subtitle: state.errorMessage,
          buttonText: Tk.commonRetry.tr,
          onRetry: () => notifier.loadInitial(isRefresh: true),
        ),
      );
    }

    final collection = state.collection;
    if (collection == null) {
      return Scaffold(
        backgroundColor: context.background,
        appBar: AppBar(
          backgroundColor: context.background,
          surfaceTintColor: Colors.transparent,
        ),
        body: AppEmptyState(
          title: Tk.collectionsEmptyTitle.tr,
          subtitle: Tk.collectionsEmptySubtitle.tr,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final heroHeight = (constraints.maxHeight * 0.40).clamp(220.0, 360.0);

        return RefreshIndicator(
          onRefresh: () => notifier.loadInitial(isRefresh: true),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              SliverAppBar(
                expandedHeight: heroHeight,
                pinned: true,
                stretch: true,
                backgroundColor: context.background,
                surfaceTintColor: Colors.transparent,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.background.withValues(alpha: 0.84),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      color: context.foreground,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'collection-hero-${collection.slug}',
                        child: collection.imageUrl != null
                            ? AppNetworkImage(
                                url: collection.imageUrl!,
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                errorWidget: const _CollectionFallbackArt(),
                              )
                            : const _CollectionFallbackArt(),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.65, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.22),
                              Colors.transparent,
                              context.background.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _EditorialCollectionInfo(collection: collection),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  key: _productsHeaderKey,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          Tk.collectionsProductsTitle.tr,
                          style: TextStyle(
                            color: context.foreground,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (collection.productsCount > 0 ||
                          state.products.isNotEmpty)
                        Text(
                          Tk.collectionsProductsCount.trParams({
                            'count':
                                '${collection.productsCount > 0 ? collection.productsCount : state.products.length}',
                          }),
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.products.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppEmptyState(
                      title: Tk.collectionsNoProductsTitle.tr,
                      subtitle: Tk.collectionsNoProductsSubtitle.tr,
                    ),
                  ),
                )
              else ...[
                ListingGridSliver(items: state.products),
                if (state.isLoadingMore)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      ),
                    ),
                  ),
                if (state.loadMoreError != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              state.loadMoreError!,
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          TextButton(
                            onPressed: notifier.loadMoreProducts,
                            child: Text(Tk.commonRetry.tr),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        );
      },
    );
  }
}

class _EditorialCollectionInfo extends StatelessWidget {
  final ProductCollectionItem collection;

  const _EditorialCollectionInfo({required this.collection});

  @override
  Widget build(BuildContext context) {
    final promo = collection.promotionalText;
    final description = collection.description;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            collection.title,
            style: TextStyle(
              color: context.foreground,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          if (promo != null) ...[
            const SizedBox(height: 8),
            Text(
              promo,
              style: TextStyle(
                color: context.primary,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ],
          if (description != null) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 13.5,
                height: 1.55,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Divider(height: 1, color: context.border.withValues(alpha: 0.2)),
        ],
      ),
    );
  }
}

class _CollectionDetailsSkeleton extends StatelessWidget {
  const _CollectionDetailsSkeleton();

  @override
  Widget build(BuildContext context) {
    final shimmer = context.border.withValues(alpha: 0.22);

    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Container(height: 340, color: shimmer),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 210,
                height: 26,
                decoration: BoxDecoration(
                  color: shimmer,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: 280,
                height: 16,
                decoration: BoxDecoration(
                  color: shimmer,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.72,
                      child: Container(
                        decoration: BoxDecoration(
                          color: shimmer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.72,
                      child: Container(
                        decoration: BoxDecoration(
                          color: shimmer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CollectionFallbackArt extends StatelessWidget {
  const _CollectionFallbackArt();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            context.primary.withValues(alpha: 0.16),
            context.primary.withValues(alpha: 0.05),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.auto_awesome_outlined,
        size: 40,
        color: context.primary.withValues(alpha: 0.7),
      ),
    );
  }
}
