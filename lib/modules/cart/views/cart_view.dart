import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_money_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_confirm_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/address_picker_sheet.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/address_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_checkout_stepper.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_items_list.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_total_bar.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_wishlist_section.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/free_shipping_meter.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/customer_address_editor_sheet.dart';
import 'package:rwnaqk_frontend/modules/wishlist/providers/wishlist_providers.dart';
import 'package:rwnaqk_frontend/routes/app_route_args.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

class CartScreen extends ConsumerStatefulWidget {
  final bool hasBottomNav;

  const CartScreen({super.key, this.hasBottomNav = false});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final TextEditingController _couponController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = ref.read(authSessionProvider);
      if (!session.isAuthenticated || session.isGuest) return;
      final selectedAddress =
          ref.read(selectedAddressProvider) ?? ref.read(defaultAddressProvider);
      final addrId = int.tryParse(selectedAddress?.id.trim() ?? '');
      if (addrId != null && addrId > 0) {
        ref
            .read(cartQuoteProvider.notifier)
            .ensureFreshQuote(addressId: addrId);
      }
    });
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _confirmClearCart(WidgetRef ref) async {
    final confirmed = await AppConfirmDialog.show(
      title: Tk.cartClearTitle.tr,
      message: Tk.cartClearMessage.tr,
      confirmLabel: Tk.cartClearConfirm.tr,
      cancelLabel: Tk.commonCancel.tr,
      icon: Icons.delete_sweep_rounded,
      isDestructive: true,
    );
    if (confirmed == true) {
      ref.read(cartProvider.notifier).clearCart();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasBottomNav = widget.hasBottomNav;
    final session = ref.watch(authSessionProvider);
    final isGuestOrUnauth = !session.isAuthenticated || session.isGuest;
    final isDark = context.isDark;

    if (isGuestOrUnauth) {
      return Scaffold(
        backgroundColor: isDark
            ? const Color(0xFF140A13)
            : const Color(0xFFFBF8FA),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopAppBar(context, ref, 0, true),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsetsDirectional.fromSTEB(
                    16,
                    16,
                    16,
                    110 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: _buildGuestEmptyState(context),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final quoteState = ref.watch(cartQuoteProvider);
    final wishlistState = ref.watch(wishlistProvider);
    final selectedAddress =
        ref.watch(selectedAddressProvider) ?? ref.watch(defaultAddressProvider);

    final isEmpty = cartState.isEmpty;
    final hasWishlist = wishlistState.items.isNotEmpty;

    final cartItems = cartState.items
        .map(
          (line) => line.originalProduct.copyWith(
            id: line.id,
            originalProductId: line.productId,
          ),
        )
        .toList();
    final quantities = {
      for (final line in cartState.items) line.id: line.quantity,
    };
    final maxQuantities = {
      for (final line in cartState.items)
        line.id: () {
          final stock = line.originalProduct.stockForVariation(
            line.productVariationId,
          );
          if (stock == null) return null;
          final other = cartState.items
              .where(
                (other) =>
                    other.productId == line.productId &&
                    other.productVariationId == line.productVariationId &&
                    other.id != line.id,
              )
              .fold<int>(0, (sum, other) => sum + other.quantity);
          return stock - other;
        }(),
    };
    final variantTexts = {
      for (final line in cartState.items)
        if (line.variantText != null) line.id: line.variantText!,
    };
    final ratings = {
      for (final line in cartState.items)
        if (line.rating != null) line.id: line.rating!,
    };
    final reviewsCounts = {
      for (final line in cartState.items)
        if (line.reviewsCount != null) line.id: line.reviewsCount!,
    };

    final subtotal = quoteState.isValid
        ? quoteState.subtotal
        : cartState.subtotal;
    final productDiscount = quoteState.isValid
        ? quoteState.productDiscountTotal
        : 0.0;
    final netSubtotal = quoteState.isValid
        ? quoteState.netSubtotal
        : cartState.subtotal;
    final hasCoupon =
        quoteState.couponCode != null &&
        quoteState.couponCode!.isNotEmpty &&
        quoteState.discountAmount > 0;
    final couponDiscount = quoteState.discountAmount;
    final finalTotal = (netSubtotal - couponDiscount).clamp(
      0.0,
      double.infinity,
    );
    final selectedAddressId = int.tryParse(selectedAddress?.id.trim() ?? '');
    final offerOption = quoteState.lowestOfferThresholdOption;
    final effectiveDeliveryOptions = quoteState.effectiveDeliveryOptions;
    final showFreeShippingMeter =
        !quoteState.isCustomCoordination &&
        offerOption != null &&
        offerOption.isOfferEligible &&
        (offerOption.offerMinGrossSubtotal ?? 0) > 0;
    final showFreeShippingSkeleton =
        !showFreeShippingMeter &&
        quoteState.isLoading &&
        !quoteState.isCustomCoordination;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF140A13)
          : const Color(0xFFFBF8FA),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar
            _buildTopAppBar(context, ref, cartState.totalQuantity, isEmpty),

            // Stepper Indicator (Step 1: Cart)
            const CartCheckoutStepper(currentStep: 1),

            // Main Body Content
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final hPadding = w >= 900 ? 28.0 : (w >= 520 ? 22.0 : 16.0);
                  final isWide = w >= 840;

                  if (isEmpty) {
                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsetsDirectional.fromSTEB(
                        hPadding,
                        16,
                        hPadding,
                        24,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Column(
                            children: [
                              _buildEmptyState(context, ref),
                              if (hasWishlist) ...[
                                const SizedBox(height: 24),
                                CartWishlistSection(
                                  onAdd: cartNotifier.addToCart,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  Widget buildShippingAlerts() {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showFreeShippingMeter) ...[
                          FreeShippingMeter(
                            netSubtotal: netSubtotal,
                            offerThreshold: offerOption.offerMinGrossSubtotal,
                            offerMessage: offerOption.offerMessage,
                            isOfferApplied: offerOption.offerApplied,
                            deliveryOptions: effectiveDeliveryOptions,
                            isRefreshing: quoteState.isLoading,
                          ),
                          const SizedBox(height: 14),
                        ] else if (showFreeShippingSkeleton) ...[
                          const FreeShippingMeterSkeleton(),
                          const SizedBox(height: 14),
                        ],
                        if (quoteState.isValid &&
                            quoteState.isCustomCoordination) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: isDark ? 0.14 : 0.10),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFF59E0B)
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.support_agent_rounded,
                                  size: 19,
                                  color: Color(0xFFD97706),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    quoteState.message ?? 'هذا العنوان يقع ضمن التوصيل بالتنسيق الخاص؛ يمكنك إكمال الطلب وسيتم اقتراح رسوم التوصيل ومراجعتها قبل الدفع.',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF78350F),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Cairo',
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (quoteState.isFailed &&
                            selectedAddressId != null &&
                            selectedAddressId > 0) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444)
                                  .withValues(alpha: isDark ? 0.14 : 0.08),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFEF4444)
                                    .withValues(alpha: 0.30),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    quoteState.errorMessage ??
                                        'تعذر تحديث عرض السعر من الخادم.',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : const Color(0xFF7F1D1D),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    ref
                                        .read(cartQuoteProvider.notifier)
                                        .refreshQuote(
                                          addressId: selectedAddressId,
                                          couponCode: quoteState.couponCode,
                                          shippingOptionId:
                                              quoteState.shippingOptionId,
                                          deliveryTypeCode:
                                              quoteState.deliveryTypeCode,
                                          deliveryTypeId:
                                              quoteState.deliveryTypeId,
                                        );
                                  },
                                  child: const Text(
                                    'إعادة المحاولة',
                                    style: TextStyle(fontFamily: 'Cairo'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  }

                  Widget buildItemsSection() {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'عناصر السلة (${cartState.totalQuantity})',
                              style: TextStyle(
                                color: context.foreground,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (isDark
                                            ? BrandColors.gold
                                            : BrandColors.burgundy)
                                        .withValues(
                                          alpha: isDark ? 0.14 : 0.08,
                                        ),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'الخطوة 1 من 4',
                                style: TextStyle(
                                  color: isDark
                                      ? BrandColors.gold
                                      : BrandColors.burgundy,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        CartItemsList(
                          items: cartItems,
                          quantities: quantities,
                          maxQuantities: maxQuantities,
                          variantTexts: variantTexts,
                          ratings: ratings,
                          reviewsCounts: reviewsCounts,
                          onRemove: cartNotifier.removeFromCart,
                          onIncrement: cartNotifier.incrementQuantity,
                          onDecrement: cartNotifier.decrementQuantity,
                        ),
                      ],
                    );
                  }

                  Widget buildAddressCard() {
                    return Builder(
                      builder: (context) {
                        final accountPhone = ref
                            .watch(authSessionProvider)
                            .customer
                            ?.phone;
                        final deliveryPhone = selectedAddress
                            ?.resolveDeliveryPhone(accountPhone);
                        final phoneHint = selectedAddress == null
                            ? null
                            : (selectedAddress.hasDedicatedPhone
                                  ? 'رقم العنوان'
                                  : 'رقم التواصل');

                        return AddressSection(
                          title: Tk.cartShippingAddress.tr,
                          address: selectedAddress?.formatted ?? '',
                          contactPhone: deliveryPhone,
                          contactPhoneHint: phoneHint,
                          actionLabel: 'تغيير',
                          onEdit: () {
                            if (selectedAddress == null ||
                                selectedAddress.isEmpty) {
                              CustomerAddressEditorSheet.show(
                                context,
                                onSave: (newAddress) async {
                                  try {
                                    final created = await ref
                                        .read(addressesProvider.notifier)
                                        .addAddress(newAddress);
                                    ref
                                        .read(addressesProvider.notifier)
                                        .selectAddress(created.id);
                                    if (context.mounted) {
                                      AppToast.success(
                                        'تمت إضافة وتحديد عنوان التوصيل بنجاح',
                                        title: 'عناوين التوصيل',
                                      );
                                    }
                                    return true;
                                  } catch (e) {
                                    AppToast.error(
                                      'فشل حفظ العنوان: $e',
                                      title: 'عناوين التوصيل',
                                    );
                                    return false;
                                  }
                                },
                              );
                            } else {
                              AddressPickerSheet.show(
                                context,
                                ref,
                                accountPhone: accountPhone,
                              );
                            }
                          },
                          allowAddWhenEmpty: true,
                          emptyHint: Tk.cartAddShippingDetails.tr,
                        );
                      },
                    );
                  }

                  Widget buildSummaryColumn() {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        buildAddressCard(),
                        const SizedBox(height: 14),
                        _buildTrustBadgesStrip(context),
                        const SizedBox(height: 16),
                        _buildPromoCodeCard(
                          context,
                          ref,
                          quoteState,
                          selectedAddress?.id,
                        ),
                        const SizedBox(height: 16),
                        _buildBillSummaryCard(
                          context,
                          subtotal: subtotal,
                          productDiscount: productDiscount,
                          hasCoupon: hasCoupon,
                          couponCode: quoteState.couponCode ?? '',
                          couponDiscount: couponDiscount,
                          shippingFee: 0,
                          finalTotal: finalTotal,
                          isCustomCoordination: quoteState.isCustomCoordination,
                          isQuoteLoading: quoteState.isLoading,
                        ),
                        if (isWide) ...[
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                if (selectedAddressId != null &&
                                    selectedAddressId > 0) {
                                  ref
                                      .read(cartQuoteProvider.notifier)
                                      .ensureFreshQuote(
                                        addressId: selectedAddressId,
                                      );
                                }
                                AppNav.toNamed(AppRoutes.shipping);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark
                                    ? BrandColors.gold
                                    : BrandColors.burgundy,
                                foregroundColor: isDark
                                    ? AppColors.deepNight
                                    : Colors.white,
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 19,
                              ),
                              label: const Text(
                                'متابعة للتوصيل',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsetsDirectional.fromSTEB(
                      hPadding,
                      6,
                      hPadding,
                      110,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: isWide
                            ? Row(
                                key: const ValueKey('cart_wide_layout'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 6,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        buildShippingAlerts(),
                                        buildItemsSection(),
                                        if (hasWishlist) ...[
                                          const SizedBox(height: 24),
                                          CartWishlistSection(
                                            onAdd: cartNotifier.addToCart,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 5,
                                    child: buildSummaryColumn(),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  buildShippingAlerts(),
                                  buildItemsSection(),
                                  const SizedBox(height: 16),
                                  buildSummaryColumn(),
                                  if (hasWishlist) ...[
                                    const SizedBox(height: 24),
                                    CartWishlistSection(
                                      onAdd: cartNotifier.addToCart,
                                    ),
                                  ],
                                  const SizedBox(height: 40),
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Fixed Bottom Checkout Bar (hidden on wide screens when summary CTA is inline)
            if (MediaQuery.sizeOf(context).width < 840 || isEmpty)
              Padding(
                padding: EdgeInsets.only(
                  bottom: hasBottomNav
                      ? 76 + MediaQuery.paddingOf(context).bottom
                      : MediaQuery.paddingOf(context).bottom,
                ),
                child: CartTotalBar(
                  total: finalTotal,
                  enabled: !isEmpty,
                  helperText: isEmpty
                      ? Tk.cartStartCheckout.tr
                      : 'تُحسب رسوم التوصيل في الخطوة التالية',
                  totalLabel: 'صافي المنتجات',
                  checkoutText: 'متابعة للتوصيل',
                  checkoutIcon: Icons.arrow_forward_rounded,
                  onCheckout: () {
                    if (selectedAddressId != null && selectedAddressId > 0) {
                      ref
                          .read(cartQuoteProvider.notifier)
                          .ensureFreshQuote(addressId: selectedAddressId);
                    }
                    AppNav.toNamed(AppRoutes.shipping);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Top App Bar with Branding and Clear Cart action
  Widget _buildTopAppBar(
    BuildContext context,
    WidgetRef ref,
    int itemsCount,
    bool isEmpty,
  ) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E0D1A) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? BrandColors.gold.withValues(alpha: 0.12)
                : const Color(0xFFEBE0E6),
            width: 1.0,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Row(
            children: [
              // Shopping bag icon with luxury badge
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: isDark
                      ? BrandColors.gold.withValues(alpha: 0.12)
                      : BrandColors.burgundy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.shopping_bag_outlined,
                  size: 22,
                  color: isDark ? BrandColors.gold : BrandColors.burgundy,
                ),
              ),

              const SizedBox(width: 12),

              // Title & Count
              Expanded(
                child: Row(
                  children: [
                    Text(
                      Tk.cartTitle.tr,
                      style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF1E0A17),
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? BrandColors.gold.withValues(alpha: 0.15)
                            : BrandColors.burgundy.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$itemsCount',
                        style: TextStyle(
                          color: isDark
                              ? BrandColors.gold
                              : BrandColors.burgundy,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Clear Cart action button
              if (!isEmpty)
                InkWell(
                  onTap: () => _confirmClearCart(ref),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 17,
                          color: isDark
                              ? const Color(0xFFFFA4A4)
                              : const Color(0xFFD32F2F),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'تفريغ',
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFFFFA4A4)
                                : const Color(0xFFD32F2F),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Reassurance trust strip (Local express delivery, authentic, secure payment)
  Widget _buildTrustBadgesStrip(BuildContext context) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF24111F).withValues(alpha: 0.7)
            : const Color(0xFFFAF3F7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? BrandColors.gold.withValues(alpha: 0.12)
              : const Color(0xFFEBE0E6),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _trustItem(
            icon: Icons.local_shipping_outlined,
            label: 'شحن سريع',
            isDark: isDark,
          ),
          Container(
            width: 1,
            height: 18,
            color: isDark ? Colors.white12 : const Color(0xFFDDD2D9),
          ),
          _trustItem(
            icon: Icons.verified_outlined,
            label: 'أصلي 100%',
            isDark: isDark,
          ),
          Container(
            width: 1,
            height: 18,
            color: isDark ? Colors.white12 : const Color(0xFFDDD2D9),
          ),
          _trustItem(
            icon: Icons.security_rounded,
            label: 'دفع آمن',
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _trustItem({
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: isDark ? BrandColors.gold : BrandColors.burgundy,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: isDark ? Colors.white70 : const Color(0xFF4A3443),
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }

  /// Promo Code / Coupon Card
  Widget _buildPromoCodeCard(
    BuildContext context,
    WidgetRef ref,
    CartQuoteState quoteState,
    String? addressIdStr,
  ) {
    final isDark = context.isDark;
    final hasCoupon =
        quoteState.couponCode != null &&
        quoteState.couponCode!.isNotEmpty &&
        quoteState.discountAmount > 0;
    final addressId = int.tryParse(addressIdStr ?? '1') ?? 1;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF24111F) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasCoupon
              ? const Color(0xFF10B981).withValues(alpha: 0.4)
              : (isDark
                    ? BrandColors.gold.withValues(alpha: 0.15)
                    : const Color(0xFFEDE3EA)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: hasCoupon
                    ? const Color(0xFF10B981)
                    : (isDark ? BrandColors.gold : BrandColors.burgundy),
              ),
              const SizedBox(width: 8),
              Text(
                hasCoupon ? 'كوبون الخصم مفعّل' : 'كوبون الخصم',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF1E0A17),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
              ),
              const Spacer(),
              if (hasCoupon)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'خصم ${AppMoneyUtils.riyal(quoteState.discountAmount)}',
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasCoupon) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF10B981),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'كود (${quoteState.couponCode}) مفعّل بنجاح!',
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF065F46),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      _couponController.clear();
                      await ref
                          .read(cartQuoteProvider.notifier)
                          .removeCoupon(addressId: addressId);
                      AppToast.info(
                        'تم إلغاء تفعيل كوبون الخصم',
                        title: 'كوبون الخصم',
                      );
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Text(
                        'إلغاء',
                        style: TextStyle(
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFDC2626),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _couponController,
                    textInputAction: TextInputAction.done,
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF1E0A17),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Cairo',
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'أدخل كود الخصم (اختياري)',
                      hintStyle: TextStyle(
                        color: isDark
                            ? Colors.white38
                            : const Color(0xFF9E8A96),
                        fontSize: 12,
                        fontFamily: 'Cairo',
                      ),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1B0B17)
                          : const Color(0xFFF9F5F8),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: isDark
                              ? Colors.white12
                              : const Color(0xFFE2D6DF),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: isDark
                              ? Colors.white12
                              : const Color(0xFFE2D6DF),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () async {
                    final entered = _couponController.text.trim();
                    if (entered.isEmpty) {
                      AppToast.warning(
                        'يرجى إدخال كود الخصم أولاً.',
                        title: 'كوبون الخصم',
                      );
                      return;
                    }
                    final parsedAddrId = int.tryParse(addressIdStr ?? '');
                    if (parsedAddrId == null || parsedAddrId <= 0) {
                      AppToast.warning(
                        'يرجى تحديد عنوان التوصيل أولاً.',
                        title: 'عنوان التوصيل مطلوب',
                      );
                      return;
                    }
                    final success = await ref
                        .read(cartQuoteProvider.notifier)
                        .applyCoupon(code: entered, addressId: parsedAddrId);
                    if (success) {
                      AppToast.success(
                        'تم تطبيق كود الخصم بنجاح!',
                        title: 'كوبون الخصم',
                      );
                    } else {
                      final msg =
                          ref.read(cartQuoteProvider).errorMessage ??
                          'كود الخصم غير صالح أو غير مفعّل حالياً.';
                      AppToast.warning(msg, title: 'كوبون الخصم');
                    }
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? [const Color(0xFFFAAD01), const Color(0xFFE59C00)]
                            : [
                                const Color(0xFF8E0542),
                                const Color(0xFF6E0131),
                              ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'تطبيق',
                      style: TextStyle(
                        color: isDark ? const Color(0xFF1E0A17) : Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Bill / Cost Breakdown Card
  Widget _buildBillSummaryCard(
    BuildContext context, {
    required double subtotal,
    double productDiscount = 0.0,
    required bool hasCoupon,
    required String couponCode,
    required double couponDiscount,
    required double shippingFee,
    required double finalTotal,
    bool isCustomCoordination = false,
    bool isQuoteLoading = false,
  }) {
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF24111F) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? BrandColors.gold.withValues(alpha: 0.16)
              : const Color(0xFFEDE3EA),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: (isDark ? BrandColors.gold : BrandColors.burgundy)
                      .withValues(alpha: isDark ? 0.14 : 0.08),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: isDark ? BrandColors.gold : BrandColors.burgundy,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ملخص الفاتورة',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF1E0A17),
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Cairo',
                ),
              ),
              const Spacer(),
              if (isQuoteLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),

          const SizedBox(height: 14),

          // Subtotal
          _summaryRow(
            title: Tk.cartSubtotal.tr,
            value: AppMoneyUtils.riyal(subtotal),
            isDark: isDark,
          ),

          // Product discount if any
          if (productDiscount > 0) ...[
            const SizedBox(height: 8),
            _summaryRow(
              title: 'خصم المنتجات',
              value: '- ${AppMoneyUtils.riyal(productDiscount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],

          // Coupon discount if applied
          if (hasCoupon) ...[
            const SizedBox(height: 8),
            _summaryRow(
              title: 'خصم الكوبون ($couponCode)',
              value: '- ${AppMoneyUtils.riyal(couponDiscount)}',
              isHighlight: true,
              isDark: isDark,
            ),
          ],

          const SizedBox(height: 8),

          Padding(
            padding: const EdgeInsetsDirectional.only(top: 8),
            child: Text(
              'تُحسب رسوم التوصيل في الخطوة التالية',
              style: TextStyle(
                color: isDark
                    ? const Color(0xFFC8B9C1)
                    : const Color(0xFF78606C),
                fontSize: 11,
                fontFamily: 'Cairo',
              ),
            ),
          ),

          const SizedBox(height: 12),

          Divider(
            height: 1,
            thickness: 1,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : const Color(0xFFF0E5EC),
          ),

          const SizedBox(height: 12),

          // Total Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: (isDark ? BrandColors.gold : BrandColors.burgundy)
                  .withValues(alpha: isDark ? 0.12 : 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'الإجمالي النهائي',
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF1E0A17),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Cairo',
                  ),
                ),
                Text(
                  AppMoneyUtils.riyal(finalTotal),
                  style: TextStyle(
                    color: isDark ? BrandColors.gold : BrandColors.burgundy,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow({
    required String title,
    required String value,
    required bool isDark,
    bool isHighlight = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? Colors.white70 : const Color(0xFF6E5664),
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: isHighlight
                  ? const Color(0xFF10B981)
                  : (isDark ? Colors.white : const Color(0xFF1E0A17)),
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }

  /// Guest Empty State (الحالة الخاصة بالزائر غير المسجل مع زر تسجيل الدخول)
  Widget _buildGuestEmptyState(BuildContext context) {
    final isDark = context.isDark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _CartEmptyBadgeIcon(),
            const SizedBox(height: 20),
            Text(
              'تسجيل الدخول مطلوب',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF1E0A17),
                fontWeight: FontWeight.w900,
                fontSize: 19,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'يرجى تسجيل الدخول لعرض سلة التسوق الخاصة بك وإتمام عمليات الشراء',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white60 : const Color(0xFF6E5664),
                fontWeight: FontWeight.w600,
                fontSize: 13,
                fontFamily: 'Cairo',
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            InkWell(
              onTap: () => AppNav.toNamed(
                AppRoutes.login,
                arguments: <String, dynamic>{
                  AppRouteArgs.returnRoute: AppRoutes.cart,
                },
              ),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFFFAAD01), const Color(0xFFE59C00)]
                        : [const Color(0xFF8E0542), const Color(0xFF6E0131)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color:
                          (isDark
                                  ? const Color(0xFFFAAD01)
                                  : const Color(0xFF6E0131))
                              .withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.login_rounded,
                      size: 18,
                      color: isDark ? const Color(0xFF1E0A17) : Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'تسجيل الدخول / إنشاء حساب',
                      style: TextStyle(
                        color: isDark ? const Color(0xFF1E0A17) : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Luxury Empty State
  Widget _buildEmptyState(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Glowing shopping bag icon
            const _CartEmptyBadgeIcon(),

            const SizedBox(height: 20),

            // Title
            Text(
              Tk.cartEmptyTitle.tr,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF1E0A17),
                fontWeight: FontWeight.w900,
                fontSize: 19,
                fontFamily: 'Cairo',
              ),
            ),

            const SizedBox(height: 8),

            // Subtitle
            Text(
              Tk.cartEmptySubtitle.tr,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white60 : const Color(0xFF6E5664),
                fontWeight: FontWeight.w600,
                fontSize: 13,
                fontFamily: 'Cairo',
                height: 1.45,
              ),
            ),

            const SizedBox(height: 24),

            // Start Shopping CTA
            InkWell(
              onTap: () {
                ref.read(mainNavigationProvider.notifier).changeTab(0);
                if (Navigator.of(context).canPop()) {
                  AppNav.offAllNamed(AppRoutes.main);
                }
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFFFAAD01), const Color(0xFFE59C00)]
                        : [const Color(0xFF8E0542), const Color(0xFF6E0131)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color:
                          (isDark
                                  ? const Color(0xFFFAAD01)
                                  : const Color(0xFF6E0131))
                              .withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 18,
                      color: isDark ? const Color(0xFF1E0A17) : Colors.white,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'ابدأ التسوق الآن',
                      style: TextStyle(
                        color: isDark ? const Color(0xFF1E0A17) : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartEmptyBadgeIcon extends StatelessWidget {
  const _CartEmptyBadgeIcon();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = isDark ? BrandColors.gold : BrandColors.burgundy;

    return Container(
      width: 90,
      height: 90,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: isDark
              ? [
                  BrandColors.gold.withValues(alpha: 0.20),
                  AppColors.surfaceDark,
                ]
              : [
                  BrandColors.burgundy.withValues(alpha: 0.12),
                  AppColors.surfaceVariant,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.3 : 0.2),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.18),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Center(
        child: Icon(Icons.shopping_bag_outlined, size: 42, color: accent),
      ),
    );
  }
}
