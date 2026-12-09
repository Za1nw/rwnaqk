import 'dart:io';

import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';

class PaymentReceiptUploadCard extends StatelessWidget {
  const PaymentReceiptUploadCard({
    super.key,
    required this.imageFile,
    required this.onPickImage,
    this.isUploaded = false,
    this.isUploading = false,
    this.uploadProgress = 0,
    this.uploadError,
    this.onRetryUpload,
    this.onRemoveImage,
  });

  final File? imageFile;
  final bool isUploaded;
  final bool isUploading;
  final double uploadProgress;
  final String? uploadError;
  final VoidCallback onPickImage;
  final VoidCallback? onRetryUpload;
  final VoidCallback? onRemoveImage;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.primary;
    final surface = context.card;
    final subtle = context.muted;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width - 32;

        return Container(
          width: width,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.border),
            boxShadow: [
              BoxShadow(
                color: context.shadow.withValues(alpha: isDark ? .14 : .2),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: accent,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إيصال التحويل',
                          style: TextStyle(
                            color: context.foreground,
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ارفع صورة واضحة لإثبات عملية الدفع',
                          style: TextStyle(
                            color: context.mutedForeground,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              if (imageFile == null)
                Material(
                  color: subtle,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    onTap: onPickImage,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: width - 32,
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            color: accent,
                            size: 28,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'اختر صورة الإيصال',
                            style: TextStyle(
                              color: context.foreground,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'سيتم تصغير الصورة قبل رفعها',
                            style: TextStyle(
                              color: context.mutedForeground,
                              fontWeight: FontWeight.w600,
                              fontSize: 10.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: width - 32,
                    height: 200,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(imageFile!, fit: BoxFit.cover),
                        if (isUploading)
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                28,
                                14,
                                12,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    context.colors.inverseSurface.withValues(
                                      alpha: .88,
                                    ),
                                  ],
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color:
                                              context.colors.onInverseSurface,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'جارٍ رفع الإيصال',
                                          style: TextStyle(
                                            color:
                                                context.colors.onInverseSurface,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${(uploadProgress * 100).round()}%',
                                        style: TextStyle(
                                          color:
                                              context.colors.onInverseSurface,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 9),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: uploadProgress,
                                      minHeight: 4,
                                      backgroundColor: context
                                          .colors
                                          .onInverseSurface
                                          .withValues(alpha: .25),
                                      color: accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (isUploaded && !isUploading)
                          PositionedDirectional(
                            top: 10,
                            start: 10,
                            child: _StatusPill(
                              icon: Icons.check_circle_rounded,
                              label: 'تم الرفع',
                              color: context.success,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                if (uploadError != null && !isUploading) ...[
                  Container(
                    padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 8, 9),
                    decoration: BoxDecoration(
                      color: context.destructive.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: context.destructive,
                          size: 18,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            uploadError!,
                            style: TextStyle(
                              color: context.destructive,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: onRetryUpload,
                          child: Text(
                            'إعادة',
                            style: TextStyle(
                              color: context.primary,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 9),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: isUploading ? null : onPickImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 17,
                        ),
                        label: const Text('تغيير الصورة'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: context.primary,
                          side: BorderSide(color: context.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                    if (onRemoveImage != null) ...[
                      const SizedBox(width: 9),
                      IconButton.outlined(
                        onPressed: isUploading ? null : onRemoveImage,
                        tooltip: 'حذف الإيصال',
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: context.destructive,
                        style: IconButton.styleFrom(
                          side: BorderSide(color: context.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }
}
