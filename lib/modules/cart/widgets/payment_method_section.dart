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
            side: BorderSide(color: context.border),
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
    final accent = context.primary;
    final isDark = context.isDark;
    final foreground = context.foreground;
    final muted = context.mutedForeground;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? .2 : .1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_balance_rounded,
                  color: accent,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بيانات التحويل',
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    Text(
                      'حوّل إلى الحساب التالي',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 10.5,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.verified_user_outlined, color: accent, size: 19),
            ],
          ),
          const SizedBox(height: 14),
          _WalletInfoLine(
            label: receiverNameLabel,
            value: receiverNameValue,
            foreground: foreground,
            muted: muted,
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(13, 10, 13, 10),
            decoration: BoxDecoration(
              color: context.background,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: context.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _WalletInfoLine(
                    label: walletNumberLabel,
                    value: walletNumberValue,
                    foreground: foreground,
                    muted: muted,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: walletNumberValue));
                    AppToast.copied(
                      message: 'تم نسخ رقم الحساب بنجاح',
                      title: 'تم النسخ',
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text('نسخ'),
                  style: FilledButton.styleFrom(
                    foregroundColor: accent,
                    backgroundColor: accent.withValues(
                      alpha: isDark ? .18 : .1,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hasInstructions) ...[
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: context.warning.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: context.warning,
                    size: 16,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      instructionsValue!.trim(),
                      style: TextStyle(
                        color: context.warning,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Cairo',
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WalletInfoLine extends StatelessWidget {
  const _WalletInfoLine({
    required this.label,
    required this.value,
    required this.foreground,
    required this.muted,
  });

  final String label;
  final String value;
  final Color foreground;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: muted,
            fontWeight: FontWeight.w700,
            fontSize: 10.5,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: foreground,
            fontWeight: FontWeight.w900,
            fontSize: 13,
            fontFamily: 'Cairo',
          ),
        ),
      ],
    );
  }
}
