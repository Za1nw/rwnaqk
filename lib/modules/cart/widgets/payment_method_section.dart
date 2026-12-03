import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/payment_option_tile.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/wallet_companies_row.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/wallet_info_message.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_company.dart';

class PaymentMethodSection extends StatelessWidget {
  final String titleText;

  final String cashTitle;
  final String cashSubtitle;
  final String walletTitle;
  final String walletSubtitle;

  final String receiverNameLabel;
  final String walletNumberLabel;

  final List<WalletTransferAccount> walletAccounts;

  final String selectedId;
  final ValueChanged<String> onChanged;

  final int selectedWalletAccountIndex;
  final ValueChanged<int> onWalletAccountChanged;

  final String? infoMessage;
  final IconData infoIcon;
  final bool codEnabled;
  final String? codDisabledReason;
  final bool walletEnabled;
  final String? walletDisabledReason;
  final bool isLoadingMethods;
  final String? methodsErrorMessage;
  final VoidCallback? onRetryLoadMethods;

  const PaymentMethodSection({
    super.key,
    required this.titleText,
    required this.cashTitle,
    required this.cashSubtitle,
    required this.walletTitle,
    required this.walletSubtitle,
    required this.receiverNameLabel,
    required this.walletNumberLabel,
    required this.walletAccounts,
    required this.selectedId,
    required this.onChanged,
    this.selectedWalletAccountIndex = 0,
    required this.onWalletAccountChanged,
    this.infoMessage,
    this.infoIcon = Icons.info_outline,
    this.codEnabled = true,
    this.codDisabledReason,
    this.walletEnabled = true,
    this.walletDisabledReason,
    this.isLoadingMethods = false,
    this.methodsErrorMessage,
    this.onRetryLoadMethods,
  });

  bool get isWallet => selectedId == 'wallet';
  bool get hasAccounts => walletAccounts.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final showInfo = infoMessage != null && infoMessage!.trim().isNotEmpty;

    final safeIndex = walletAccounts.isEmpty
        ? 0
        : (selectedWalletAccountIndex < 0
              ? 0
              : (selectedWalletAccountIndex >= walletAccounts.length
                    ? walletAccounts.length - 1
                    : selectedWalletAccountIndex));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titleText,
          style: TextStyle(
            color: context.foreground,
            fontWeight: FontWeight.w900,
            fontSize: 16,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: context.isDark
                  ? AppColors.borderDark
                  : const Color(0xFFEDE3EA),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: isLoadingMethods
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : (methodsErrorMessage != null &&
                      methodsErrorMessage!.trim().isNotEmpty)
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        Text(
                          methodsErrorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.foreground,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        if (onRetryLoadMethods != null) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: onRetryLoadMethods,
                            icon: const Icon(Icons.refresh_rounded, size: 17),
                            label: const Text(
                              'إعادة المحاولة',
                              style: TextStyle(fontFamily: 'Cairo'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : Column(
                    children: [
                      PaymentOptionTile(
                        selected: selectedId == 'cod',
                        title: cashTitle,
                        subtitle: cashSubtitle,
                        leadingIcon: Icons.payments_outlined,
                        enabled: codEnabled,
                        disabledReason: codDisabledReason,
                        onTap: () => onChanged('cod'),
                      ),
                      const SizedBox(height: 10),
                      PaymentOptionTile(
                        selected: isWallet,
                        title: walletTitle,
                        subtitle: walletSubtitle,
                        leadingIcon: Icons.account_balance_wallet_outlined,
                        enabled: walletEnabled && hasAccounts,
                        disabledReason:
                            walletDisabledReason ??
                            (!hasAccounts
                                ? 'لا توجد محافظ إلكترونية نشطة متاحة حالياً.'
                                : null),
                        onTap: () => onChanged('wallet'),
                      ),
                      if (showInfo) ...[
                        const SizedBox(height: 10),
                        WalletInfoMessage(icon: infoIcon, text: infoMessage!),
                      ],
                      if (isWallet && !hasAccounts) ...[
                        const SizedBox(height: 12),
                        WalletInfoMessage(
                          icon: Icons.warning_amber_rounded,
                          text:
                              walletDisabledReason ??
                              'لا توجد محافظ إلكترونية نشطة متاحة حالياً.',
                        ),
                      ],
                      if (isWallet && hasAccounts) ...[
                        const SizedBox(height: 16),
                        WalletCompaniesRow(
                          companies: walletAccounts
                              .map(
                                (acc) => WalletCompany.fromTransferAccount(acc),
                              )
                              .toList(growable: false),
                          selectedIndex: safeIndex,
                          onChanged: onWalletAccountChanged,
                        ),
                        const SizedBox(height: 18),
                        _WalletDetailsCard(
                          receiverNameLabel: receiverNameLabel,
                          walletNumberLabel: walletNumberLabel,
                          receiverNameValue:
                              walletAccounts[safeIndex].receiverName,
                          walletNumberValue:
                              walletAccounts[safeIndex].walletNumber,
                          instructionsValue:
                              walletAccounts[safeIndex].instructions,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _WalletDetailsCard extends StatelessWidget {
  final String receiverNameLabel;
  final String walletNumberLabel;
  final String receiverNameValue;
  final String walletNumberValue;
  final String? instructionsValue;

  const _WalletDetailsCard({
    required this.receiverNameLabel,
    required this.walletNumberLabel,
    required this.receiverNameValue,
    required this.walletNumberValue,
    this.instructionsValue,
  });

  @override
  Widget build(BuildContext context) {
    final hasInstructions =
        instructionsValue != null && instructionsValue!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.input.withValues(alpha: context.isDark ? .35 : .55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailRow(
            icon: Icons.person_outline,
            label: receiverNameLabel,
            value: receiverNameValue,
          ),
          const SizedBox(height: 12),
          _DetailRow(
            icon: Icons.account_balance_wallet_outlined,
            label: walletNumberLabel,
            value: walletNumberValue,
            isCopyable: true,
          ),
          if (hasInstructions) ...[
            const SizedBox(height: 10),
            Text(
              instructionsValue!.trim(),
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isCopyable;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isCopyable = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: context.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: context.mutedForeground,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  fontFamily: 'Cairo',
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  color: context.foreground,
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                  fontFamily: 'Cairo',
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
        if (isCopyable) ...[
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: value));
              AppToast.copied(
                message: 'تم نسخ رقم الحساب ($value) إلى الحافظة بنجاح',
                title: 'تم النسخ',
              );
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: context.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.copy_rounded, size: 14, color: context.primary),
                  const SizedBox(width: 4),
                  Text(
                    'نسخ',
                    style: TextStyle(
                      color: context.primary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
