import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';

class ListingSkeletonSliver extends StatelessWidget {
  const ListingSkeletonSliver({super.key});

  @override
  Widget build(BuildContext context) {
    Widget cardSkeleton() {
      return Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.border.withValues(alpha: 0.55)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.12,
              child: Container(color: context.muted),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 10,
                    width: 48,
                    decoration: BoxDecoration(
                      color: context.muted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 12,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: context.muted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 12,
                    width: 90,
                    decoration: BoxDecoration(
                      color: context.muted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 14,
                    width: 64,
                    decoration: BoxDecoration(
                      color: context.muted,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: cardSkeleton()),
                const SizedBox(width: 12),
                Expanded(child: cardSkeleton()),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: cardSkeleton()),
                const SizedBox(width: 12),
                Expanded(child: cardSkeleton()),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ListingEmptySliver extends StatelessWidget {
  final VoidCallback onRefresh;
  final bool hasActiveFilters;
  final VoidCallback? onClearFilters;

  const ListingEmptySliver({
    super.key,
    required this.onRefresh,
    this.hasActiveFilters = false,
    this.onClearFilters,
  });

  @override
  Widget build(BuildContext context) {
    final showClear = hasActiveFilters && onClearFilters != null;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          children: [
            AppEmptyState(
              title: showClear
                  ? 'لا توجد منتجات مطابقة للفلاتر'
                  : Tk.listingEmptyTitle.tr,
              subtitle: showClear
                  ? 'جرّب تعديل خيارات التصفية أو مسح الفلاتر الحالية.'
                  : Tk.listingEmptySubtitle.tr,
              icon: showClear
                  ? Icons.filter_alt_off_outlined
                  : Icons.inventory_2_outlined,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: showClear ? onClearFilters : onRefresh,
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: context.primary,
                  foregroundColor: context.primaryForeground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  showClear ? 'مسح الفلاتر' : Tk.commonRefresh.tr,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ListingErrorSliver extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ListingErrorSliver({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: AppErrorState(
        title: message,
        subtitle: Tk.commonPleaseTryAgain.tr,
        buttonText: Tk.commonRetry.tr,
        onRetry: onRetry,
        expanded: false,
      ),
    );
  }
}
