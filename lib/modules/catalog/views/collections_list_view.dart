import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/collections_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة جميع التشكيلات بتصميم تحريري منسق:
/// بطاقة غلاف بارزة (Featured Cover) يتبعها زوج بطاقات متناسقة الأبعاد 1:1.
class CollectionsListView extends ConsumerStatefulWidget {
  const CollectionsListView({super.key});

  @override
  ConsumerState<CollectionsListView> createState() =>
      _CollectionsListViewState();
}

class _CollectionsListViewState extends ConsumerState<CollectionsListView> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  bool _showSearch = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 260) {
      ref.read(collectionsListProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openCollection(ProductCollectionItem item) {
    AppNav.toNamed(AppRoutes.collectionDetails, arguments: item.slug);
  }

  Color _editorialBackground(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return Color.alphaBlend(
        const Color(0xFFD7B899).withValues(alpha: 0.05),
        context.background,
      );
    }
    return const Color(0xFFF7F3ED);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(collectionsListProvider);
    final notifier = ref.read(collectionsListProvider.notifier);
    final searchVisible = _showSearch || state.search.isNotEmpty;
    final bgColor = _editorialBackground(context);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          Tk.collectionsTitle.tr,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: true,
        backgroundColor: bgColor,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            icon: Icon(
              searchVisible ? Icons.close_rounded : Icons.search_rounded,
            ),
            onPressed: () {
              if (searchVisible) {
                _searchController.clear();
                notifier.updateSearch('');
                setState(() => _showSearch = false);
              } else {
                setState(() => _showSearch = true);
              }
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            color: context.border.withValues(alpha: 0.2),
          ),
        ),
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: searchVisible
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: TextField(
                      controller: _searchController,
                      onChanged: notifier.updateSearch,
                      textInputAction: TextInputAction.search,
                      autofocus: _showSearch && state.search.isEmpty,
                      decoration: InputDecoration(
                        hintText: Tk.collectionsSearchHint.tr,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: state.search.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  notifier.updateSearch('');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: context.card,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: context.border.withValues(alpha: 0.28),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: context.border.withValues(alpha: 0.28),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(child: _buildBody(context, state, notifier)),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    CollectionsListState state,
    CollectionsListNotifier notifier,
  ) {
    if (state.isLoading && state.items.isEmpty) {
      return const _EditorialCollectionsSkeleton();
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return AppErrorState(
        subtitle: state.errorMessage,
        buttonText: Tk.commonRetry.tr,
        onRetry: () => notifier.loadInitial(isRefresh: true),
      );
    }

    if (state.items.isEmpty) {
      return AppEmptyState(
        title: Tk.collectionsEmptyTitle.tr,
        subtitle: Tk.collectionsEmptySubtitle.tr,
      );
    }

    final rows = _buildStructuredRows(state.items);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = AppBreakpoints.isCompact(constraints.maxWidth);

        return RefreshIndicator(
          onRefresh: () => notifier.loadInitial(isRefresh: true),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  const SliverToBoxAdapter(child: _EditorialIntroHeader()),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    sliver: SliverList.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return switch (row) {
                          _LeadCoverRow(:final item, :final isFirst) =>
                            _LeadEditorialCoverCard(
                              item: item,
                              isCompact: isCompact,
                              heroTag: isFirst
                                  ? 'collection-magazine-hero-${item.slug}'
                                  : null,
                              onTap: () => _openCollection(item),
                            ),
                          _SquarePairRow(:final first, :final second) =>
                            _SquareEditorialPair(
                              first: first,
                              second: second,
                              onTap: _openCollection,
                            ),
                        };
                      },
                    ),
                  ),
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
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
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
                              onPressed: notifier.loadMore,
                              child: Text(Tk.commonRetry.tr),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<_CollectionRowSpec> _buildStructuredRows(
    List<ProductCollectionItem> items,
  ) {
    final rows = <_CollectionRowSpec>[];
    var i = 0;
    while (i < items.length) {
      if (i % 3 == 0) {
        rows.add(_LeadCoverRow(item: items[i], isFirst: i == 0));
        i += 1;
      } else {
        final second = (i + 1 < items.length) ? items[i + 1] : null;
        rows.add(_SquarePairRow(first: items[i], second: second));
        i += second != null ? 2 : 1;
      }
    }
    return rows;
  }
}

