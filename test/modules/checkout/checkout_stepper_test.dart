import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/cart/widgets/cart_checkout_stepper.dart';

void main() {
  testWidgets('checkout stepper shows four stages without overflow at 360dp', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 360,
                  child: const CartCheckoutStepper(currentStep: 2),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('السلة'), findsOneWidget);
      expect(find.text('التوصيل'), findsOneWidget);
      expect(find.text('الدفع'), findsOneWidget);
      expect(find.text('التأكيد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
