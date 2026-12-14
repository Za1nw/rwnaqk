import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';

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
}
