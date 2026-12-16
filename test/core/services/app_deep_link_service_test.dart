import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/services/deep_link/app_deep_link_service.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';

void main() {
  group('AppDeepLinkService.extractShareCodeFromUri', () {
    test('extracts valid 12-char mixed-case share_code from https://rwnqk.com/p/{share_code}', () {
      const shareCode = 'K7mP2xQ9aL4n';
      final uri = Uri.parse('https://rwnqk.com/p/$shareCode');

      expect(AppDeepLinkService.extractShareCodeFromUri(uri), shareCode);
    });

    test('extracts valid share_code from www.rwnqk.com and ignores query params', () {
      const shareCode = 'K7mP2xQ9aL4n';
      final uri = Uri.parse('https://www.rwnqk.com/p/$shareCode?utm_source=whatsapp');

      expect(AppDeepLinkService.extractShareCodeFromUri(uri), shareCode);
    });

    test('rejects non-https, unknown hosts, numeric-only codes, and wrong lengths', () {
      expect(
        AppDeepLinkService.extractShareCodeFromUri(
          Uri.parse('http://rwnqk.com/p/K7mP2xQ9aL4n'),
        ),
        isNull,
      );
      expect(
        AppDeepLinkService.extractShareCodeFromUri(
          Uri.parse('https://evil.example/p/K7mP2xQ9aL4n'),
        ),
        isNull,
      );
      expect(
        AppDeepLinkService.extractShareCodeFromUri(
          Uri.parse('https://rwnqk.com/p/123456789012'),
        ),
        isNull,
      );
      expect(
        AppDeepLinkService.extractShareCodeFromUri(
          Uri.parse('https://rwnqk.com/p/short'),
        ),
        isNull,
      );
      expect(
        AppDeepLinkService.extractShareCodeFromUri(
          Uri.parse('https://rwnqk.com/products/K7mP2xQ9aL4n'),
        ),
        isNull,
      );
      expect(AppDeepLinkService.extractShareCodeFromUri(null), isNull);
    });
  });

  group('HomeProductItem shareCode & shareUrl', () {
    test('parses share_code and share_url from product json', () {
      const shareCode = 'K7mP2xQ9aL4n';
      final item = HomeProductItem.fromJson({
        'id': 42,
        'share_code': shareCode,
        'share_url': 'https://rwnqk.com/p/$shareCode',
        'title': 'عطر الفخامة',
        'price': 150,
      });

      expect(item.id, '42');
      expect(item.shareCode, shareCode);
      expect(item.shareUrl, 'https://rwnqk.com/p/$shareCode');
    });
  });
}
