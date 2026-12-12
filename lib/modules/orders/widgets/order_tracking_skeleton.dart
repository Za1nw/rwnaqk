import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_section_card.dart';

class OrderTrackingSkeleton extends StatefulWidget {
  const OrderTrackingSkeleton({super.key});

  @override
  State<OrderTrackingSkeleton> createState() => _OrderTrackingSkeletonState();
}

class _OrderTrackingSkeletonState extends State<OrderTrackingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = isDark
            ? 0.06 + (_controller.value * 0.08)
            : 0.05 + (_controller.value * 0.07);
        final boneColor = (isDark ? Colors.white : BrandColors.burgundy)
            .withValues(alpha: alpha);

        return Column(
          children: [
            // Horizontal progress skeleton
            OrderDetailsSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(width: 130, height: 15, color: boneColor),
                      _Bone(
                        width: 72,
                        height: 22,
                        radius: 10,
                        color: boneColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(
                      4,
                      (_) => Column(
                        children: [
                          _Bone(
                            width: 34,
                            height: 34,
                            radius: 17,
                            color: boneColor,
                          ),
                          const SizedBox(height: 6),
                          _Bone(width: 52, height: 11, color: boneColor),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Logistic / status card skeleton
            OrderDetailsSectionCard(
              child: Row(
                children: [
                  _Bone(width: 42, height: 42, radius: 21, color: boneColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bone(width: 150, height: 15, color: boneColor),
                        const SizedBox(height: 6),
                        _Bone(width: 110, height: 12, color: boneColor),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Summary card skeleton
            OrderDetailsSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(width: 110, height: 17, color: boneColor),
                      _Bone(
                        width: 76,
                        height: 24,
                        radius: 12,
                        color: boneColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _Bone(width: 86, height: 14, color: boneColor),
                      const SizedBox(width: 10),
                      _Bone(width: 68, height: 14, color: boneColor),
                      const Spacer(),
                      _Bone(width: 80, height: 17, color: boneColor),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _Bone(width: double.infinity, height: 13, color: boneColor),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Timeline skeleton
            OrderDetailsSectionCard(
              child: Column(
                children: List.generate(
                  4,
                  (i) => Padding(
                    padding: EdgeInsets.only(bottom: i == 3 ? 0 : 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bone(
                          width: 26,
                          height: 26,
                          radius: 13,
                          color: boneColor,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Bone(width: 120, height: 14, color: boneColor),
                              const SizedBox(height: 6),
                              _Bone(
                                width: double.infinity,
                                height: 12,
                                color: boneColor,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Bone extends StatelessWidget {
  final double width;
  final double height;
  final double radius;
  final Color color;

  const _Bone({
    required this.width,
    required this.height,
    this.radius = 6,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
