import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/services/auth/models/auth_session_state.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/views/settings_view.dart';
import 'package:rwnaqk_frontend/modules/support/views/help_center_view.dart';
import 'package:rwnaqk_frontend/modules/support/views/social_media_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final testCustomer = CustomerModel(
    id: 10,
    firstName: 'أحمد',
    lastName: 'يحيى',
    fullName: 'أحمد يحيى',
    email: 'ahmed@rawnaqk.com',
    mobile: '771508902',
    phoneVerifiedAt: DateTime.now(),
  );

  Widget buildSettingsApp() {
    return ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(
          () => _StubAuthSessionNotifier(
            AuthSessionState(
              status: AuthSessionStatus.authenticated,
              token: 'valid_token',
              customer: testCustomer,
            ),
          ),
        ),
        notificationPermissionProvider.overrideWith((ref) async => false),
      ],
      child: const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: SettingsScreen(),
        ),
      ),
    );
  }

  group('Settings & Support Responsive Layout Tests', () {
    testWidgets('SettingsScreen uses 2-column layout on tablet (1024x900)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1024, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings_wide_layout')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen uses single-column layout on phone (390x844)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSettingsApp());
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('settings_wide_layout')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'SocialMediaScreen uses 4 columns on tablet (1024x900) and 2 on phone (390x844)',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: SocialMediaScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final tabletGrid = tester.widget<GridView>(find.byType(GridView));
        final tabletDelegate =
            tabletGrid.gridDelegate
                as SliverGridDelegateWithFixedCrossAxisCount;
        expect(tabletDelegate.crossAxisCount, 4);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();

        final phoneGrid = tester.widget<GridView>(find.byType(GridView));
        final phoneDelegate =
            phoneGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(phoneDelegate.crossAxisCount, 2);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HelpCenterScreen (AppSectionedPage) constrains content width <= 960 on tablet',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: HelpCenterScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final columnSize = tester.getSize(find.byType(Column).first);
        expect(columnSize.width, lessThanOrEqualTo(960));
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _StubAuthSessionNotifier extends AuthSessionNotifier {
  final AuthSessionState _initial;
  _StubAuthSessionNotifier(this._initial);

  @override
  AuthSessionState build() => _initial;
}
