import 'package:rwnaqk_frontend/modules/catalog/data/models/product_review.dart';

/// هذا الملف مسؤول عن منطق البيانات الخاص بشاشة المراجعات.
class ReviewsService {
  /// تحليل قائمة المراجعات القادمة من الخادم عبر route arguments.
  List<ProductReview> resolveReviews(dynamic arg) {
    if (arg == null) return const <ProductReview>[];

    if (arg is List<ProductReview>) {
      return arg;
    }

    if (arg is Map && arg['reviews'] != null) {
      return resolveReviews(arg['reviews']);
    }

    if (arg is List && arg.isNotEmpty) {
      return arg
          .map((e) {
            if (e is ProductReview) return e;
            if (e is Map<String, dynamic>) return ProductReview.fromMap(e);
            if (e is Map) {
              return ProductReview.fromMap(Map<String, dynamic>.from(e));
            }
            return null;
          })
          .whereType<ProductReview>()
          .toList();
    }

    return const <ProductReview>[];
  }
}
