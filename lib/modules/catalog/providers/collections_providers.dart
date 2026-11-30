import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// حالة قائمة التشكيلات الموسمية مع البحث والترقيم الخادمي.
class CollectionsListState {
  final List<ProductCollectionItem> items;
  final CollectionPaginationMeta meta;
  final String search;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? loadMoreError;

  const CollectionsListState({
    this.items = const [],
    this.meta = const CollectionPaginationMeta(),
    this.search = '',
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.loadMoreError,
  });

  bool get hasMore => meta.hasMore;

  CollectionsListState copyWith({
    List<ProductCollectionItem>? items,
    CollectionPaginationMeta? meta,
    String? search,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    String? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return CollectionsListState(
      items: items ?? this.items,
      meta: meta ?? this.meta,
      search: search ?? this.search,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

final collectionsListProvider =
    NotifierProvider<CollectionsListNotifier, CollectionsListState>(
      CollectionsListNotifier.new,
    );

class CollectionsListNotifier extends Notifier<CollectionsListState> {
  CancelToken? _cancelToken;
  Timer? _debounce;
  bool _disposed = false;
  int? _inFlightPage;

  @override
  CollectionsListState build() {
    ref.onDispose(() {
      _disposed = true;
      _debounce?.cancel();
      _cancelToken?.cancel('CollectionsList disposed');
    });

    Future.microtask(() => loadInitial());
    return const CollectionsListState(isLoading: true);
  }

  Future<void> loadInitial({bool isRefresh = false}) async {
    _cancelToken?.cancel('New collections list request');
    final token = CancelToken();
    _cancelToken = token;
    _inFlightPage = 1;

    state = state.copyWith(
      isLoading: !isRefresh && state.items.isEmpty,
      isRefreshing: isRefresh,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );

    try {
      final repo = ref.read(productsRepositoryProvider);
      final result = await repo.getCollections(
        search: state.search,
        page: 1,
        perPage: 10,
        cancelToken: token,
      );

      if (_disposed || token.isCancelled) return;

      state = state.copyWith(
        items: result.items,
        meta: result.meta,
        isLoading: false,
        isRefreshing: false,
        clearError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || _disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
    } catch (e) {
      if (_disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
    } finally {
      if (_inFlightPage == 1) _inFlightPage = null;
    }
  }

  void updateSearch(String query) {
    final normalized = query.trim();
    if (normalized == state.search) return;

    _debounce?.cancel();
    state = state.copyWith(search: normalized);

    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!_disposed) {
        loadInitial();
      }
    });
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final nextPage = state.meta.currentPage + 1;
    if (_inFlightPage == nextPage) return;

    _inFlightPage = nextPage;
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    try {
      final repo = ref.read(productsRepositoryProvider);
      final result = await repo.getCollections(
        search: state.search,
        page: nextPage,
        perPage: state.meta.perPage,
        cancelToken: token,
      );

      if (_disposed || token.isCancelled) return;

      state = state.copyWith(
        items: [...state.items, ...result.items],
        meta: result.meta,
        isLoadingMore: false,
        clearLoadMoreError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || _disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: ApiErrorUtils.toMessage(e),
      );
    } catch (e) {
      if (_disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: ApiErrorUtils.toMessage(e),
      );
    } finally {
      if (_inFlightPage == nextPage) _inFlightPage = null;
    }
  }
}

/// حالة تفاصيل التشكيلة ومنتجاتها المرقمة بشكل مستقل.
class CollectionDetailsState {
  final ProductCollectionItem? collection;
  final List<HomeProductItem> products;
  final CollectionPaginationMeta productsMeta;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? loadMoreError;

  const CollectionDetailsState({
    this.collection,
    this.products = const [],
    this.productsMeta = const CollectionPaginationMeta(perPage: 12),
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.loadMoreError,
  });

  bool get hasMore => productsMeta.hasMore;

  CollectionDetailsState copyWith({
    ProductCollectionItem? collection,
    List<HomeProductItem>? products,
    CollectionPaginationMeta? productsMeta,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    String? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return CollectionDetailsState(
      collection: collection ?? this.collection,
      products: products ?? this.products,
      productsMeta: productsMeta ?? this.productsMeta,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ?? this.loadMoreError),
    );
  }
}

final collectionDetailsProvider = NotifierProvider.autoDispose
    .family<CollectionDetailsNotifier, CollectionDetailsState, String>(
      CollectionDetailsNotifier.new,
    );

class CollectionDetailsNotifier extends Notifier<CollectionDetailsState> {
  CollectionDetailsNotifier(this.slug);

  final String slug;
  CancelToken? _cancelToken;
  bool _disposed = false;
  int? _inFlightPage;

  @override
  CollectionDetailsState build() {
    ref.onDispose(() {
      _disposed = true;
      _cancelToken?.cancel('CollectionDetails disposed');
    });

    Future.microtask(() => loadInitial());
    return const CollectionDetailsState(isLoading: true);
  }

  Future<void> loadInitial({bool isRefresh = false}) async {
    _cancelToken?.cancel('New collection details request');
    final token = CancelToken();
    _cancelToken = token;
    _inFlightPage = 1;

    state = state.copyWith(
      isLoading: !isRefresh && state.collection == null,
      isRefreshing: isRefresh,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );

    try {
      final repo = ref.read(productsRepositoryProvider);
      final result = await repo.getCollectionDetails(
        slug,
        page: 1,
        perPage: 12,
        cancelToken: token,
      );

      if (_disposed || token.isCancelled) return;

      state = state.copyWith(
        collection: result.collection,
        products: result.products,
        productsMeta: result.productsMeta,
        isLoading: false,
        isRefreshing: false,
        clearError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || _disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
    } catch (e) {
      if (_disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ApiErrorUtils.toMessage(e),
      );
    } finally {
      if (_inFlightPage == 1) _inFlightPage = null;
    }
  }

  Future<void> loadMoreProducts() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final nextPage = state.productsMeta.currentPage + 1;
    if (_inFlightPage == nextPage) return;

    _inFlightPage = nextPage;
    final token = CancelToken();
    _cancelToken = token;

    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    try {
      final repo = ref.read(productsRepositoryProvider);
      final result = await repo.getCollectionDetails(
        slug,
        page: nextPage,
        perPage: state.productsMeta.perPage,
        cancelToken: token,
      );

      if (_disposed || token.isCancelled) return;

      state = state.copyWith(
        collection: result.collection,
        products: [...state.products, ...result.products],
        productsMeta: result.productsMeta,
        isLoadingMore: false,
        clearLoadMoreError: true,
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || _disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: ApiErrorUtils.toMessage(e),
      );
    } catch (e) {
      if (_disposed || token.isCancelled) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: ApiErrorUtils.toMessage(e),
      );
    } finally {
      if (_inFlightPage == nextPage) _inFlightPage = null;
    }
  }
}
