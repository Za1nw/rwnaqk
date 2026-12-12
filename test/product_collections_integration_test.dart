import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_collection_item.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/providers/fake_products_remote_data_source.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository_impl.dart';
import 'package:rwnaqk_frontend/modules/catalog/providers/collections_providers.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/collection_details_view.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/collections_list_view.dart';
import 'package:rwnaqk_frontend/modules/home/controllers/home_service.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_collections_section.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

class _StubDioAdapter implements HttpClientAdapter {
  _StubDioAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

class _MockCollectionsRepository extends FakeProductsRepository {
  Future<PaginatedCollectionsResult> Function({
    String? search,
    int page,
    int perPage,
  })?
  onGetCollections;

  Future<ProductCollectionDetailsResult> Function(
    String slug, {
    int page,
    int perPage,
  })?
  onGetCollectionDetails;

  @override
  Future<PaginatedCollectionsResult> getCollections({
    String? search,
    int page = 1,
    int perPage = 10,
    CancelToken? cancelToken,
  }) async {
    if (onGetCollections != null) {
      return onGetCollections!(search: search, page: page, perPage: perPage);
    }
    return const PaginatedCollectionsResult(
      items: [],
      meta: CollectionPaginationMeta(),
    );
  }

  @override
  Future<ProductCollectionDetailsResult> getCollectionDetails(
    String slug, {
    int page = 1,
    int perPage = 12,
    CancelToken? cancelToken,
  }) async {
    if (onGetCollectionDetails != null) {
      return onGetCollectionDetails!(slug, page: page, perPage: perPage);
    }
    return ProductCollectionDetailsResult(
      collection: ProductCollectionItem(id: 1, title: 'T', slug: slug),
      products: const [],
      productsMeta: const CollectionPaginationMeta(perPage: 12),
    );
  }
}

class _StaticHomeNotifier extends HomeContentNotifier {
  _StaticHomeNotifier(this._initial);

  final HomeContentState _initial;

  @override
  HomeContentState build() => _initial;

