import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';

class WalletCompany {
  final String name;
  final String? assetPath;
  final String? logoUrl;
  final IconData? icon;

  const WalletCompany({
    required this.name,
    this.assetPath,
    this.logoUrl,
    this.icon,
  });

  factory WalletCompany.fromTransferAccount(
    WalletTransferAccount account, {
    String? assetPath,
  }) {
    return WalletCompany(
      name: account.companyName,
      assetPath: assetPath,
      logoUrl: account.logoUrl,
      icon: account.icon,
    );
  }
}
