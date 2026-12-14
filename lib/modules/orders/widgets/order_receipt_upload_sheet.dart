import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/orders/data/models/order_model.dart';
import 'package:rwnaqk_frontend/modules/orders/providers/orders_providers.dart';

/// Selection stays local until the customer explicitly confirms the upload.
class OrderReceiptUploadSheet extends ConsumerStatefulWidget {
  const OrderReceiptUploadSheet({
    super.key,
    required this.order,
    this.pickImage,
  });

  final OrderModel order;
  final Future<XFile?> Function()? pickImage;

  static Future<void> show(BuildContext context, OrderModel order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      builder: (_) => OrderReceiptUploadSheet(order: order),
    );
  }

  @override
  ConsumerState<OrderReceiptUploadSheet> createState() =>
      _OrderReceiptUploadSheetState();
}

class _OrderReceiptUploadSheetState
    extends ConsumerState<OrderReceiptUploadSheet> {
  XFile? _file;
  Uint8List? _preview;
  bool _picking = false;
  bool _uploading = false;
  bool _saving = false;
  double? _progress;
  String? _error;

  Future<void> _pick() async {
    if (_picking || _uploading) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file =
          await (widget.pickImage?.call() ??
              ImagePicker().pickImage(
                source: ImageSource.gallery,
                imageQuality: 85,
              ));
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _file = file;
        _preview = bytes;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.code.contains('access_denied')
            ? 'اسمح للتطبيق بالوصول إلى الصور من الإعدادات ثم حاول مجددًا.'
            : 'تعذر فتح الصور. حاول اختيار الإيصال مرة أخرى.',
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'receipt selection',
        ),
      );
      if (mounted) {
        setState(() => _error = 'تعذر قراءة الصورة. اختر صورة أخرى للإيصال.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _upload() async {
    if (_uploading || _picking || _file == null) return;
    setState(() {
      _uploading = true;
      _saving = false;
      _progress = null;
      _error = null;
    });
    try {
      final ok = await ref
          .read(ordersProvider.notifier)
          .reuploadReceipt(
            widget.order,
            filePath: _file!.path,
            onSendProgress: (sent, total) {
              if (mounted) {
                setState(
                  () => _progress = total > 0
                      ? (sent / total).clamp(0.0, 1.0)
                      : null,
                );
              }
            },
            onSaving: () {
              if (mounted) setState(() => _saving = true);
            },
          );
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop();
        AppToast.success(
          Tk.ordersReceiptReuploadSuccess.tr,
          title: Tk.commonDone.tr,
        );
      } else {
        setState(
          () => _error =
              ref.read(ordersProvider).errorMessage ??
              'لم يتم حفظ الإيصال. تحقق من تسجيل الدخول وحاول مجددًا.',
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_uploading && !_picking,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'إيصال الدفع',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق',
                    onPressed: _uploading || _picking
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Text(
                'اختر صورة واضحة، راجعها ثم وافق على رفعها لإرسالها للمراجعة.',
              ),
              const SizedBox(height: 16),
              if (_preview != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _preview!,
                    height: 220,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 100,
                      child: Center(
                        child: Text('تعذر عرض المعاينة. اختر صورة صالحة.'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _file!.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _uploading || _picking ? null : _pick,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  _picking
                      ? 'جارٍ اختيار الصورة…'
                      : _file == null
                      ? 'اختيار صورة الإيصال'
                      : 'تغيير الصورة',
                ),
              ),
              if (_uploading) ...[
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: _saving || _progress == 1 ? null : _progress,
                ),
                const SizedBox(height: 8),
                Text(
                  _saving
                      ? 'جارٍ حفظ الإيصال وربطه بالطلب…'
                      : _progress == 1
                      ? 'تم إرسال الصورة، جارٍ انتظار الخادم…'
                      : _progress == null
                      ? 'جارٍ رفع الإيصال…'
                      : 'جارٍ رفع الإيصال ${(_progress! * 100).round()}٪',
                  textAlign: TextAlign.center,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _file == null || _picking || _uploading
                    ? null
                    : _upload,
                style: FilledButton.styleFrom(
                  backgroundColor: context.primary,
                  foregroundColor: context.primaryForeground,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(
                  _uploading
                      ? 'جارٍ الإرسال…'
                      : _error != null && _file != null
                      ? 'إعادة محاولة الرفع'
                      : 'موافقة ورفع الإيصال',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
