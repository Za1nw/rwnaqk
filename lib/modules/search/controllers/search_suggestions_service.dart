import 'package:dio/dio.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/network/api_client.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/catalog_endpoints.dart';

/// مصدر بيانات اقتراحات البحث الديناميكية من الخادم.
abstract class ISearchSuggestionsDataSource {
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  });
}

/// تطبيق مصدر اقتراحات البحث المتصل بنقطة `/api/v1/products/suggestions`.
class ApiSearchSuggestionsDataSource implements ISearchSuggestionsDataSource {
  ApiSearchSuggestionsDataSource({required ApiClient apiClient})
      : _api = apiClient;

  final ApiClient _api;

  @override
  Future<List<String>> fetchSuggestions({
    String? query,
    int limit = 10,
    CancelToken? cancelToken,
  }) async {
    if (AppEnv.enableMockData) {
      return const [];
    }

    try {
      final q = query?.trim();
      final response = await _api.get<dynamic>(
        CatalogEndpoints.productSuggestions,
        queryParameters: <String, dynamic>{
          'limit': limit,
          if (q != null && q.isNotEmpty) 'q': q,
        },
        cancelToken: cancelToken,
      );

      final raw = response.data;
      if (raw is Map<String, dynamic> && raw['data'] is List) {
        return (raw['data'] as List)
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }
      return const [];
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      return const [];
    } catch (_) {
      return const [];
    }
  }
}
