import 'dart:async';

import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/utils/app_filter_utils.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository.dart';
import 'package:rwnaqk_frontend/modules/catalog/widgets/app_filter_sheet.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

class RecordingCategoriesRepository implements IProductsRepository {
  final List<String?> categoryRequests = [];
  bool shouldFailForParent20 = false;
  Completer<List<HomeCategoryItem>>? customCompleter;

  final Map<String, List<HomeCategoryItem>> _tree = {
    'null': const [
      HomeCategoryItem(
        id: '10',
        name: 'أزياء',
        count: 25,
        imageUrls: [],
        parentId: null,
        hasChildren: true,
      ),
      HomeCategoryItem(
        id: '20',
        name: 'إلكترونيات',
        count: 10,
        imageUrls: [],
        parentId: null,
        hasChildren: true,
      ),
    ],
    '10': const [
      HomeCategoryItem(
        id: '101',
        name: 'أزياء نسائية',
        count: 15,
        imageUrls: [],
        parentId: '10',
        hasChildren: true,
      ),
      HomeCategoryItem(
        id: '102',
        name: 'أزياء رجالية',
        count: 10,
        imageUrls: [],
        parentId: '10',
        hasChildren: false,
      ),
    ],
    '101': const [
      HomeCategoryItem(
        id: '1011',
        name: 'فساتين',
        count: 8,
        imageUrls: [],
        parentId: '101',
        hasChildren: false,
      ),
    ],
    '20': const [
      HomeCategoryItem(
        id: '201',
        name: 'هواتف',
        count: 6,
        imageUrls: [],
        parentId: '20',
        hasChildren: false,
      ),
    ],
  };

