import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/utils/app_image_url_utils.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(envString: 'API_BASE_URL=https://app.rwnqk.com');
  });

  group('AppImageUrlUtils.resolveImageUrl', () {
    test('strips stale :8000 port from 127.0.0.1 URLs', () {
      final result = AppImageUrlUtils.resolveImageUrl(
        'http://127.0.0.1:8000/storage/media/367/sample.webp',
      );
      expect(
        result,
        'https://app.rwnqk.com/storage/media/367/sample.webp',
      );
    });

    test('strips stale :8000 port from matching API host URLs', () {
      final result = AppImageUrlUtils.resolveImageUrl(
        'https://app.rwnqk.com:8000/storage/media/27/banner.png',
      );
      expect(
        result,
        'https://app.rwnqk.com/storage/media/27/banner.png',
      );
    });

    test('resolves relative storage paths against API_BASE_URL', () {
      final result = AppImageUrlUtils.resolveImageUrl(
        '/storage/media/27/banner.png',
      );
      expect(
        result,
        'https://app.rwnqk.com/storage/media/27/banner.png',
      );
    });

    test('preserves external third-party URLs unchanged', () {
      const external = 'https://dummyimage.com/600x300/cfcfcf/000000.png';
      expect(AppImageUrlUtils.resolveImageUrl(external), external);
    });
  });
}
