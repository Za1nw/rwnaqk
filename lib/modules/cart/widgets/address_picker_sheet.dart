import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/modules/checkout/providers/checkout_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// نافذة سفلية موحدة لاختيار عنوان التوصيل واعتماده مباشرة في السلة أو مرحلة التوصيل.
class AddressPickerSheet {
  AddressPickerSheet._();

  static Future<void> show(
    BuildContext context,
    WidgetRef ref, {
    String? accountPhone,
  }) async {
    final notifier = ref.read(addressesProvider.notifier);
    final state = ref.read(addressesProvider);
    var addressList = state.addresses;
    if (addressList.isEmpty) {
      try {
        addressList = await notifier.loadAddresses();
      } catch (_) {
        // تبقى الشاشة قابلة للاستخدام عبر مسار إدارة العناوين
      }
    }
    if (!context.mounted) return;

    final selectedId =
        ref.read(selectedAddressProvider)?.id ??
        ref.read(defaultAddressProvider)?.id;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * .72,
        ),
        decoration: BoxDecoration(
          color: sheetContext.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'اختر عنوان التوصيل',
                style: TextStyle(
                  color: sheetContext.foreground,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Cairo',
                ),
              ),
              const SizedBox(height: 12),
              for (final item in addressList)
                Material(
                  color: sheetContext.card,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.id == selectedId
                          ? Icons.check_circle
                          : Icons.location_on_outlined,
                      color: item.id == selectedId
                          ? (sheetContext.isDark
                                ? BrandColors.gold
                                : BrandColors.burgundy)
                          : sheetContext.mutedForeground,
                    ),
                    title: Text(
                      item.label?.trim().isNotEmpty == true
                          ? item.label!.trim()
                          : (item.city.isEmpty ? 'عنوان محفوظ' : item.city),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.formatted,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Cairo'),
                        ),
                        if (item
                            .resolveDeliveryPhone(accountPhone)
                            .isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.phone_outlined,
                                size: 13,
                                color: sheetContext.isDark
                                    ? BrandColors.gold
                                    : BrandColors.burgundy,
                              ),
                              const SizedBox(width: 4),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  item.resolveDeliveryPhone(accountPhone),
                                  style: TextStyle(
                                    color: sheetContext.foreground,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                item.hasDedicatedPhone
                                    ? '(رقم العنوان)'
                                    : '(رقم التواصل)',
                                style: TextStyle(
                                  color: sheetContext.mutedForeground,
                                  fontSize: 10.5,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    onTap: () {
                      ref
                          .read(checkoutFlowProvider.notifier)
                          .setCustomCoordinationAccepted(false);
                      notifier.selectAddress(item.id);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  AppNav.toNamed(AppRoutes.addresses);
                },
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('إدارة العناوين / إضافة عنوان'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
