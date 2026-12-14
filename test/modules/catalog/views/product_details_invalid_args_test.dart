import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/product_details_view.dart';

void main() {
  testWidgets(
    'ProductDetailsScreen shows AppEmptyState and back button when arguments are null',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: ProductDetailsScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(Tk.commonNotFound.tr), findsAtLeastNWidgets(1));
      expect(find.text(Tk.commonBack.tr), findsOneWidget);
    },
  );

  testWidgets(
    'ProductDetailsScreen shows AppEmptyState when map arguments lack a valid product id',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              settings: const RouteSettings(arguments: {'id': '   '}),
              builder: (_) => const ProductDetailsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text(Tk.commonNotFound.tr), findsAtLeastNWidgets(1));
      expect(find.text(Tk.commonBack.tr), findsOneWidget);
    },
  );
}
