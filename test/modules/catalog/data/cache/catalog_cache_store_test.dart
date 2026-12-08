import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/controllers/products_listing_service.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/cache/catalog_cache_store.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository_impl.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';

import '../../../../helpers/passing_app_check_service.dart';

class _RecordingRequest {
  _RecordingRequest({
    required this.path,
    required this.queryParameters,
    required this.headers,
  });

  final String path;
  final Map<String, dynamic> queryParameters;
  final Map<String, dynamic> headers;
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._responder);

  final Future<ResponseBody> Function(RequestOptions options) _responder;
  final List<_RecordingRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _RecordingRequest(
        path: options.path,
        queryParameters: Map<String, dynamic>.from(options.queryParameters),
        headers: Map<String, dynamic>.from(options.headers),
      ),
    );
    return _responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: const {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    dotenv.loadFromString(
      envString: 'ENABLE_MOCK_DATA=false\nAPP_ENV=production\nAPI_BASE_URL=http://127.0.0.1:8000',
    );
  });

  group('CatalogCacheStore Unit & Concurrency Tests', () {
    test(
      'In-flight request coalescing merges concurrent calls into 1 loader call',
      () async {
        final cache = CatalogCacheStore();
        final completer = Completer<List<HomeCategoryItem>>();
        var loaderCalls = 0;

        Future<List<HomeCategoryItem>> load() => cache.getOrLoadCategories(
          key: CatalogCacheStore.categoryKey(parentId: 'null'),
          loader: () {
            loaderCalls++;
            return completer.future;
          },
        );

        final f1 = load();
        final f2 = load();
        final f3 = load();
        expect(loaderCalls, 1);

        completer.complete(const [
          HomeCategoryItem(
            id: '1',
            name: 'الرجال',
            count: 10,
            imageUrls: [],
            hasChildren: true,
          ),
        ]);

        final results = await Future.wait([f1, f2, f3]);
        expect(results[0].length, 1);
        expect(results[1].first.name, 'الرجال');
        expect(results[2].first.id, '1');
        expect(loaderCalls, 1);
      },
    );

    test('TTL expiry triggers refresh and failed forceRefresh preserves valid cache entry', () async {
      var now = DateTime(2026, 1, 1, 12, 0, 0);
      final cache = CatalogCacheStore(
        categoriesTtl: const Duration(minutes: 10),
        brandsTtl: const Duration(minutes: 15),
        envelopesTtl: const Duration(minutes: 2),
        maxEnvelopeEntries: 2,
        clock: () => now,
      );

      var envelopeCalls = 0;
      const sampleEnvelope = ProductsEnvelopeResult(
        items: [],
        pagination: PaginationMeta(total: 42),
        facets: FilterFacets(
          categories: [CategoryFacetItem(id: 1, name: 'الرجال', docCount: 42)],
          priceRange: PriceRangeFacet(min: 0, max: 500),
        ),
      );

      final key = CatalogCacheStore.envelopeKey(
        page: 1,
        limit: 10,
        sort: ListingSort.newest,
        skipFacets: false,
      );

      // Initial load
      final r1 = await cache.getOrLoadEnvelope(
        key: key,
        loader: () async {
          envelopeCalls++;
          return sampleEnvelope;
        },
      );
      expect(r1.pagination.total, 42);
      expect(envelopeCalls, 1);

      // Within 2 minutes -> served from cache (0 loader calls)
      now = now.add(const Duration(seconds: 90));
      final r2 = await cache.getOrLoadEnvelope(
        key: key,
        loader: () async {
          envelopeCalls++;
          return sampleEnvelope;
        },
      );
      expect(r2.pagination.total, 42);
      expect(envelopeCalls, 1);

      // forceRefresh fails -> existing valid cache MUST remain intact!
      await expectLater(
        cache.getOrLoadEnvelope(
          key: key,
          forceRefresh: true,
          loader: () async {
            envelopeCalls++;
            throw Exception('Temporary 503');
          },
        ),
        throwsException,
      );
      expect(envelopeCalls, 2);

      // Subsequent normal read STILL returns the valid cached entry!
      final r3 = await cache.getOrLoadEnvelope(
        key: key,
        loader: () async {
          envelopeCalls++;
          return sampleEnvelope;
        },
      );
      expect(r3.pagination.total, 42);
      expect(envelopeCalls, 2);

      // Past 2m TTL -> triggers fresh loader call
      now = now.add(const Duration(seconds: 31));
      final r4 = await cache.getOrLoadEnvelope(
        key: key,
        loader: () async {
          envelopeCalls++;
          return const ProductsEnvelopeResult(
            items: [],
            pagination: PaginationMeta(total: 99),
          );
        },
      );
      expect(r4.pagination.total, 99);
      expect(envelopeCalls, 3);
    });

    test('Envelope cache enforces LRU eviction bound and isolates contexts cleanly', () async {
      final cache = CatalogCacheStore(maxEnvelopeEntries: 2);
      final k1 = CatalogCacheStore.envelopeKey(
        page: 1,
        limit: 10,
        sort: ListingSort.newest,
        categoryId: '1',
        skipFacets: false,
      );
      final k2 = CatalogCacheStore.envelopeKey(
        page: 1,
        limit: 10,
        sort: ListingSort.newest,
        search: 'عطور',
        skipFacets: false,
      );
      final k3 = CatalogCacheStore.envelopeKey(
        page: 1,
        limit: 10,
        sort: ListingSort.newest,
        isFlashSale: true,
        skipFacets: false,
      );

      final loaderHits = <String, int>{k1: 0, k2: 0, k3: 0};

      Future<ProductsEnvelopeResult> loadKey(String key, int total) {
        return cache.getOrLoadEnvelope(
          key: key,
          loader: () async {
            loaderHits[key] = (loaderHits[key] ?? 0) + 1;
            return ProductsEnvelopeResult(
              items: const [],
              pagination: PaginationMeta(total: total),
            );
          },
        );
      }

      await loadKey(k1, 10);
      await loadKey(k2, 20);
      // Touch k1 so k2 becomes least-recently-used
      await loadKey(k1, 10);
      // Add k3 -> evicts k2, keeps k1
      await loadKey(k3, 30);

      // k1 MUST still hit cache
      await loadKey(k1, 10);
      expect(loaderHits[k1], 1);

      // k2 was evicted -> misses and reloads
      await loadKey(k2, 20);
      expect(loaderHits[k2], 2);
    });
  });

  group('ProductsRepositoryImpl End-to-End Caching & HTTP Efficiency Tests', () {
    test('Categories, Ancestors, Brands local search, and Facets Envelopes minimize HTTP traffic', () async {
      late bool failNextEnvelope;
      failNextEnvelope = false;

      final adapter = _FakeHttpClientAdapter((options) async {
        if (options.path.endsWith('/categories') ||
            options.path == '/api/v1/categories') {
          final parentId = options.queryParameters['parent_id']?.toString();
          if (parentId == '10') {
            return _jsonResponse({
              'status': 'success',
              'data': [
                {
                  'id': 101,
                  'name': 'أحذية رجالية',
                  'slug': 'mens-shoes',
                  'parent_id': 10,
                  'has_children': false,
                  'products_count': 6,
                },
              ],
            });
          }
          return _jsonResponse({
            'status': 'success',
            'data': [
              {
                'id': 10,
                'name': 'الرجال',
                'slug': 'men',
                'parent_id': null,
                'has_children': true,
                'products_count': 12,
              },
            ],
          });
        }

        if (options.path.contains('/ancestors')) {
          return _jsonResponse({
            'status': 'success',
            'data': [
              {
                'id': 10,
                'name': 'الرجال',
                'slug': 'men',
                'parent_id': null,
                'has_children': true,
                'products_count': 12,
              },
              {
                'id': 101,
                'name': 'أحذية رجالية',
                'slug': 'mens-shoes',
                'parent_id': 10,
                'has_children': false,
                'products_count': 6,
              },
            ],
          });
        }

        if (options.path.endsWith('/brands')) {
          return _jsonResponse({
            'status': 'success',
            'data': [
              {
                'id': 1,
                'name': 'Adidas',
                'slug': 'adidas',
                'products_count': 5,
              },
              {'id': 2, 'name': 'Zara', 'slug': 'zara', 'products_count': 8},
            ],
          });
        }

        if (failNextEnvelope) {
          return _jsonResponse({'message': 'Server Error'}, statusCode: 500);
        }

        return _jsonResponse({
          'status': 'success',
          'data': {
            'items': [],
            'facets': {
              'categories': [
                {
                  'id': 10,
                  'name': 'الرجال',
                  'parent_id': null,
                  'doc_count': 12,
                  'has_children': true,
                },
              ],
              'brands': [
                {'id': 1, 'name': 'Adidas', 'doc_count': 5},
              ],
              'attributes': [],
              'price_range': {'min': 10, 'max': 200},
              'discounts_count': 3,
              'in_stock_count': 9,
            },
            'pagination': {
              'current_page': 1,
              'last_page': 1,
              'per_page': 10,
              'total': 12,
            },
          },
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = adapter;
      final apiClient = ApiClient(
        dio: dio,
        appCheckService: PassingAppCheckService(),
      );
      final cache = CatalogCacheStore();
      final repo = ProductsRepositoryImpl(
        apiClient: apiClient,
        cacheStore: cache,
      );

      // 1. Root categories fetched once -> second call uses cache
      final roots1 = await repo.getCategories(parentId: 'null');
      final roots2 = await repo.getCategories(parentId: 'null');
      expect(roots1.single.id, '10');
      expect(roots2.single.name, 'الرجال');

      // 2. Child level fetched once -> repeat / Back = 0 extra calls
      final kids1 = await repo.getCategories(parentId: '10');
      final kids2 = await repo.getCategories(parentId: '10');
      expect(kids1.single.id, '101');
      expect(kids2.single.id, '101');

      // 3. Ancestors cached per category ID
      final anc1 = await repo.getCategoryAncestors('101');
      final anc2 = await repo.getCategoryAncestors('101');
      expect(anc1.length, 2);
      expect(anc2.last.name, 'أحذية رجالية');

      // 4. Brands fetched once -> search filtered locally in Dart with 0 extra HTTP!
      final allBrands = await repo.getBrands();
      final filteredBrands = await repo.getBrands(search: 'zad');
      final zarBrands = await repo.getBrands(search: 'zar');
      expect(allBrands.length, 2);
      expect(filteredBrands, isEmpty);
      expect(zarBrands.single.name, 'Zara');

      // 5. Products envelope sends category_facets_mode & caches by normalized criteria
      final env1 = await repo.getProductsWithFacets(
        brandIds: [2, 1],
        categoryFacetsMode: 'roots',
      );
      // Same brands in reversed order -> hits same canonical cache key!
      final env2 = await repo.getProductsWithFacets(
        brandIds: [1, 2],
        categoryFacetsMode: 'roots',
      );
      expect(env1.facets?.categories.single.docCount, 12);
      expect(env2.pagination.total, 12);

      // Total HTTP requests at this point MUST be exactly 5 (1 roots, 1 child, 1 anc, 1 brands, 1 env)
      expect(adapter.requests.length, 5);
      expect(
        adapter.requests.last.queryParameters['category_facets_mode'],
        'roots',
      );

      // 6. forceRefresh bypasses client cache AND sends Cache-Control: no-cache
      failNextEnvelope = false;
      await repo.getProductsWithFacets(
        brandIds: [1, 2],
        categoryFacetsMode: 'roots',
        forceRefresh: true,
      );
      expect(adapter.requests.length, 6);
      expect(adapter.requests.last.headers['Cache-Control'], 'no-cache');

      // 7. Failed forceRefresh leaves valid cached envelope reusable
      failNextEnvelope = true;
      await expectLater(
        repo.getProductsWithFacets(
          brandIds: [1, 2],
          categoryFacetsMode: 'roots',
          forceRefresh: true,
        ),
        throwsA(anything),
      );
      final envAfterError = await repo.getProductsWithFacets(
        brandIds: [1, 2],
        categoryFacetsMode: 'roots',
      );
      expect(envAfterError.pagination.total, 12);
      expect(adapter.requests.length, 7);
    });
  });
}
