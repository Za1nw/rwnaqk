import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

/// عنصر تصنيف في فاسيتس الفلترة الديناميكية
@immutable
class CategoryFacetItem {
  const CategoryFacetItem({
    required this.id,
    required this.name,
    this.slug = '',
    this.parentId,
    this.docCount = 0,
    this.hasChildren,
  });

  final int id;
  final String name;
  final String slug;
  final int? parentId;
  final int docCount;
  final bool? hasChildren;

  factory CategoryFacetItem.fromJson(Map<String, dynamic> json) {
    final rawHasChildren = json['has_children'];
    return CategoryFacetItem(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      parentId: json['parent_id'] != null ? _asInt(json['parent_id']) : null,
      docCount: _asInt(json['doc_count']),
      hasChildren: rawHasChildren == null
          ? null
          : (rawHasChildren == true || rawHasChildren == 1),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    if (parentId != null) 'parent_id': parentId,
    'doc_count': docCount,
    if (hasChildren != null) 'has_children': hasChildren,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CategoryFacetItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          slug == other.slug &&
          parentId == other.parentId &&
          docCount == other.docCount &&
          hasChildren == other.hasChildren;

  @override
  int get hashCode =>
      Object.hash(id, name, slug, parentId, docCount, hasChildren);
}

/// عنصر علامة تجارية (Brand) في فاسيتس الفلترة
@immutable
class BrandFacetItem {
  const BrandFacetItem({
    required this.id,
    required this.name,
    this.slug = '',
    this.docCount = 0,
    this.logoUrl,
  });

  final int id;
  final String name;
  final String slug;
  final int docCount;
  final String? logoUrl;

  factory BrandFacetItem.fromJson(Map<String, dynamic> json) {
    final rawLogo = json['logo'] ?? json['logo_url'] ?? json['feature_image'];
    final logo = rawLogo?.toString().trim();
    return BrandFacetItem(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      docCount: _asInt(json['doc_count']),
      logoUrl: (logo != null && logo.isNotEmpty) ? logo : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    'doc_count': docCount,
    if (logoUrl != null) 'logo': logoUrl,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BrandFacetItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          slug == other.slug &&
          docCount == other.docCount &&
          logoUrl == other.logoUrl;

  @override
  int get hashCode => Object.hash(id, name, slug, docCount, logoUrl);
}

/// قيمة سمة فردية (مثل مقاس XL أو لون أحمر)
@immutable
class AttributeFacetValue {
  const AttributeFacetValue({
    required this.id,
    required this.name,
    required this.value,
    this.colorCode,
    this.docCount = 0,
  });

  final int id;
  final String name;
  final String value;
  final String? colorCode;
  final int docCount;

  factory AttributeFacetValue.fromJson(Map<String, dynamic> json) {
    final rawColor = json['color_code']?.toString() ??
        (json['value'] != null && json['value'].toString().startsWith('#')
            ? json['value'].toString()
            : null);

    return AttributeFacetValue(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      value: (json['value'] ?? '').toString(),
      colorCode: rawColor,
      docCount: _asInt(json['doc_count']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'value': value,
    if (colorCode != null) 'color_code': colorCode,
    'doc_count': docCount,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttributeFacetValue &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          value == other.value &&
          colorCode == other.colorCode &&
          docCount == other.docCount;

  @override
  int get hashCode => Object.hash(id, name, value, colorCode, docCount);
}

/// مجموعة سمة (Dimension) مثل المقاس أو اللون
@immutable
class AttributeFacetGroup {
  const AttributeFacetGroup({
    required this.id,
    required this.name,
    required this.type,
    this.values = const [],
  });

  final int id;
  final String name;
  final String type;
  final List<AttributeFacetValue> values;

  bool get isColor => type.toLowerCase() == 'color';

  factory AttributeFacetGroup.fromJson(Map<String, dynamic> json) {
    final rawValues = json['values'];
    final list = rawValues is List
        ? rawValues
            .whereType<Map<String, dynamic>>()
            .map((v) => AttributeFacetValue.fromJson(v))
            .toList()
        : const <AttributeFacetValue>[];

    return AttributeFacetGroup(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      type: (json['type'] ?? 'select').toString(),
      values: list,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type,
    'values': values.map((v) => v.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttributeFacetGroup &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          type == other.type &&
          listEquals(values, other.values);

  @override
  int get hashCode => Object.hash(id, name, type, Object.hashAll(values));
}

/// نطاق السعر الأدنى والأعلى الفعلي
@immutable
class PriceRangeFacet {
  const PriceRangeFacet({
    required this.min,
    required this.max,
  });

  final double min;
  final double max;

  factory PriceRangeFacet.fromJson(Map<String, dynamic> json) {
    return PriceRangeFacet(
      min: _asDouble(json['min']),
      max: _asDouble(json['max']),
    );
  }

  Map<String, dynamic> toJson() => {
    'min': min,
    'max': max,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PriceRangeFacet &&
          runtimeType == other.runtimeType &&
          min == other.min &&
          max == other.max;

  @override
  int get hashCode => Object.hash(min, max);
}

/// كائن الفاسيتس الموحد الناتج من محرك الفلترة في Laravel
@immutable
class FilterFacets {
  const FilterFacets({
    this.categories = const [],
    this.brands = const [],
    this.attributes = const [],
    required this.priceRange,
    this.discountsCount = 0,
    this.inStockCount = 0,
  });

  final List<CategoryFacetItem> categories;
  final List<BrandFacetItem> brands;
  final List<AttributeFacetGroup> attributes;
  final PriceRangeFacet priceRange;
  final int discountsCount;
  final int inStockCount;

  factory FilterFacets.fromJson(Map<String, dynamic> json) {
    final rawCats = json['categories'];
    final cats = rawCats is List
        ? rawCats
            .whereType<Map<String, dynamic>>()
            .map((c) => CategoryFacetItem.fromJson(c))
            .toList()
        : const <CategoryFacetItem>[];

    final rawBrands = json['brands'];
    final brands = rawBrands is List
        ? rawBrands
            .whereType<Map<String, dynamic>>()
            .map((b) => BrandFacetItem.fromJson(b))
            .toList()
        : const <BrandFacetItem>[];

    final rawAttrs = json['attributes'];
    final attrs = rawAttrs is List
        ? rawAttrs
            .whereType<Map<String, dynamic>>()
            .map((a) => AttributeFacetGroup.fromJson(a))
            .toList()
        : const <AttributeFacetGroup>[];

    final rawPrice = json['price_range'] is Map<String, dynamic>
        ? json['price_range'] as Map<String, dynamic>
        : const <String, dynamic>{'min': 0.0, 'max': 0.0};

    return FilterFacets(
      categories: cats,
      brands: brands,
      attributes: attrs,
      priceRange: PriceRangeFacet.fromJson(rawPrice),
      discountsCount: _asInt(json['discounts_count']),
      inStockCount: _asInt(json['in_stock_count']),
    );
  }

  Map<String, dynamic> toJson() => {
    'categories': categories.map((c) => c.toJson()).toList(),
    'brands': brands.map((b) => b.toJson()).toList(),
    'attributes': attributes.map((a) => a.toJson()).toList(),
    'price_range': priceRange.toJson(),
    'discounts_count': discountsCount,
    'in_stock_count': inStockCount,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FilterFacets &&
          runtimeType == other.runtimeType &&
          listEquals(categories, other.categories) &&
          listEquals(brands, other.brands) &&
          listEquals(attributes, other.attributes) &&
          priceRange == other.priceRange &&
          discountsCount == other.discountsCount &&
          inStockCount == other.inStockCount;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(categories),
        Object.hashAll(brands),
        Object.hashAll(attributes),
        priceRange,
        discountsCount,
        inStockCount,
      );
}

/// بيانات الترقيم المرافقة لاستجابة المغلف
@immutable
class PaginationMeta {
  const PaginationMeta({
    this.currentPage = 1,
    this.lastPage = 1,
    this.perPage = 20,
    this.total = 0,
  });

  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    return PaginationMeta(
      currentPage: _asInt(json['current_page'], fallback: 1),
      lastPage: _asInt(json['last_page'], fallback: 1),
      perPage: _asInt(json['per_page'], fallback: 20),
      total: _asInt(json['total']),
    );
  }

  Map<String, dynamic> toJson() => {
    'current_page': currentPage,
    'last_page': lastPage,
    'per_page': perPage,
    'total': total,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaginationMeta &&
          runtimeType == other.runtimeType &&
          currentPage == other.currentPage &&
          lastPage == other.lastPage &&
          perPage == other.perPage &&
          total == other.total;

  @override
  int get hashCode => Object.hash(currentPage, lastPage, perPage, total);
}

/// نتيجة استجابة المغلف الموحدة (Target Filter Envelope) من API
@immutable
class ProductsEnvelopeResult {
  const ProductsEnvelopeResult({
    required this.items,
    this.facets,
    required this.pagination,
    this.appliedFilters = const {},
  });

  final List<HomeProductItem> items;
  final FilterFacets? facets;
  final PaginationMeta pagination;
  final Map<String, dynamic> appliedFilters;

  factory ProductsEnvelopeResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;

    final rawItems = data['items'] is List
        ? data['items'] as List
        : (data['data'] is List ? data['data'] as List : const []);

    final items = rawItems
        .whereType<Map<String, dynamic>>()
        .map((item) => HomeProductItem.fromJson(item))
        .toList();

    final rawFacets = data['facets'];
    final FilterFacets? facets = rawFacets is Map<String, dynamic>
        ? FilterFacets.fromJson(rawFacets)
        : null;

    final rawPagination = data['pagination'];
    final pagination = rawPagination is Map<String, dynamic>
        ? PaginationMeta.fromJson(rawPagination)
        : const PaginationMeta();

    final applied = data['applied_filters'] is Map<String, dynamic>
        ? data['applied_filters'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return ProductsEnvelopeResult(
      items: items,
      facets: facets,
      pagination: pagination,
      appliedFilters: applied,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductsEnvelopeResult &&
          runtimeType == other.runtimeType &&
          listEquals(items, other.items) &&
          facets == other.facets &&
          pagination == other.pagination;

  @override
  int get hashCode => Object.hash(
        Object.hashAll(items),
        facets,
        pagination,
      );
}

int _asInt(dynamic val, {int fallback = 0}) {
  if (val == null) return fallback;
  if (val is int) return val;
  if (val is num) return val.toInt();
  return int.tryParse(val.toString()) ?? fallback;
}

double _asDouble(dynamic val, {double fallback = 0.0}) {
  if (val == null) return fallback;
  if (val is double) return val;
  if (val is num) return val.toDouble();
  return double.tryParse(val.toString()) ?? fallback;
}
