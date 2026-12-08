import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/auth/views/email_verification_view.dart';

void main() {
  testWidgets(
    'Legacy email verification entry explains phone based verification',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: EmailVerificationScreen()),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.phone_android_rounded), findsOneWidget);
      expect(find.text('التحقق من الحساب يتم عبر رقم الهاتف'), findsOneWidget);
      expect(
        find.text(
          'البريد الإلكتروني اختياري ولا يُستخدم لتسجيل الدخول أو التحقق. ارجع إلى تسجيل الدخول برقم هاتفك.',
        ),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('تأكيد الحساب ومتابعة'), findsNothing);
    },
  );
}
