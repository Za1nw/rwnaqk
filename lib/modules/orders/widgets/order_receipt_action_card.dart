import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_date_utils.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_details_model.dart';

class OrderReceiptActionCard extends StatelessWidget {
  const OrderReceiptActionCard({
    super.key,
    required this.details,
    required this.isBusy,
    required this.onReupload,
  });

  final OrderDetailsModel details;
  final bool isBusy;
  final VoidCallback onReupload;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final isRejected = details.isReceiptRejected;
    final accent = isRejected
        ? const Color(0xFFEF4444)
        : const Color(0xFFD97706);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isRejected
                    ? Icons.receipt_long_rounded
                    : Icons.upload_file_rounded,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isRejected
                      ? Tk.ordersReceiptRejectedTitle.tr
                      : Tk.ordersReceiptAwaitingTitle.tr,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
          if (isRejected &&
              (details.receiptRejectionReason?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            Text(
              Tk.ordersReceiptRejectionReason.trParams({
                'reason': details.receiptRejectionReason!,
              }),
              style: TextStyle(
                color: context.foreground,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            Tk.ordersReceiptRemainingAttempts.trParams({
              'remaining': '${details.remainingReceiptAttempts}',
              'max': '${details.maxReceiptUploadAttempts}',
            }),
            style: TextStyle(
              color: context.mutedForeground,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'Cairo',
            ),
          ),
          if (details.receiptUploadExpiresAt != null) ...[
            const SizedBox(height: 4),
            Text(
              Tk.ordersReceiptDeadline.trParams({
                'date': AppDateUtils.formatYmdHm(
                  details.receiptUploadExpiresAt!,
                ),
              }),
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (details.canUploadOrReuploadReceipt)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isBusy ? null : onReupload,
                icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                label: Text(
                  isRejected
                      ? Tk.ordersReceiptReupload.tr
                      : Tk.ordersReceiptUpload.tr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Cairo',
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.primary,
                  foregroundColor: context.primaryForeground,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            )
          else
            Text(
              Tk.ordersReceiptMaxAttemptsReached.tr,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                fontFamily: 'Cairo',
              ),
            ),
        ],
      ),
    );
  }
}
