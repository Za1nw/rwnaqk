import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/catalog_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';

class RecordedFacetsCall {
  final int page;
  final int limit;
  final ListingSort sort;
  final double? minPrice;
  final double? maxPrice;
  final String? categoryId;
  final List<int>? brandIds;
  final Map<int, List<int>>? attributes;
  final bool? inStock;
  final double? minDiscount;
  final double? maxDiscount;
  final bool skipFacets;
  final String? search;
  final bool? isFeatured;
  final bool? isFlashSale;

  RecordedFacetsCall({
    required this.page,
    required this.limit,
    required this.sort,
    this.minPrice,
    this.maxPrice,
    this.categoryId,
    this.brandIds,
    this.attributes,
    this.inStock,
    this.minDiscount,
    this.maxDiscount,
    required this.skipFacets,
    this.search,
    this.isFeatured,
    this.isFlashSale,
  });
}

class MockRolloutProductsRepository implements IProductsRepository {
  final List<RecordedFacetsCall> recordedCalls = [];

  FilterFacets mockFacets = const FilterFacets(
    categories: [
      CategoryFacetItem(id: 1, name: 'أزياء', docCount: 10),
      CategoryFacetItem(id: 2, name: 'أحذية', docCount: 5),
    ],
    brands: [
      BrandFacetItem(id: 7, name: 'رونق', docCount: 8),
      BrandFacetItem(id: 8, name: 'زارا', docCount: 4),
    ],
    priceRange: PriceRangeFacet(min: 10.0, max: 500.0),
    discountsCount: 6,
    inStockCount: 12,
  );

  List<HomeProductItem> sampleItems = [
    const HomeProductItem(
      id: 'p1',
      title: 'Product 1',
      imageUrl: 'https://example.com/p1.png',
      price: 150.0,
      isFlashSale: true,
      discountPercent: 20,
    ),
    const HomeProductItem(
      id: 'p2',
      title: 'Product 2',
      imageUrl: 'https://example.com/p2.png',
      price: 250.0,
      isFlashSale: true,
      discountPercent: 15,
    ),
  ];

