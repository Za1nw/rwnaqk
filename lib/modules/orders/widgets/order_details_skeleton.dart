import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_details_section_card.dart';

class OrderDetailsSkeleton extends StatefulWidget {
  const OrderDetailsSkeleton({super.key});

  @override
  State<OrderDetailsSkeleton> createState() => _OrderDetailsSkeletonState();
}

class _OrderDetailsSkeletonState extends State<OrderDetailsSkeleton>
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
            // Summary header skeleton
            OrderDetailsSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(width: 120, height: 18, color: boneColor),
                      _Bone(
                        width: 78,
                        height: 24,
                        radius: 12,
                        color: boneColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _Bone(width: 90, height: 14, color: boneColor),
                      const SizedBox(width: 12),
                      _Bone(width: 70, height: 14, color: boneColor),
                      const Spacer(),
                      _Bone(width: 82, height: 18, color: boneColor),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Items skeleton
            OrderDetailsSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Bone(width: 32, height: 32, radius: 9, color: boneColor),
                      const SizedBox(width: 10),
                      _Bone(width: 110, height: 16, color: boneColor),
                      const Spacer(),
                      _Bone(
                        width: 64,
                        height: 22,
                        radius: 12,
                        color: boneColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < 2; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Bone(
                          width: 68,
                          height: 74,
                          radius: 12,
                          color: boneColor,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Bone(
                                width: double.infinity,
                                height: 15,
                                color: boneColor,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  _Bone(
                                    width: 64,
                                    height: 20,
                                    radius: 8,
                                    color: boneColor,
                                  ),
                                  const SizedBox(width: 6),
                                  _Bone(
                                    width: 58,
                                    height: 20,
                                    radius: 8,
                                    color: boneColor,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _Bone(width: 130, height: 14, color: boneColor),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Delivery & payment info skeleton
            OrderDetailsSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Bone(width: 32, height: 32, radius: 9, color: boneColor),
                      const SizedBox(width: 10),
                      _Bone(width: 130, height: 16, color: boneColor),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Bone(width: double.infinity, height: 14, color: boneColor),
                  const SizedBox(height: 10),
                  _Bone(width: 210, height: 14, color: boneColor),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Totals skeleton
            OrderDetailsSectionCard(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(width: 90, height: 14, color: boneColor),
                      _Bone(width: 75, height: 14, color: boneColor),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(width: 80, height: 14, color: boneColor),
                      _Bone(width: 65, height: 14, color: boneColor),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Bone(
                    width: double.infinity,
                    height: 42,
                    radius: 12,
                    color: boneColor,
                  ),
                ],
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