  @override
  Future<List<HomeCategoryItem>> getCategories({
    String? parentId,
    bool? isFeatured,
    bool? isTop,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async {
    categoryRequests.add(parentId);
    if (customCompleter != null) {
      return customCompleter!.future;
    }
    if (shouldFailForParent20 && parentId == '20') {
      throw Exception('Network error');
    }
    return _tree[parentId ?? 'null'] ?? const [];
  }

  @override
  Future<HomeProductItem?> getProductById(String id) async => null;

  @override
  Future<List<ProductReview>> getProductReviews(
    String productId, {
    dynamic rawReviews,
  }) async => const [];

  @override
  Future<void> addProductReview({
    required String productId,
    required double rating,
    required String comment,
  }) async {}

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
  }) async => const [];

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
  }) async =>
      const ProductsEnvelopeResult(items: [], pagination: PaginationMeta());

  @override
  Future<List<HomeProductItem>> searchProducts(
    String query, {
    CancelToken? cancelToken,
  }) async => const [];

  @override
  Future<List<HomeCategoryItem>> getCategoryAncestors(
    String categoryId, {
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => const [];

  @override
  Future<List<BrandFacetItem>> getBrands({
    String? search,
    bool forceRefresh = false,
    CancelToken? cancelToken,
  }) async => const [];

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

  const sampleFacets = FilterFacets(
    categories: [
      CategoryFacetItem(id: 10, name: 'أزياء', docCount: 25),
      CategoryFacetItem(id: 20, name: 'إلكترونيات', docCount: 10),
    ],
    brands: [
      BrandFacetItem(id: 30, name: 'رونق', docCount: 12),
      BrandFacetItem(id: 31, name: 'زارا', docCount: 8),
    ],
    priceRange: PriceRangeFacet(min: 10, max: 500),
    discountsCount: 4,
    inStockCount: 15,
  );

  Widget buildApp(
    RecordingCategoriesRepository repo, {
    void Function(AppFilterResult?)? onResult,
  }) {
    AppTranslations.setLocale(const Locale('ar', 'YE'));
    return MaterialApp(
      locale: const Locale('ar', 'YE'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                final res = await showModalBottomSheet<AppFilterResult>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AppFilterSheet(
                    facets: sampleFacets,
                    onLoadCategories: (parentId) =>
                        AppFilterUtils.loadCategoryLevel(
                          repo,
                          parentId,
                          facetCounts: sampleFacets.categories,
                        ),
                  ),
                );
                onResult?.call(res);
              },
              child: const Text('Open Filter'),
            ),
          ),
        ),
      ),
    );
  }

  group('PHASE 04.2: True On-Demand Category Loading & Cache Tests', () {
    testWidgets(
      'Requests ONLY roots on open, direct children on drill-down, and caches Back/re-entry with 0 extra calls',
      (tester) async {
        final repo = RecordingCategoriesRepository();
        await tester.pumpWidget(buildApp(repo));

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        // 1. Opening sheet calls getCategories(parentId: 'null') ONLY once
        expect(repo.categoryRequests, ['null']);
        expect(find.text('أزياء (25)'), findsOneWidget);
        expect(find.text('إلكترونيات (10)'), findsOneWidget);
        expect(find.text('أزياء نسائية (15)'), findsNothing);

        // 2. Drill into 'أزياء' (id: 10) -> requests ONLY parentId: '10'
        await tester.tap(find.text('أزياء (25)'));
        await tester.pumpAndSettle();
        expect(repo.categoryRequests, ['null', '10']);
        expect(find.text('أزياء نسائية (15)'), findsOneWidget);
        expect(find.text('أزياء رجالية (10)'), findsOneWidget);

        // 3. Go Back -> served from cache, 0 extra requests!
        await tester.tap(find.text('رجوع'));
        await tester.pumpAndSettle();
        expect(repo.categoryRequests, ['null', '10']);
        expect(find.text('أزياء (25)'), findsOneWidget);

        // 4. Re-enter 'أزياء' -> served from cache, 0 extra requests!
        await tester.tap(find.text('أزياء (25)'));
        await tester.pumpAndSettle();
        expect(repo.categoryRequests, ['null', '10']);
        expect(find.text('أزياء نسائية (15)'), findsOneWidget);

        // 5. Drill deeper into 'أزياء نسائية' (id: 101) -> requests '101'
        await tester.tap(find.text('أزياء نسائية (15)'));
        await tester.pumpAndSettle();
        expect(repo.categoryRequests, ['null', '10', '101']);
        expect(find.text('فساتين (8)'), findsOneWidget);
      },
    );

    testWidgets(
      'Failed child fetch shows Retry and NEVER turns parent category into a leaf',
      (tester) async {
        final repo = RecordingCategoriesRepository()
          ..shouldFailForParent20 = true;
        await tester.pumpWidget(buildApp(repo));

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();

        // Drill into 'إلكترونيات' (id: 20) which fails
        await tester.tap(find.text('إلكترونيات (10)'));
        await tester.pumpAndSettle();

        expect(repo.categoryRequests, ['null', '20']);
        expect(find.text('تعذر تحميل التصنيفات'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);

        // Go back -> 'إلكترونيات' MUST still have its drill-down chevron (not turned into a leaf)
        await tester.tap(find.text('رجوع'));
        await tester.pumpAndSettle();

        // Fix network and tap 'إلكترونيات' again -> retries and loads 'هواتف'
        repo.shouldFailForParent20 = false;
        await tester.tap(find.text('إلكترونيات (10)'));
        await tester.pumpAndSettle();

        expect(repo.categoryRequests, ['null', '20', '20']);
        expect(find.text('هواتف (6)'), findsOneWidget);
      },
    );

    testWidgets(
      'Selecting checkbox selects category WITHOUT triggering child API request',
      (tester) async {
        final repo = RecordingCategoriesRepository();
        AppFilterResult? applied;
        await tester.pumpWidget(buildApp(repo, onResult: (r) => applied = r));

        await tester.tap(find.text('Open Filter'));
        await tester.pumpAndSettle();
        expect(repo.categoryRequests, ['null']);

        // Tap checkbox of 'أزياء'
        final row = find
            .ancestor(of: find.text('أزياء (25)'), matching: find.byType(Row))
            .first;
        final checkbox = find.descendant(
          of: row,
          matching: find.byIcon(Icons.check_box_outline_blank_rounded),
        );
        await tester.tap(checkbox);
        await tester.pumpAndSettle();

        // Still ONLY 'null' was requested (no drill-down request)
        expect(repo.categoryRequests, ['null']);

        await tester.tap(find.widgetWithText(ElevatedButton, 'تطبيق'));
        await tester.pumpAndSettle();
        expect(applied?.selectedCategories, contains(10));
      },
    );
  });
}
