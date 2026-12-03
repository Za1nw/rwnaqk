import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/filter_facets_model.dart';

void main() {
  group('FilterFacets & ProductsEnvelopeResult Tests', () {
    test('parses full envelope JSON with categories, brands, attributes, price range', () {
      final json = {
        'success': true,
        'data': {
          'items': [
            {
              'id': '101',
              'name': 'فستان سهرة حرير',
              'image_url': 'https://example.com/p1.jpg',
              'price': 180.0,
              'discount_percent': 10,
              'is_featured': true,
            },
          ],
          'facets': {
            'categories': [
              {
                'id': 5,
                'name': 'فساتين',
                'slug': 'dresses',
                'parent_id': 1,
                'doc_count': 12,
              },
              {
                'id': 6,
                'name': 'عبايات',
                'slug': 'abayas',
                'parent_id': null,
                'doc_count': 0,
              },
            ],
            'brands': [
              {
                'id': 3,
                'name': 'رونق',
                'slug': 'rwnaq',
                'doc_count': 8,
              },
            ],
            'attributes': [
              {
                'id': 1,
                'name': 'اللون',
                'type': 'color',
                'values': [
                  {
                    'id': 10,
                    'name': 'أحمر',
                    'value': '#FF0000',
                    'doc_count': 4,
                  },
                  {
                    'id': 11,
                    'name': 'كحلي',
                    'value': '#000080',
                    'doc_count': 6,
                  },
                ],
              },
              {
                'id': 2,
                'name': 'المقاس',
                'type': 'select',
                'values': [
                  {
                    'id': 20,
                    'name': 'M',
                    'value': 'M',
                    'doc_count': 9,
                  },
                  {
                    'id': 21,
                    'name': 'L',
                    'value': 'L',
                    'doc_count': 3,
                  },
                ],
              },
            ],
            'price_range': {
              'min': 45.0,
              'max': 350.0,
            },
            'discounts_count': 7,
            'in_stock_count': 15,
          },
          'pagination': {
            'current_page': 1,
            'last_page': 3,
            'per_page': 10,
            'total': 28,
          },
          'applied_filters': {
            'category_id': 5,
          },
        },
      };

      final result = ProductsEnvelopeResult.fromJson(json);

      expect(result.items.length, 1);
      expect(result.items.first.id, '101');
      expect(result.items.first.title, 'فستان سهرة حرير');

      expect(result.facets, isNotNull);
      final facets = result.facets!;

      expect(facets.categories.length, 2);
      expect(facets.categories[0].id, 5);
      expect(facets.categories[0].name, 'فساتين');
      expect(facets.categories[0].slug, 'dresses');
      expect(facets.categories[0].parentId, 1);
      expect(facets.categories[0].docCount, 12);
      expect(facets.categories[1].docCount, 0);

      expect(facets.brands.length, 1);
      expect(facets.brands[0].id, 3);
      expect(facets.brands[0].name, 'رونق');
      expect(facets.brands[0].docCount, 8);

      expect(facets.attributes.length, 2);
      expect(facets.attributes[0].id, 1);
      expect(facets.attributes[0].name, 'اللون');
      expect(facets.attributes[0].isColor, isTrue);
      expect(facets.attributes[0].values.length, 2);
      expect(facets.attributes[0].values[0].colorCode, '#FF0000');
      expect(facets.attributes[0].values[0].docCount, 4);

      expect(facets.attributes[1].id, 2);
      expect(facets.attributes[1].name, 'المقاس');
      expect(facets.attributes[1].isColor, isFalse);

      expect(facets.priceRange.min, 45.0);
      expect(facets.priceRange.max, 350.0);
      expect(facets.discountsCount, 7);
      expect(facets.inStockCount, 15);

      expect(result.pagination.currentPage, 1);
      expect(result.pagination.lastPage, 3);
      expect(result.pagination.perPage, 10);
      expect(result.pagination.total, 28);

      expect(result.appliedFilters['category_id'], 5);
    });

    test('handles facets: null cleanly when skip_facets=true', () {
      final json = {
        'success': true,
        'data': {
          'items': [],
          'facets': null,
          'pagination': {
            'current_page': 2,
            'last_page': 2,
            'per_page': 10,
            'total': 15,
          },
        },
      };

      final result = ProductsEnvelopeResult.fromJson(json);

      expect(result.items, isEmpty);
      expect(result.facets, isNull);
      expect(result.pagination.currentPage, 2);
      expect(result.pagination.total, 15);
    });

    test('handles empty or malformed structures defensively without throwing', () {
      final json = <String, dynamic>{};

      final result = ProductsEnvelopeResult.fromJson(json);

      expect(result.items, isEmpty);
      expect(result.facets, isNull);
      expect(result.pagination.currentPage, 1);
      expect(result.pagination.lastPage, 1);
      expect(result.pagination.total, 0);
    });

    test('toJson and fromJson preserves data integrity', () {
      const facets = FilterFacets(
        categories: [
          CategoryFacetItem(id: 1, name: 'C1', slug: 'c1', docCount: 5),
        ],
        brands: [
          BrandFacetItem(id: 2, name: 'B1', slug: 'b1', docCount: 3),
        ],
        attributes: [
          AttributeFacetGroup(
            id: 3,
            name: 'Color',
            type: 'color',
            values: [
              AttributeFacetValue(
                id: 4,
                name: 'Red',
                value: '#FF0000',
                colorCode: '#FF0000',
                docCount: 2,
              ),
            ],
          ),
        ],
        priceRange: PriceRangeFacet(min: 10.0, max: 99.0),
        discountsCount: 2,
        inStockCount: 10,
      );

      final map = facets.toJson();
      final decoded = FilterFacets.fromJson(map);

      expect(decoded, equals(facets));
    });
  });
}
