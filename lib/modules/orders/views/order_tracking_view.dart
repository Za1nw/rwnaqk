import 'package:rwnaqk_frontend/modules/orders/widgets/order_receipt_action_card.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_receipt_upload_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/modules/support/controllers/support_contact_actions.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/utils/app_order_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/orders/controllers/orders_service.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_timeline.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_actions.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_header.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_horizontal_progress.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_skeleton.dart';
import 'package:rwnaqk_frontend/modules/orders/widgets/order_tracking_summary_card.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class OrderTrackingScreen extends ConsumerStatefulWidget {
  const OrderTrackingScreen({super.key});

  @override
  ConsumerState<OrderTrackingScreen> createState() =>
      _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends ConsumerState<OrderTrackingScreen> {
  bool _requestedDetails = false;
  bool _isLoadingDetails = false;
  String? _loadError;
  bool _isCancelling = false;

  OrderModel? _getOrderFromArgs(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    final orders = ref.watch(ordersProvider).orders;

    if (args is OrderModel) {
      final found = orders.where((item) => item.id == args.id).firstOrNull;
      return found ?? args;
    }
    if (args is String) {
      return orders.where((item) => item.id == args).firstOrNull;
    }
    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requestedDetails) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    final target = args is OrderModel
        ? args
        : (args is String
              ? ref
                    .read(ordersProvider)
                    .orders
                    .where((o) => o.id == args)
                    .firstOrNull
              : null);
    if (target != null) {
      _requestedDetails = true;
      if (target.details == null) {
        _isLoadingDetails = true;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _fetchOrderDetails(target);
        }
      });
    }
  }

  Future<void> _fetchOrderDetails(OrderModel target) async {
    if (!mounted) return;
    setState(() {
      _isLoadingDetails = true;
      _loadError = null;
    });
    final details = await ref
        .read(ordersProvider.notifier)
        .loadOrderDetails(target);
    if (!mounted) return;
    setState(() {
      _isLoadingDetails = false;
      if (details == null && target.details == null) {
        _loadError =
            ref.read(ordersProvider).errorMessage ??
            'تعذر تحميل بيانات تتبع الطلب، يرجى المحاولة مرة أخرى.';
      }
    });
  }

  Future<void> _handleCancelOrder(OrderModel order) async {
    if (_isCancelling) return;
    setState(() => _isCancelling = true);
    final ok = await ref
        .read(ordersProvider.notifier)
        .cancelOrder(order.apiOrderId);
    if (!mounted) return;
    setState(() => _isCancelling = false);

    if (ok) {
      AppToast.success('تم إلغاء الطلب بنجاح.', title: Tk.commonDone.tr);
    } else {
      final err =
          ref.read(ordersProvider).errorMessage ??
          'تعذر إلغاء الطلب في حالته الحالية.';
      AppToast.error(err, title: Tk.commonError.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _getOrderFromArgs(context);

    if (order == null) {
      return Scaffold(
        backgroundColor: context.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 56,
                    color: context.mutedForeground,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    Tk.ordersTrackingMissingTitle.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Tk.ordersTrackingMissingMessage.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.mutedForeground,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: 140,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: AppNav.back,
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: context.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        Tk.commonBack.tr,
                        style: TextStyle(
                          color: context.primaryForeground,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final details = order.details;
    final service = OrdersService();
    final steps = details != null
        ? service.buildTrackingSteps(order)
        : const <OrderStatusStep>[];

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPadding = w >= AppBreakpoints.large
                ? 28.0
                : (w >= AppBreakpoints.compact ? 22.0 : 18.0);
            final isWide = w >= 820;

            Widget buildLogisticCard() {
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: context.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: context.border.withValues(
                      alpha: context.isDark ? 0.35 : 0.45,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: context.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        AppOrderUtils.statusIcon(
                          order.status,
                          trackingStyle: true,
                        ),
                        color: context.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (order.details?.logisticName?.trim().isNotEmpty ??
                                    false)
                                ? 'شركة التوصيل: ${order.details!.logisticName!}'
                                : AppOrderUtils.statusLabel(order.status).tr,
                            style: TextStyle(
                              color: context.foreground,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          if (order.details?.logisticName?.trim().isNotEmpty ??
                              false) ...[
                            const SizedBox(height: 2),
                            Text(
                              'الحالة الحالية: ${AppOrderUtils.statusLabel(order.status).tr}',
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            Widget buildSummaryCard() {
              return OrderTrackingSummaryCard(
                id: order.id,
                status: order.status,
                createdAt: order.createdAt,
                itemsCount: order.itemsCount,
                total: order.total,
                addressLine: order.addressLine,
                deliveryName: order.deliveryName,
                deliveryPhone: order.deliveryPhone,
              );
            }

            Widget buildTimelineSection() {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 16,
                          decoration: BoxDecoration(
                            color: context.isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Tk.ordersTrackingStatus.tr,
                          style: TextStyle(
                            color: context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: context.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: context.border.withValues(
                          alpha: context.isDark ? 0.35 : 0.45,
                        ),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: context.shadow.withValues(
                            alpha: context.isDark ? 0.16 : 0.04,
                          ),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: OrderTimeline(
                      steps: steps,
                      currentStatus: order.status,
                    ),
                  ),
                ],
              );
            }

            Widget buildActions() {
              return OrderTrackingActions(
                canCancel:
                    AppOrderUtils.canCancel(order.status) && !_isCancelling,
                canReorder: AppOrderUtils.canReorder(order.status),
                showReview: order.status.trim().toLowerCase() == 'delivered',
                orderId: order.id,
                onCancel: () => _handleCancelOrder(order),
                onHelpOrReorder: () {
                  if (AppOrderUtils.canReorder(order.status)) {
                    AppNav.toNamed(AppRoutes.cart);
                  } else {
                    SupportContactActions.launchWhatsApp();
                  }
                },
                onViewDetails: () {
                  AppNav.toNamed(AppRoutes.orderDetails, arguments: order);
                },
                onReview: () {
                  AppNav.toNamed(AppRoutes.orderDetails, arguments: order);
                },
              );
            }

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsetsDirectional.fromSTEB(
                    hPadding,
                    12,
                    hPadding,
                    30,
                  ),
                  children: [
                    // 1. Prestigious Top Bar (Back + Title + Order ID + Status Pill)
                    OrderTrackingHeader(
                      orderId: order.id,
                      status: order.status,
                    ),

                    const SizedBox(height: 14),

                    if (details == null &&
                        (_isLoadingDetails || _loadError == null))
                      const OrderTrackingSkeleton()
                    else if (details == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: AppErrorState(
                          title: 'تعذر تحميل بيانات تتبع الطلب',
                          subtitle: _loadError,
                          buttonText: 'إعادة المحاولة',
                          expanded: false,
                          onRetry: () => _fetchOrderDetails(order),
                        ),
                      )
                    else ...[
                      if (details.isReceiptRejected ||
                          details.isAwaitingReceiptUpload) ...[
                        OrderReceiptActionCard(
                          details: details,
                          isBusy: _isCancelling,
                          onReupload: () =>
                              OrderReceiptUploadSheet.show(context, order),
                        ),
                        const SizedBox(height: 14),
                      ],
                      // 2. Horizontal 4-Stage Connected Milestones Bar
                      OrderTrackingHorizontalProgress(status: order.status),

                      const SizedBox(height: 16),

                      if (isWide)
                        Row(
                          key: const ValueKey('order_tracking_wide_layout'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: buildTimelineSection()),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: Column(
                                children: [
                                  buildLogisticCard(),
                                  const SizedBox(height: 14),
                                  buildSummaryCard(),
                                  const SizedBox(height: 16),
                                  buildActions(),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        buildLogisticCard(),
                        const SizedBox(height: 14),
                        buildSummaryCard(),
                        const SizedBox(height: 18),
                        buildTimelineSection(),
                        const SizedBox(height: 20),
                        buildActions(),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
