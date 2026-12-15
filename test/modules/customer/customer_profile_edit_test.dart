import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/views/edit_profile_view.dart';

void main() {
  test('CustomerModel parses and serializes date_of_birth and gender', () {
    final model = CustomerModel.fromJson(<String, dynamic>{
      'id': 7,
      'first_name': 'أحمد',
      'last_name': 'محمد',
      'full_name': 'أحمد محمد',
      'email': 'ahmed@example.com',
      'phone': '+967777123456',
      'gender': 'male',
      'date_of_birth': '1998-05-14',
    });

    expect(model.firstName, 'أحمد');
    expect(model.lastName, 'محمد');
    expect(model.displayName, 'أحمد محمد');
    expect(model.gender, 'male');
    expect(model.dateOfBirth, '1998-05-14');

    final updated = model.copyWith(
      gender: 'female',
      dateOfBirth: '1999-01-20',
    );
    expect(updated.gender, 'female');
    expect(updated.dateOfBirth, '1999-01-20');
    expect(updated.toJson()['date_of_birth'], '1999-01-20');
    expect(updated.toJson()['gender'], 'female');
  });

  testWidgets('EditProfileScreen renders phone as read-only without a text input', (
    tester,
  ) async {
    const customer = CustomerModel(
      id: 7,
      firstName: 'أحمد',
      lastName: 'محمد',
      fullName: 'أحمد محمد',
      email: 'ahmed@example.com',
      mobile: '+967777123456',
      gender: 'male',
    );

    final container = ProviderContainer(
      overrides: [currentCustomerProvider.overrideWithValue(customer)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: EditProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+967777123456'), findsOneWidget);
    // Only firstName, lastName, and email are TextFields (3 total); phone has no input field.
    expect(find.byType(TextField), findsNWidgets(3));
    expect(
      find.descendant(
        of: find.byType(TextField),
        matching: find.text('+967777123456'),
      ),
      findsNothing,
    );
  });
}
