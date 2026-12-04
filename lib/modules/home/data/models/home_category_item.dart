import 'package:rwnaqk_frontend/core/utils/app_image_url_utils.dart';

class HomeCategoryItem {
  final String id;
  final String name;
  final int count;
  final List<String> imageUrls;
  final String? parentId;
  final bool isFeatured;
  final bool isTop;
  final bool hasChildren;

  const HomeCategoryItem({
    required this.id,
    required this.name,
    required this.count,
    required this.imageUrls,
    this.parentId,
    this.isFeatured = false,
    this.isTop = false,
    this.hasChildren = false,
  });

  static String resolveImageUrl(String? raw) =>
      AppImageUrlUtils.resolveImageUrl(raw);

  factory HomeCategoryItem.fromJson(Map<String, dynamic> json) {
    final rawImages =
        json['image_urls'] ??
        json['images'] ??
        json['image'] ??
        json['feature_image'] ??
        json['image_url'];
    final parsedImages = <String>[];
    if (rawImages is List) {
      for (final item in rawImages) {
        final resolved = resolveImageUrl(item?.toString());
        if (resolved.isNotEmpty) {
          parsedImages.add(resolved);
        }
      }
    } else if (rawImages is String && rawImages.isNotEmpty) {
      final resolved = resolveImageUrl(rawImages);
      if (resolved.isNotEmpty) {
        parsedImages.add(resolved);
      }
    }

    return HomeCategoryItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? json['title']?.toString() ?? '',
      count:
          int.tryParse(
            json['count']?.toString() ??
                json['products_count']?.toString() ??
                '0',
          ) ??
          0,
      imageUrls: parsedImages,
      parentId: json['parent_id']?.toString(),
      isFeatured: json['is_featured'] == true,
      isTop: json['is_top'] == true,
      hasChildren: json['has_children'] == true || json['has_children'] == 1,
    );
  }
}
