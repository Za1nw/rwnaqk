import 'package:flutter/material.dart';

/// يمثل حساب محفظة ديناميكي للتحويل مسترجع من خادم Laravel
class WalletTransferAccount {
  final String id;
  final int? accountId;
  final String code;
  final String companyName;
  final String receiverName;
  final String walletNumber;
  final String? instructions;
  final String? iconKey;
  final String? logoUrl;
  final int sortOrder;
  final IconData icon;

  const WalletTransferAccount({
    required this.id,
    this.accountId,
    this.code = '',
    required this.companyName,
    required this.receiverName,
    required this.walletNumber,
    this.instructions,
    this.iconKey,
    this.logoUrl,
    this.sortOrder = 0,
    this.icon = Icons.account_balance_wallet_outlined,
  });

  factory WalletTransferAccount.fromJson(Map<String, dynamic> json) {
    final numericId = int.tryParse(json['id']?.toString() ?? '');
    final iconKey = json['icon_key']?.toString();
    return WalletTransferAccount(
      id: (json['id'] ?? json['code'] ?? '').toString(),
      accountId: numericId,
      code: (json['code'] ?? '').toString(),
      companyName: (json['company_name'] ?? '').toString(),
      receiverName: (json['receiver_name'] ?? '').toString(),
      walletNumber: (json['account_number'] ?? json['wallet_number'] ?? '').toString(),
      instructions: json['instructions']?.toString(),
      iconKey: iconKey,
      logoUrl: json['logo_url']?.toString(),
      sortOrder: int.tryParse(json['sort_order']?.toString() ?? '0') ?? 0,
      icon: _iconForKey(iconKey),
    );
  }

  /// تمثيل آمن للإرسال في حقل wallet_account المعتمد في Laravel
  Map<String, dynamic> toWalletAccountPayload() {
    return <String, dynamic>{
      if (accountId != null) 'id': accountId,
      if (code.isNotEmpty) 'code': code,
      'company': companyName,
      'number': walletNumber,
      'name': receiverName,
    };
  }

  static IconData _iconForKey(String? key) {
    switch ((key ?? '').trim().toLowerCase()) {
      case 'bank':
      case 'kuraimi':
        return Icons.account_balance_outlined;
      case 'cash':
      case 'onecash':
        return Icons.payments_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }
}
