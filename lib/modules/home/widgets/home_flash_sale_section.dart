import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/modules/checkout/widgets/product_horizontal_list.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/flash_sale_header.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

class HomeFlashSaleSection extends ConsumerWidget {
  final double itemWidth;
  final double height;

  const HomeFlashSaleSection({
    super.key,
    this.itemWidth = 165,
    this.height = 318,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flashSale = ref.watch(homeContentProvider.select((s) => s.flashSale));
    final isLoading = ref.watch(
      homeContentProvider.select((s) => s.isSectionLoading(HomeSection.flashSale)),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    // إذا لم تكن هناك تخفيضات سريعة وليست قيد التحميل، يختفي القسم بالكامل
    if (flashSale.isEmpty && !isLoading) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HomeFlashSaleHeaderConsumer(),
        const SizedBox(height: 12),
        if (isLoading && flashSale.isEmpty)
          HomeProductHorizontalListSkeleton(
            itemWidth: itemWidth,
            height: height,
          )
        else
          ProductHorizontalList(
            items: flashSale,
            itemWidth: itemWidth,
            height: height,
            onTap: notifier.openProduct,
          ),
      ],
    );
  }
}

/// ودجت معزولة لاستهلاك عنوان التخفيضات السريعة
class _HomeFlashSaleHeaderConsumer extends ConsumerWidget {
  const _HomeFlashSaleHeaderConsumer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasItems = ref.watch(
      homeContentProvider.select((s) => s.flashSale.isNotEmpty),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    return FlashSaleHeader(
      onSeeAll: hasItems ? notifier.openFlashSaleScreen : null,
    );
  }
}
