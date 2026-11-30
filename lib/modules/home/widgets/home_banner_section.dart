import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_carousel.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_skeletons.dart';

class HomeBannerSection extends ConsumerWidget {
  const HomeBannerSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banners = ref.watch(
      homeContentProvider.select((s) => s.bannersFor(BannerPlacements.homeTop)),
    );
    final bannerIndex = ref.watch(
      homeContentProvider.select((s) => s.bannerIndex),
    );
    final isLoading = ref.watch(
      homeContentProvider.select((s) => s.isSectionLoading(HomeSection.banners)),
    );
    final notifier = ref.read(homeContentProvider.notifier);

    if (isLoading && banners.isEmpty) {
      return const HomeBannerSkeleton();
    }

    if (banners.isEmpty) {
      return const SizedBox.shrink();
    }

    final safeIndex = bannerIndex.clamp(0, banners.length - 1);

    return BannerCarousel(
      items: banners,
      index: safeIndex,
      onChanged: notifier.onBannerChanged,
    );
  }
}
