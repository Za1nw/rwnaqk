import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_dialog_shell.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/rating_stars_input.dart';

class ReviewDialog extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? userName;
  final String? orderId;
  final String? avatarUrl;

  final int initialRating;
  final String initialComment;

  final void Function(int rating, String comment) onSubmit;

  const ReviewDialog({
    super.key,
    this.title = Tk.reviewsDialogTitle,
    this.subtitle,
    this.userName,
    this.orderId,
    this.avatarUrl,
    this.initialRating = 0,
    this.initialComment = '',
    required this.onSubmit,
  });

  static Future<void> show(
    BuildContext context, {
    String title = Tk.reviewsDialogTitle,
    String? subtitle,
    String? userName,
    String? orderId,
    String? avatarUrl,
    int initialRating = 0,
    String initialComment = '',
    required void Function(int rating, String comment) onSubmit,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => ReviewDialog(
        title: title,
        subtitle: subtitle,
        userName: userName,
        orderId: orderId,
        avatarUrl: avatarUrl,
        initialRating: initialRating,
        initialComment: initialComment,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<ReviewDialog> {
  late final TextEditingController _commentCtrl;
  late int _rating;

  @override
  void initState() {
    super.initState();
    _rating = widget.initialRating;
    _commentCtrl = TextEditingController(text: widget.initialComment);
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final comment = _commentCtrl.text.trim();
    if (_rating < 1) {
      AppNotifier.warning('يرجى اختيار التقييم بالنجوم أولاً');
      return;
    }
    if (comment.isEmpty) {
      AppNotifier.warning('يرجى كتابة تعليقك قبل الإرسال');
      return;
    }
    widget.onSubmit(_rating, comment);
    AppNav.back();
  }

  String _ratingLabel(int rating) {
    return switch (rating) {
      1 => 'سيء جداً',
      2 => 'مقبول',
      3 => 'جيد',
      4 => 'جيد جداً',
      5 => 'ممتاز',
      _ => 'اختر عدد النجوم لتقييم المنتج',
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final ratingSurface = isDark ? const Color(0xFF190C18) : AppColors.burgundy50;
    final ratingBorder = _rating > 0
        ? BrandColors.gold.withValues(alpha: .65)
        : (isDark ? AppColors.burgundy800 : AppColors.burgundy100);
    final inputFill = isDark ? const Color(0xFF190C18) : Colors.white;
    final inputBorder = isDark
        ? AppColors.borderDark.withValues(alpha: .75)
        : AppColors.borderLight;

    return AppDialogShell(
      title: widget.title,
      subtitle: widget.subtitle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ReviewTargetInfo(
            userName: widget.userName,
            orderId: widget.orderId,
            avatarUrl: widget.avatarUrl,
          ),

          const SizedBox(height: 14),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: ratingSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ratingBorder),
            ),
            child: Column(
              children: [
                RatingStarsInput(
                  value: _rating,
                  size: 36,
                  spacing: 6,
                  onChanged: (v) => setState(() => _rating = v),
                ),
                const SizedBox(height: 8),
                Text(
                  _ratingLabel(_rating),
                  style: TextStyle(
                    color: _rating > 0
                        ? context.primary
                        : context.mutedForeground,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Text(
            Tk.reviewsCommentLabel.tr,
            style: TextStyle(
              color: context.foreground,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),

          TextFormField(
            controller: _commentCtrl,
            maxLines: 4,
            minLines: 3,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: TextStyle(
              fontFamily: AppTextTheme.fontFamily,
              color: context.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: Tk.reviewsCommentHint.tr,
              hintStyle: TextStyle(
                fontFamily: AppTextTheme.fontFamily,
                color: context.mutedForeground.withValues(alpha: .75),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              filled: true,
              fillColor: inputFill,
              contentPadding: const EdgeInsets.all(14),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: inputBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: context.primary, width: 1.5),
              ),
            ),
          ),

          const SizedBox(height: 16),

          AppButton(text: Tk.reviewsSubmit.tr, onPressed: _submit),
        ],
      ),
    );
  }
}

class _ReviewTargetInfo extends StatelessWidget {
  final String? userName;
  final String? orderId;
  final String? avatarUrl;

  const _ReviewTargetInfo({this.userName, this.orderId, this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    // جلب اسم المستخدم من الكنترولر الخاص بالبروفايل إذا لم يتم تمريره
    String? displayName = userName;
    if (displayName == null || displayName.trim().isEmpty) {
      try {
        final customer = globalProviderContainer.read(authSessionProvider).customer;
        final fullName = customer?.fullName;
        displayName = (fullName != null && fullName.isNotEmpty)
            ? fullName
            : customer?.firstName;
      } catch (_) {}
    }
    displayName ??= 'عميل رَوْنَقُك';
    final hasName = displayName.trim().isNotEmpty;
    final hasOrder = (orderId ?? '').trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.isDark
            ? AppColors.burgundy900.withValues(alpha: .5)
            : AppColors.burgundy50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.isDark
              ? AppColors.burgundy800
              : AppColors.burgundy100,
        ),
      ),
      child: Row(
        children: [
          _AvatarCircle(avatarUrl: avatarUrl),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasName)
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.foreground,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                if (hasOrder)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      Tk.reviewsOrderNumber.trParams({'id': orderId!}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.mutedForeground,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (!hasName && !hasOrder)
                  Text(
                    Tk.reviewsShareExperience.tr,
                    style: TextStyle(
                      color: context.mutedForeground,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  final String? avatarUrl;

  const _AvatarCircle({this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    final hasAvatar = (avatarUrl ?? '').trim().isNotEmpty;

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.primary.withValues(alpha: .12),
        border: Border.all(color: context.primary.withValues(alpha: .28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasAvatar
          ? AppNetworkImage(
              url: avatarUrl!,
              fit: BoxFit.cover,
              errorWidget:
                  Icon(Icons.person_rounded, color: context.muted, size: 20),
            )
          : Icon(Icons.person_rounded, color: context.muted, size: 20),
    );
  }
}
