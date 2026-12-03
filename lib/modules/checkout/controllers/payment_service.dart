import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_transfer_account.dart';

/// خدمة توافقية مهجورة — تم نقل حسابات المحافظ إلى السيرفر عبر [paymentMethodsProvider]
class PaymentService {
  const PaymentService();

  /// لم يعد هناك حسابات محافظ ثابتة داخل التطبيق؛ المرجع الوحيد هو API الخادم.
  List<WalletTransferAccount> getWalletAccounts() => const [];
}
