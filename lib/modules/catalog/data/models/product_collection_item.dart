import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// نموذج التشكيلة الموسمية والتسويقية المطابق لعقد Public API.
class ProductCollectionItem {
  final int id;
  final String title;
  final String slug;
  final String? promotionalText;
  final String? description;
  final String? imageUrl;
  final int productsCount;
  final DateTime? startsAt;
  final DateTime? endsAt;

  const ProductCollectionItem({
    required this.id,
    required this.title,
    required this.slug,
    this.promotionalText,
    this.description,
    this.imageUrl,
    this.productsCount = 0,
    this.startsAt,
    this.endsAt,
  });

  factory ProductCollectionItem.fromJson(Map<String, dynamic> json) {
    final resolvedImage = HomeBannerItem.resolveImageUrl(
      json['image_url']?.toString(),
    );
    final rawPromo = json['promotional_text']?.toString().trim();
    final rawDesc = json['description']?.toString().trim();

    return ProductCollectionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      promotionalText: (rawPromo != null && rawPromo.isNotEmpty)
          ? rawPromo
          : null,
      description: (rawDesc != null && rawDesc.isNotEmpty) ? rawDesc : null,
      imageUrl: resolvedImage.isNotEmpty ? resolvedImage : null,
      productsCount: (json['products_count'] as num?)?.toInt() ?? 0,
      startsAt: _parseDate(json['starts_at']),
      endsAt: _parseDate(json['ends_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    if (str.isEmpty) return null;
    return DateTime.tryParse(str);
  }
}

/// بيانات الترقيم الخادمي المستخرجة من `meta`.
class CollectionPaginationMeta {
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  const CollectionPaginationMeta({
    this.currentPage = 1,
    this.lastPage = 1,
    this.perPage = 10,
    this.total = 0,
  });

  bool get hasMore => currentPage < lastPage;

  factory CollectionPaginationMeta.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CollectionPaginationMeta();

    return CollectionPaginationMeta(
      currentPage: (json['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (json['last_page'] as num?)?.toInt() ?? 1,
      perPage: (json['per_page'] as num?)?.toInt() ?? 10,
      total: (json['total'] as num?)?.toInt() ?? 0,
    );
  }
}

/// نتيجة قائمة التشكيلات المرقمة من `GET /api/v1/collections`.
class PaginatedCollectionsResult {
  final List<ProductCollectionItem> items;
  final CollectionPaginationMeta meta;

  const PaginatedCollectionsResult({required this.items, required this.meta});

  factory PaginatedCollectionsResult.fromJson(Map<String, dynamic> json) {
    final rawList = json['data'] as List? ?? const [];
    final items = rawList
        .whereType<Map<String, dynamic>>()
        .map(ProductCollectionItem.fromJson)
        .toList();

    final metaMap = json['meta'] is Map<String, dynamic>
        ? json['meta'] as Map<String, dynamic>
        : null;

    return PaginatedCollectionsResult(
      items: items,
      meta: CollectionPaginationMeta.fromJson(metaMap),
    );
  }
}

/// نتيجة تفاصيل التشكيلة ومنتجاتها المرقمة من `GET /api/v1/collections/{slug}`.
class ProductCollectionDetailsResult {
  final ProductCollectionItem collection;
  final List<HomeProductItem> products;
  final CollectionPaginationMeta productsMeta;

  const ProductCollectionDetailsResult({
    required this.collection,
    required this.products,
    required this.productsMeta,
  });

  factory ProductCollectionDetailsResult.fromJson(Map<String, dynamic> json) {
    final dataMap = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;

    final collectionMap = dataMap['collection'] is Map<String, dynamic>
        ? dataMap['collection'] as Map<String, dynamic>
        : <String, dynamic>{};

    final productsBlock = dataMap['products'] is Map<String, dynamic>
        ? dataMap['products'] as Map<String, dynamic>
        : <String, dynamic>{};

    final rawProducts = productsBlock['data'] as List? ?? const [];
    final products = rawProducts
        .whereType<Map<String, dynamic>>()
        .map(HomeProductItem.fromJson)
        .toList();

    final metaMap = productsBlock['meta'] is Map<String, dynamic>
        ? productsBlock['meta'] as Map<String, dynamic>
        : null;

    return ProductCollectionDetailsResult(
      collection: ProductCollectionItem.fromJson(collectionMap),
      products: products,
      productsMeta: CollectionPaginationMeta.fromJson(metaMap),
    );
  }
}