  @override
  Future<ProductsEnvelopeResult> getProductsWithFacets({
    int page = 1,
    int limit = 10,
    ListingSort sort = ListingSort.newest,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    List<int>? brandIds,
    Map<int, List<int>>? attributes,
    bool? inStock,
    double? minDiscount,
    double? maxDiscount,
    bool skipFacets = false,
    String? search,
    bool? isFeatured,
    bool? isFlashSale,
    String? categoryFacetsMode,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    recordedCalls.add(
      RecordedFacetsCall(
        page: page,
        limit: limit,
        sort: sort,
        minPrice: minPrice,
        maxPrice: maxPrice,
        categoryId: categoryId,
        brandIds: brandIds,
        attributes: attributes,
        inStock: inStock,
        minDiscount: minDiscount,
        maxDiscount: maxDiscount,
        skipFacets: skipFacets,
        search: search,
        isFeatured: isFeatured,
        isFlashSale: isFlashSale,
      ),
    );

    return ProductsEnvelopeResult(
      items: sampleItems,
      facets: skipFacets ? null : mockFacets,
      pagination: const PaginationMeta(
        currentPage: 1,
        lastPage: 3,
        perPage: 10,
        total: 25,
      ),
    );
  }

  @override
  Future<List<HomeProductItem>> getProducts({
    int seed = 1,
    int limit = 10,
    ListingSort sort = ListingSort.newest,
    double? minPrice,
    double? maxPrice,
    String? categoryId,
    String? search,
    bool? isFeatured,
    bool? isFlashSale,
    CancelToken? cancelToken,
  }) async => sampleItems;

  @override
  Future<HomeProductItem?> getProductById(String id) async => sampleItems
      .firstWhere((p) => p.id == id, orElse: () => sampleItems.first);

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  }) async => [];

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {}

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async => sampleItems;

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => [];

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => [];

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => [];

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) async => const PaginatedCollectionsResult(
    items: [],
    meta: CollectionPaginationMeta(),
  );

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async => ProductCollectionDetailsResult(
    collection: ProductCollectionItem(id: 0, title: '', slug: slug),
    products: const [],
    productsMeta: const CollectionPaginationMeta(perPage: 12),
  );

  @override
  void invalidateCache({
    bool categories = true,
    bool brands = true,
    bool facets = true,
  }) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MockRolloutProductsRepository mockRepo;
  late ProviderContainer container;

  setUp(() {
    mockRepo = MockRolloutProductsRepository();
    container = ProviderContainer(
      overrides: [productsRepositoryProvider.overrideWithValue(mockRepo)],
    );
  });

  tearDown(() {
    container.dispose();
  });

  group('PHASE 04: Global Dynamic Product Filtering Rollout Integration', () {
    test('1. Category Context Preservation across apply and clear in ProductsListingNotifier', () async {
      final notifier = container.read(productsListingProvider.notifier);

      // Initialize with categoryId 15
      notifier.initFromArgs({
        'title': 'أزياء راقية',
        'categoryId': '15',
        'items': <HomeProductItem>[],
      });

      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 1);
      expect(mockRepo.recordedCalls.last.categoryId, '15');
      expect(mockRepo.recordedCalls.last.skipFacets, false);

      // Apply price and inStock filters
      notifier.setFilter(
        const AppFilterResult(
          priceRange: RangeValues(50, 300),
          inStockOnly: true,
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 2);
      final filterCall = mockRepo.recordedCalls.last;
      expect(
        filterCall.categoryId,
        '15',
        reason: 'Category context must be preserved',
      );
      expect(filterCall.minPrice, 50.0);
      expect(filterCall.maxPrice, 300.0);
      expect(filterCall.inStock, true);

      // Clear filters
      notifier.clearFilters();
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 3);
      final clearCall = mockRepo.recordedCalls.last;
      expect(
        clearCall.categoryId,
        '15',
        reason: 'Category context must NOT be cleared by clearFilters',
      );
      expect(clearCall.minPrice, null);
      expect(clearCall.maxPrice, null);
      expect(clearCall.inStock, null);
      expect(container.read(productsListingProvider).categoryId, '15');
      expect(container.read(productsListingProvider).activeFilterCount, 0);
    });

    test('2. Brand Context Preservation across apply and clear in ProductsListingNotifier', () async {
      final notifier = container.read(productsListingProvider.notifier);

      // Initialize with brandId 42
      notifier.initFromArgs({
        'title': 'رونق ديزاين',
        'brandId': 42,
        'items': <HomeProductItem>[],
      });

      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 1);
      expect(mockRepo.recordedCalls.last.brandIds, [42]);

      // Apply discount filter
      notifier.setFilter(
        const AppFilterResult(
          priceRange: RangeValues(0, 1000),
          discountOnly: true,
        ),
      );

      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 2);
      expect(mockRepo.recordedCalls.last.brandIds, [
        42,
      ], reason: 'Brand context must be preserved');
      expect(mockRepo.recordedCalls.last.minDiscount, 1.0);

      // Clear filters
      notifier.clearFilters();
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 3);
      expect(mockRepo.recordedCalls.last.brandIds, [
        42,
      ], reason: 'Brand context must remain intact');
      expect(mockRepo.recordedCalls.last.minDiscount, null);
      expect(container.read(productsListingProvider).brandId, 42);
    });

    test('3. Search Query Context Preservation across apply and clear in ProductSearchNotifier', () async {
      final searchNotifier = container.read(productSearchProvider.notifier);

      // Submit search query 'عطور فاخرة'
      searchNotifier.submitSearch('عطور فاخرة');
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 1);
      expect(mockRepo.recordedCalls.last.search, 'عطور فاخرة');
      expect(mockRepo.recordedCalls.last.skipFacets, false);

      final searchState = container.read(productSearchProvider);
      expect(searchState.query, 'عطور فاخرة');
      expect(
        searchState.facets,
        isNotNull,
        reason: 'Facets must be populated from search response',
      );
      expect(searchState.facets!.categories.length, 2);

      // Apply filter on search results (inStock: true)
      searchNotifier.setFilter(
        const AppFilterResult(
          priceRange: RangeValues(0, 1000),
          inStockOnly: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 2);
      final searchFilterCall = mockRepo.recordedCalls.last;
      expect(
        searchFilterCall.search,
        'عطور فاخرة',
        reason: 'Search query must be preserved when filter applied',
      );
      expect(searchFilterCall.inStock, true);

      // Clear filters on search results
      searchNotifier.clearFilters();
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 3);
      final searchClearCall = mockRepo.recordedCalls.last;
      expect(
        searchClearCall.search,
        'عطور فاخرة',
        reason: 'Search query must NOT be erased by clearFilters',
      );
      expect(searchClearCall.inStock, null);
      expect(container.read(productSearchProvider).query, 'عطور فاخرة');
      expect(container.read(productSearchProvider).activeFilters, 0);
    });

    test('4. Flash Sale Context Preservation across apply and clear in FlashSaleNotifier', () async {
      final flashSaleNotifier = container.read(flashSaleProvider.notifier);

      // Wait for initial microtask refresh
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(mockRepo.recordedCalls.length, 1);
      expect(mockRepo.recordedCalls.last.isFlashSale, true);
      expect(mockRepo.recordedCalls.last.skipFacets, false);

      final flashState = container.read(flashSaleProvider);
      expect(
        flashState.facets,
        isNotNull,
        reason: 'Facets must be populated for flash sale',
      );

      // Apply price filter to flash sale
      flashSaleNotifier.setFilter(
        const AppFilterResult(priceRange: RangeValues(100, 400)),
      );
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 2);
      final flashFilterCall = mockRepo.recordedCalls.last;
      expect(
        flashFilterCall.isFlashSale,
        true,
        reason: 'isFlashSale constraint must always be preserved',
      );
      expect(flashFilterCall.minPrice, 100.0);
      expect(flashFilterCall.maxPrice, 400.0);

      // Clear filters on flash sale
      flashSaleNotifier.clearFilters();
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.length, 3);
      final flashClearCall = mockRepo.recordedCalls.last;
      expect(
        flashClearCall.isFlashSale,
        true,
        reason: 'isFlashSale constraint must remain intact after clearFilters',
      );
      expect(flashClearCall.minPrice, null);
      expect(container.read(flashSaleProvider).activeFiltersCount, 0);
    });

    test('5. Strict State Isolation between ProductsListing, ProductSearch and FlashSale', () async {
      final listingNotifier = container.read(productsListingProvider.notifier);
      final searchNotifier = container.read(productSearchProvider.notifier);
      final flashSaleNotifier = container.read(flashSaleProvider.notifier);

      // Set filter on listing
      listingNotifier.setFilter(
        const AppFilterResult(
          priceRange: RangeValues(0, 1000),
          inStockOnly: true,
          selectedBrandIds: {7},
        ),
      );

      expect(container.read(productsListingProvider).activeFilterCount, 2);
      expect(
        container.read(productSearchProvider).activeFilters,
        0,
        reason: 'Listing filters must NOT leak to Search',
      );
      expect(
        container.read(flashSaleProvider).activeFiltersCount,
        0,
        reason: 'Listing filters must NOT leak to FlashSale',
      );

      // Set filter on search
      searchNotifier.setFilter(
        const AppFilterResult(
          priceRange: RangeValues(0, 1000),
          discountOnly: true,
        ),
      );

      expect(container.read(productSearchProvider).activeFilters, 1);
      expect(
        container.read(productsListingProvider).activeFilterCount,
        2,
        reason: 'Search filters must NOT alter Listing',
      );
      expect(
        container.read(flashSaleProvider).activeFiltersCount,
        0,
        reason: 'Search filters must NOT alter FlashSale',
      );

      // Set filter on flash sale
      flashSaleNotifier.setFilter(
        const AppFilterResult(priceRange: RangeValues(50, 100)),
      );

      expect(container.read(flashSaleProvider).activeFiltersCount, 1);
      expect(container.read(productsListingProvider).activeFilterCount, 2);
      expect(container.read(productSearchProvider).activeFilters, 1);
    });

    test('6. Facets Envelope & Pagination skipFacets behavior in ProductsListingNotifier', () async {
      final notifier = container.read(productsListingProvider.notifier);

      notifier.initFromArgs({
        'title': 'All Products',
        'items': <HomeProductItem>[],
      });
      await Future<void>.delayed(Duration.zero);

      expect(mockRepo.recordedCalls.last.page, 1);
      expect(mockRepo.recordedCalls.last.skipFacets, false);
      expect(container.read(productsListingProvider).facets, isNotNull);

      // Load more (Page 2)
      await notifier.loadMore();

      expect(mockRepo.recordedCalls.last.page, 2);
      expect(
        mockRepo.recordedCalls.last.skipFacets,
        true,
        reason: 'Pagination queries MUST request skip_facets=true to optimize performance',
      );
      expect(
        container.read(productsListingProvider).facets,
        isNotNull,
        reason: 'Facets from page 1 must remain intact in state on subsequent pages',
      );
    });
  });
}
