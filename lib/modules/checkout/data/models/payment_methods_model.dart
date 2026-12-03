import 'package:flutter/foundation.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';

/// خيار طريقة دفع قادم من `/api/v1/customer/payment-methods`
@immutable
class PaymentMethodOption {
  const PaymentMethodOption({
    required this.code,
    required this.type,
    required this.label,
    required this.isManual,
    required this.isEnabled,
    this.disabledReason,
    this.reasonCode,
  });

  final String code;
  final String type;
  final String label;
  final bool isManual;
  final bool isEnabled;
  final String? disabledReason;
  final String? reasonCode;

  factory PaymentMethodOption.fromJson(Map<String, dynamic> json) {
    return PaymentMethodOption(
      code: (json['code'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      isManual: json['is_manual'] == true,
      isEnabled: json['is_enabled'] != false,
      disabledReason: json['disabled_reason']?.toString(),
      reasonCode: json['reason_code']?.toString(),
    );
  }
}

/// استجابة طرق الدفع وحسابات المحافظ الديناميكية للعميل
@immutable
class PaymentMethodsPayload {
  const PaymentMethodsPayload({
    required this.methods,
    required this.walletAccounts,
  });

  final List<PaymentMethodOption> methods;
  final List<WalletTransferAccount> walletAccounts;

  PaymentMethodOption? findMethod(String code) {
    for (final m in methods) {
      if (m.code == code) return m;
    }
    return null;
  }

  bool get isCodAllowed => findMethod('cash_on_delivery')?.isEnabled ?? true;

  String? get codDisabledReason =>
      findMethod('cash_on_delivery')?.disabledReason;

  bool get isWalletMethodEnabled =>
      (findMethod('wallet')?.isEnabled ?? true) && walletAccounts.isNotEmpty;

  String? get walletDisabledReason =>
      findMethod('wallet')?.disabledReason ??
      (walletAccounts.isEmpty
          ? 'لا توجد محافظ إلكترونية نشطة متاحة حالياً.'
          : null);

  factory PaymentMethodsPayload.fromJson(Map<String, dynamic> json) {
    final methodsRaw = json['methods'] as List<dynamic>? ?? const [];
    final accountsRaw = json['wallet_accounts'] as List<dynamic>? ?? const [];

    return PaymentMethodsPayload(
      methods: methodsRaw
          .whereType<Map<String, dynamic>>()
          .map(PaymentMethodOption.fromJson)
          .toList(growable: false),
      walletAccounts: accountsRaw
          .whereType<Map<String, dynamic>>()
          .map(WalletTransferAccount.fromJson)
          .toList(growable: false),
    );
  }
}

/// نتيجة رفع إيصال التحويل المالي إلى `/api/v1/customer/receipts`
@immutable
class ReceiptUploadResult {
  const ReceiptUploadResult({
    required this.uploadId,
    required this.url,
    this.recordId,
  });

  final String uploadId;
  final String url;
  final int? recordId;
}