sealed class _CollectionRowSpec {
  const _CollectionRowSpec();
}

class _LeadCoverRow extends _CollectionRowSpec {
  final ProductCollectionItem item;
  final bool isFirst;

  const _LeadCoverRow({required this.item, required this.isFirst});
}

class _SquarePairRow extends _CollectionRowSpec {
  final ProductCollectionItem first;
  final ProductCollectionItem? second;

  const _SquarePairRow({required this.first, this.second});
}

class _EditorialIntroHeader extends StatelessWidget {
  const _EditorialIntroHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Tk.collectionsEditorialTitle.tr,
            style: TextStyle(
              color: context.foreground,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            Tk.collectionsEditorialSubtitle.tr,
            style: TextStyle(
              color: context.mutedForeground,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeadEditorialCoverCard extends StatelessWidget {
  final ProductCollectionItem item;
  final bool isCompact;
  final String? heroTag;
  final VoidCallback onTap;

  const _LeadEditorialCoverCard({
    required this.item,
    required this.isCompact,
    required this.heroTag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final promo = item.promotionalText ?? item.description;
    final countLabel = Tk.collectionsProductsCount.trParams({
      'count': '${item.productsCount}',
    });

    Widget image = item.imageUrl != null
        ? AppNetworkImage(
            url: item.imageUrl!,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorWidget: const _CollectionFallbackArt(),
          )
        : const _CollectionFallbackArt();

    if (heroTag != null) {
      image = Hero(tag: heroTag!, child: image);
    }

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: isCompact ? 16 / 10 : 21 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  image,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.14),
                          Colors.black.withValues(alpha: 0.08),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 14,
                    start: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.52),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        countLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 16,
                    end: 16,
                    bottom: 16,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isCompact ? 20 : 24,
                                  fontWeight: FontWeight.w900,
                                  height: 1.15,
                                ),
                              ),
                              if (promo != null) ...[
                                const SizedBox(height: 5),
                                Text(
                                  promo,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.45),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SquareEditorialPair extends StatelessWidget {
  final ProductCollectionItem first;
  final ProductCollectionItem? second;
  final ValueChanged<ProductCollectionItem> onTap;

  const _SquareEditorialPair({
    required this.first,
    required this.second,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _SquareEditorialTile(item: first, onTap: () => onTap(first)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: second != null
              ? _SquareEditorialTile(item: second!, onTap: () => onTap(second!))
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _SquareEditorialTile extends StatelessWidget {
  final ProductCollectionItem item;
  final VoidCallback onTap;

  const _SquareEditorialTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final countLabel = Tk.collectionsProductsCount.trParams({
      'count': '${item.productsCount}',
    });

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: item.imageUrl != null
                      ? AppNetworkImage(
                          url: item.imageUrl!,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorWidget: const _CollectionFallbackArt(),
                        )
                      : const _CollectionFallbackArt(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialCollectionsSkeleton extends StatelessWidget {
  const _EditorialCollectionsSkeleton();

  @override
  Widget build(BuildContext context) {
    final shimmer = context.border.withValues(alpha: 0.22);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        Container(
          width: 190,
          height: 24,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 260,
          height: 14,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 18),
        AspectRatio(
          aspectRatio: 16 / 10,
          child: Container(
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.78,
                child: Container(
                  decoration: BoxDecoration(
                    color: shimmer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AspectRatio(
                aspectRatio: 0.78,
                child: Container(
                  decoration: BoxDecoration(
                    color: shimmer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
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
        size: 34,
        color: context.primary.withValues(alpha: 0.7),
      ),
    );
  }
}
