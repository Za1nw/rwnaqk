import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/models/addresses_state.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/views/addresses_view.dart';

const _address = ShippingAddress(
  id: '1',
  country: 'اليمن',
  city: 'صنعاء',
  postcode: 'حدة',
  address: 'شارع حدة',
  label: 'المنزل',
);

class _TestAddressesNotifier extends AddressesNotifier {
  _TestAddressesNotifier(this.loader);

  final Future<List<ShippingAddress>> Function() loader;

  @override
  AddressesState build() => const AddressesState();

  @override
  Future<List<ShippingAddress>> loadAddresses() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final addresses = await loader();
      state = state.copyWith(addresses: addresses, isLoading: false);
      return addresses;
    } catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.toString());
      rethrow;
    }
  }
}

Widget _screen(_TestAddressesNotifier notifier) {
  return ProviderScope(
    overrides: [addressesProvider.overrideWith(() => notifier)],
    child: const MaterialApp(home: AddressesScreen()),
  );
}

void main() {
  testWidgets('shows addresses after a successful load', (tester) async {
    final notifier = _TestAddressesNotifier(() async => const [_address]);

    await tester.pumpWidget(_screen(notifier));
    await tester.pumpAndSettle();

    expect(find.text('صنعاء، اليمن'), findsOneWidget);
    expect(find.text('تعذر تحميل عناوين التوصيل'), findsNothing);
  });

  testWidgets('shows the empty state only after a successful empty response', (
    tester,
  ) async {
    final notifier = _TestAddressesNotifier(() async => const []);

    await tester.pumpWidget(_screen(notifier));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد عناوين توصيل مسجلة'), findsOneWidget);
    expect(find.text('تعذر تحميل عناوين التوصيل'), findsNothing);
  });

  testWidgets('shows a retryable failure for network errors and recovers', (
    tester,
  ) async {
    var attempts = 0;
    final notifier = _TestAddressesNotifier(() async {
      attempts++;
      if (attempts == 1) throw const NetworkException();
      return const [_address];
    });

    await tester.pumpWidget(_screen(notifier));
    await tester.pumpAndSettle();

    expect(find.text('تعذر تحميل عناوين التوصيل'), findsOneWidget);
    expect(find.text('لا توجد عناوين توصيل مسجلة'), findsNothing);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('صنعاء، اليمن'), findsOneWidget);
    expect(find.text('تعذر تحميل عناوين التوصيل'), findsNothing);
  });

  testWidgets(
    'handles authorization and App Check failures with safe retry UI',
    (tester) async {
      var attempts = 0;
      final notifier = _TestAddressesNotifier(() async {
        attempts++;
        if (attempts == 1) throw const UnauthorizedException();
        if (attempts == 2) throw const AppCheckException(isLocal: true);
        return const [_address];
      });

      await tester.pumpWidget(_screen(notifier));
      await tester.pumpAndSettle();
      expect(find.text('تعذر تحميل عناوين التوصيل'), findsOneWidget);
      expect(find.text('لا توجد عناوين توصيل مسجلة'), findsNothing);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.text('تعذر تحميل عناوين التوصيل'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(attempts, 3);
      expect(find.text('صنعاء، اليمن'), findsOneWidget);
      expect(find.text('انتهت الجلسة، يرجى إعادة تسجيل الدخول'), findsNothing);
      expect(
        find.text('تعذّر التحقق من أمان التطبيق، يرجى إعادة المحاولة'),
        findsNothing,
      );
    },
  );
}
