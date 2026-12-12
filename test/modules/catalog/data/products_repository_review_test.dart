import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/repositories/products_repository_impl.dart';

void main() {
  group('ProductsRepositoryImpl.addProductReview', () {
    test('sends integer rating clamped to 1..5 to match Laravel StoreProductReviewRequest', () async {
      final capturedPayloads = <dynamic>[];
      final api = ApiClient(baseUrl: 'https://example.test');
      api.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            capturedPayloads.add(options.data);
            return handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 201,
                data: {'status': 'success'},
              ),
            );
          },
        ),
      );

      final repo = ProductsRepositoryImpl(apiClient: api);

      await repo.addProductReview(
        productId: '10',
        rating: 4.6,
        comment: 'Great product',
      );
      await repo.addProductReview(
        productId: '10',
        rating: 0.2,
        comment: 'Too low',
      );
      await repo.addProductReview(
        productId: '10',
        rating: 7.4,
        comment: 'Too high',
      );

      expect(capturedPayloads, hasLength(3));
      expect(capturedPayloads[0]['rating'], isA<int>());
      expect(capturedPayloads[0]['rating'], 5);
      expect(capturedPayloads[1]['rating'], isA<int>());
      expect(capturedPayloads[1]['rating'], 1);
      expect(capturedPayloads[2]['rating'], isA<int>());
      expect(capturedPayloads[2]['rating'], 5);
    });
  });
}