  @override
  Future<void> loadHomeData({bool isRefresh = false}) async {}
}

void main() {
  group('Models & Parsing', () {
    test('parses ProductCollectionItem with optional and empty image_url', () {
      final full = ProductCollectionItem.fromJson({
        'id': 1,
        'title': 'تشكيلة الشتاء',
        'slug': 'winter-collection',
        'promotional_text': 'خصم شتوي',
        'description': 'وصف التشكيلة',
        'image_url': 'https://example.com/img.webp',
        'products_count': 6,
        'starts_at': '2026-11-20T00:00:00Z',
        'ends_at': null,
      });

      expect(full.id, 1);
      expect(full.title, 'تشكيلة الشتاء');
      expect(full.slug, 'winter-collection');
      expect(full.promotionalText, 'خصم شتوي');
      expect(full.description, 'وصف التشكيلة');
      expect(full.imageUrl, 'https://example.com/img.webp');
      expect(full.productsCount, 6);
      expect(full.startsAt, isNotNull);
      expect(full.endsAt, isNull);

      final minimal = ProductCollectionItem.fromJson({
        'id': 2,
        'title': 'تشكيلة',
        'slug': 'col-2',
        'promotional_text': '',
        'image_url': '   ',
      });
      expect(minimal.promotionalText, isNull);
      expect(minimal.imageUrl, isNull);
      expect(minimal.productsCount, 0);

      final baseUri = Uri.parse(AppEnv.apiBaseUrl);
      final localhostUrl = ProductCollectionItem.fromJson({
        'id': 3,
        'title': 'تشكيلة محلية',
        'slug': 'local-col',
        'image_url': 'http://127.0.0.1:8000/storage/media/363/cover.webp',
      });
      expect(
        localhostUrl.imageUrl,
        '${baseUri.scheme}://${baseUri.host}${baseUri.hasPort ? ':${baseUri.port}' : ''}/storage/media/363/cover.webp',
      );

      final relativeUrl = ProductCollectionItem.fromJson({
        'id': 4,
        'title': 'تشكيلة نسبية',
        'slug': 'rel-col',
        'image_url': '/storage/media/364/cover.webp',
      });
      expect(
        relativeUrl.imageUrl,
        '${baseUri.scheme}://${baseUri.authority}/storage/media/364/cover.webp',
      );
    });

    test('parses PaginatedCollectionsResult, ProductCollectionDetailsResult, and HomeBootstrapPayload', () {
      final listResult = PaginatedCollectionsResult.fromJson({
        'data': [
          {'id': 1, 'title': 'A', 'slug': 'a', 'products_count': 3},
        ],
        'meta': {
          'current_page': 1,
          'last_page': 2,
          'per_page': 10,
          'total': 15,
        },
      });
      expect(listResult.items, hasLength(1));
      expect(listResult.meta.hasMore, isTrue);

      final detailsResult = ProductCollectionDetailsResult.fromJson({
        'data': {
          'collection': {
            'id': 1,
            'title': 'A',
            'slug': 'a',
            'products_count': 1,
          },
          'products': {
            'data': [
              {'id': 10, 'name': 'معطف', 'slug': 'coat', 'price': 100},
            ],
            'meta': {
              'current_page': 1,
              'last_page': 1,
              'per_page': 12,
              'total': 1,
            },
          },
        },
      });
      expect(detailsResult.collection.slug, 'a');
      expect(detailsResult.products, hasLength(1));
      expect(detailsResult.products.first.id, '10');
      expect(detailsResult.productsMeta.hasMore, isFalse);

      final bootstrap = HomeBootstrapPayload.fromJson({
        'collections': [
          {'id': 1, 'title': 'تشكيلة', 'slug': 'col', 'products_count': 4},
        ],
      });
      expect(bootstrap.collections, hasLength(1));
      expect(HomeBootstrapPayload.fromJson({}).collections, isEmpty);
    });
  });

  group('Repository (ProductsRepositoryImpl)', () {
    test('passes query params and rethrows API errors', () async {
      RequestOptions? captured;
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = _StubDioAdapter((options) async {
          captured = options;
          return ResponseBody.fromString(
            '{"data":[{"id":1,"title":"Winter","slug":"winter"}],"meta":{"current_page":2,"last_page":3,"per_page":10,"total":25}}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        });

      final repo = ProductsRepositoryImpl(apiClient: ApiClient(dio: dio));
      final res = await repo.getCollections(
        search: 'win',
        page: 2,
        perPage: 10,
      );

      expect(captured?.path, '/api/v1/collections');
      expect(captured?.queryParameters['search'], 'win');
      expect(captured?.queryParameters['page'], 2);
      expect(captured?.queryParameters['per_page'], 10);
      expect(res.items.first.slug, 'winter');

      // Error must be rethrown, not swallowed as empty list
      final errDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = _StubDioAdapter((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        });
      final errRepo = ProductsRepositoryImpl(apiClient: ApiClient(dio: errDio));
      expect(
        () => errRepo.getCollectionDetails('winter'),
        throwsA(isA<NetworkException>()),
      );
    });
  });

  group('Riverpod Providers', () {
    test('CollectionsListNotifier paginates, prevents duplicate page requests, and preserves items on loadMore error', () async {
      final repo = _MockCollectionsRepository();
      var page2Calls = 0;

      repo.onGetCollections = ({search, page = 1, perPage = 10}) async {
        if (page == 1) {
          return const PaginatedCollectionsResult(
            items: [ProductCollectionItem(id: 1, title: 'C1', slug: 'c1')],
            meta: CollectionPaginationMeta(
              currentPage: 1,
              lastPage: 2,
              perPage: 10,
              total: 2,
            ),
          );
        }
        page2Calls++;
        if (page2Calls == 1) {
          throw Exception('Network error on page 2');
        }
        return const PaginatedCollectionsResult(
          items: [ProductCollectionItem(id: 2, title: 'C2', slug: 'c2')],
          meta: CollectionPaginationMeta(
            currentPage: 2,
            lastPage: 2,
            perPage: 10,
            total: 2,
          ),
        );
      };

      final container = ProviderContainer(
        overrides: [productsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      // Wait for microtask initial load
      container.read(collectionsListProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(container.read(collectionsListProvider).items, hasLength(1));
      expect(container.read(collectionsListProvider).hasMore, isTrue);

      // Load page 2 fails -> preserves page 1 item and records loadMoreError
      await container.read(collectionsListProvider.notifier).loadMore();
      final afterFail = container.read(collectionsListProvider);
      expect(afterFail.items, hasLength(1));
      expect(afterFail.loadMoreError, isNotNull);

      // Retry page 2 succeeds -> appends item 2
      await container.read(collectionsListProvider.notifier).loadMore();
      final afterRetry = container.read(collectionsListProvider);
      expect(afterRetry.items, hasLength(2));
      expect(afterRetry.loadMoreError, isNull);
    });

    test('CollectionDetailsNotifier preserves collection and products on loadMoreProducts failure', () async {
      final repo = _MockCollectionsRepository();
      repo.onGetCollectionDetails = (slug, {page = 1, perPage = 12}) async {
        if (page == 1) {
          return ProductCollectionDetailsResult(
            collection: ProductCollectionItem(
              id: 1,
              title: 'Winter',
              slug: slug,
            ),
            products: const [
              HomeProductItem(id: '10', title: 'P1', imageUrl: '', price: 50),
            ],
            productsMeta: const CollectionPaginationMeta(
              currentPage: 1,
              lastPage: 2,
              perPage: 12,
              total: 2,
            ),
          );
        }
        throw Exception('Page 2 failed');
      };

      final container = ProviderContainer(
        overrides: [productsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final sub = container.listen(
        collectionDetailsProvider('winter'),
        (_, _) {},
      );
      addTearDown(sub.close);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await container
          .read(collectionDetailsProvider('winter').notifier)
          .loadMoreProducts();

      final state = container.read(collectionDetailsProvider('winter'));
      expect(state.collection?.slug, 'winter');
      expect(state.products, hasLength(1));
      expect(state.loadMoreError, isNotNull);
    });
  });

  group('UI Widgets', () {
    testWidgets(
      'HomeCollectionsSection hides when empty and renders cards when populated',
      (tester) async {
        // Empty
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              homeContentProvider.overrideWith(
                () => _StaticHomeNotifier(
                  const HomeContentState(collections: []),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: HomeCollectionsSection()),
            ),
          ),
        );
        expect(find.byType(ListView), findsNothing);

        // Populated
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StaticHomeNotifier(
                  const HomeContentState(
                    collections: [
                      ProductCollectionItem(
                        id: 1,
                        title: 'تشكيلة الشتاء',
                        slug: 'winter',
                        promotionalText: 'خصم شتوي',
                        productsCount: 5,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: HomeCollectionsSection()),
            ),
          ),
        );
        expect(find.text('تشكيلة الشتاء'), findsOneWidget);
        expect(find.text('خصم شتوي'), findsOneWidget);
        expect(find.byIcon(Icons.auto_awesome_outlined), findsOneWidget);

        // With network image URL
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              homeContentProvider.overrideWith(
                () => _StaticHomeNotifier(
                  const HomeContentState(
                    collections: [
                      ProductCollectionItem(
                        id: 2,
                        title: 'تشكيلة بالصورة',
                        slug: 'with-image',
                        imageUrl: 'https://cdn.example.com/collection.webp',
                        productsCount: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(body: HomeCollectionsSection()),
            ),
          ),
        );
        expect(find.byType(AppNetworkImage), findsOneWidget);
      },
    );

    testWidgets('CollectionsListView renders empty state and error state', (
      tester,
    ) async {
      final emptyRepo = _MockCollectionsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [productsRepositoryProvider.overrideWithValue(emptyRepo)],
          child: const MaterialApp(home: CollectionsListView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppEmptyState), findsOneWidget);

      final errRepo = _MockCollectionsRepository()
        ..onGetCollections = ({search, page = 1, perPage = 10}) async {
          throw Exception('Network failed');
        };
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [productsRepositoryProvider.overrideWithValue(errRepo)],
          child: const MaterialApp(home: CollectionsListView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppErrorState), findsOneWidget);
    });

    testWidgets('CollectionDetailsView renders header and products', (
      tester,
    ) async {
      final repo = _MockCollectionsRepository()
        ..onGetCollectionDetails = (slug, {page = 1, perPage = 12}) async {
          return ProductCollectionDetailsResult(
            collection: ProductCollectionItem(
              id: 1,
              title: 'تشكيلة رمضان',
              slug: slug,
              promotionalText: 'عروض رمضان',
              productsCount: 1,
            ),
            products: const [
              HomeProductItem(
                id: '99',
                title: 'عطر فاخر',
                imageUrl: '',
                price: 250,
              ),
            ],
            productsMeta: const CollectionPaginationMeta(
              currentPage: 1,
              lastPage: 1,
              perPage: 12,
              total: 1,
            ),
          );
        };

      await tester.pumpWidget(
        ProviderScope(
          overrides: [productsRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: CollectionDetailsView(slug: 'ramadan'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تشكيلة رمضان'), findsWidgets);
      expect(find.text('عروض رمضان'), findsOneWidget);
      expect(find.text('عطر فاخر'), findsOneWidget);
    });

    testWidgets(
        'CollectionsListView and CollectionDetailsView render matching AppShimmer skeletons while loading and populated cards in Light & Dark',
        (tester) async {
      final completer = Completer<PaginatedCollectionsResult>();
      final loadingListRepo = _MockCollectionsRepository()
        ..onGetCollections = ({search, page = 1, perPage = 10}) =>
            completer.future;

      await tester.binding.setSurfaceSize(const Size(360, 780));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productsRepositoryProvider.overrideWithValue(loadingListRepo),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: CollectionsListView(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(AppShimmer), findsOneWidget);
      expect(find.byType(SkeletonBox), findsWidgets);
      expect(tester.takeException(), isNull);

      completer.complete(
        const PaginatedCollectionsResult(
          items: [
            ProductCollectionItem(
              id: 1,
              title: 'تشكيلة الشتاء الملكية',
              slug: 'winter-royal',
              promotionalText: 'إطلالات فاخرة',
              productsCount: 8,
            ),
            ProductCollectionItem(
              id: 2,
              title: 'عطور السهرة',
              slug: 'evening-perfumes',
              productsCount: 5,
            ),
            ProductCollectionItem(
              id: 3,
              title: 'إكسسوارات ذهبية',
              slug: 'gold-accessories',
              productsCount: 4,
            ),
          ],
          meta: CollectionPaginationMeta(total: 3),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('تشكيلة الشتاء الملكية'), findsOneWidget);
      expect(find.text('عطور السهرة'), findsOneWidget);
      expect(find.text('إكسسوارات ذهبية'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // CollectionDetailsView loading skeleton uses AppShimmer + HomeProductGridSkeleton
      final detailsCompleter = Completer<ProductCollectionDetailsResult>();
      final loadingDetailsRepo = _MockCollectionsRepository()
        ..onGetCollectionDetails = (slug, {page = 1, perPage = 12}) =>
            detailsCompleter.future;

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            productsRepositoryProvider.overrideWithValue(loadingDetailsRepo),
          ],
          child: MaterialApp(
            theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: CollectionDetailsView(slug: 'winter-royal'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(AppShimmer), findsWidgets);
      expect(find.byType(HomeProductGridSkeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });
  });
}
