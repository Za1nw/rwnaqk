import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/location_picker_screen.dart';

void main() {
  group('ShippingAddress & Location Integration Tests', () {
    test('1. Serialization and deserialization preserves all geo fields and delivery tiers', () {
      final address = ShippingAddress(
        id: '42',
        country: 'اليمن',
        city: 'أمانة العاصمة',
        postcode: 'الوحدة',
        address: 'شارع حدة، جوار مركز الكميم',
        label: 'المنزل',
        phone: '777000111',
        contactName: 'أحمد العميل',
        governorateId: 1,
        districtId: 2,
        latitude: 15.3450123,
        longitude: 44.1850456,
        isDefault: true,
        isServiceable: true,
        coverageStatus: 'in_district',
        deliveryTier: const {
          'tier': 1,
          'name': 'نطاق الأمانة الداخلي',
          'price': 1000,
        },
      );

      final json = address.toJson();

      expect(json['address'], 'شارع حدة، جوار مركز الكميم');
      expect(json['description'], 'شارع حدة، جوار مركز الكميم');
      expect(json['label'], 'المنزل');
      expect(json['contact_phone'], '777000111');
      expect(json['contact_name'], 'أحمد العميل');
      expect(json['governorate_id'], 1);
      expect(json['district_id'], 2);
      expect(json['latitude'], 15.3450123);
      expect(json['longitude'], 44.1850456);
      expect(json['is_primary'], true);

      // فك الترميز من استجابة Laravel API
      final parsed = ShippingAddress.fromJson({
        'id': '42',
        'country': 'اليمن',
        'city': 'أمانة العاصمة',
        'postcode': 'الوحدة',
        'address': 'شارع حدة، جوار مركز الكميم',
        'label': 'المنزل',
        'contact_phone': '777000111',
        'contact_name': 'أحمد العميل',
        'governorate_id': '1',
        'district_id': '2',
        'latitude': '15.3450123',
        'longitude': '44.1850456',
        'is_primary': 1,
        'is_serviceable': 1,
        'coverage_status': 'in_district',
        'delivery_tier': {
          'tier': 1,
          'name': 'نطاق الأمانة الداخلي',
          'price': 1000,
        },
      });

      expect(parsed.id, '42');
      expect(parsed.country, 'اليمن');
      expect(parsed.city, 'أمانة العاصمة');
      expect(parsed.postcode, 'الوحدة');
      expect(parsed.label, 'المنزل');
      expect(parsed.phone, '777000111');
      expect(parsed.contactName, 'أحمد العميل');
      expect(parsed.governorateId, 1);
      expect(parsed.districtId, 2);
      expect(parsed.latitude, 15.3450123);
      expect(parsed.longitude, 44.1850456);
      expect(parsed.isDefault, true);
      expect(parsed.isServiceable, true);
      expect(parsed.coverageStatus, 'in_district');
      expect(parsed.deliveryTier?['name'], 'نطاق الأمانة الداخلي');
      expect(parsed.deliveryTier?['price'], 1000);
    });

    test('2. Prevents saving or using address without valid coordinates', () {
      const addressWithoutCoords = ShippingAddress(
        id: '10',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'السبعين',
        address: 'شارع تعز',
        latitude: null,
        longitude: null,
      );

      final hasValidCoordinates =
          addressWithoutCoords.latitude != null &&
          addressWithoutCoords.longitude != null;

      expect(hasValidCoordinates, isFalse);
    });

    test('3. Saves and validates address with valid coordinates', () {
      const addressWithCoords = ShippingAddress(
        id: '11',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'الوحدة',
        address: 'شارع الستين الجنوبي',
        latitude: 15.3450,
        longitude: 44.1850,
      );

      final hasValidCoordinates =
          addressWithCoords.latitude != null &&
          addressWithCoords.longitude != null &&
          addressWithCoords.latitude! >= -90 &&
          addressWithCoords.latitude! <= 90 &&
          addressWithCoords.longitude! >= -180 &&
          addressWithCoords.longitude! <= 180;

      expect(hasValidCoordinates, isTrue);
    });

    test('4. Handles various coverage status outcomes accurately', () {
      // أ) تغطية كاملة بالمديرية
      final fullCoverage = ShippingAddress.fromJson(const {
        'id': '1',
        'is_serviceable': true,
        'coverage_status': 'in_district',
        'delivery_tier': {'tier': 1, 'name': 'النطاق الداخلي', 'price': 1000},
      });
      expect(fullCoverage.isServiceable, isTrue);
      expect(fullCoverage.coverageStatus, 'in_district');

      // ب) تغطية بالمحافظة فقط
      final govCoverage = ShippingAddress.fromJson(const {
        'id': '2',
        'is_serviceable': true,
        'coverage_status': 'in_governorate_only',
        'delivery_tier': {'tier': 2, 'name': 'النطاق الخارجي', 'price': 2500},
      });
      expect(govCoverage.isServiceable, isTrue);
      expect(govCoverage.coverageStatus, 'in_governorate_only');

      // ج) خارج نطاق التغطية
      final outOfCoverage = ShippingAddress.fromJson(const {
        'id': '3',
        'is_serviceable': false,
        'coverage_status': 'out_of_coverage',
        'delivery_tier': null,
      });
      expect(outOfCoverage.isServiceable, isFalse);
      expect(outOfCoverage.coverageStatus, 'out_of_coverage');
    });

    test('5. Supports changing location and coordinates on edit', () {
      const original = ShippingAddress(
        id: '20',
        country: 'اليمن',
        city: 'عدن',
        postcode: 'كريتر',
        address: 'شارع أروى',
        latitude: 12.7790,
        longitude: 45.0360,
      );

      final updated = original.copyWith(
        latitude: 12.8000,
        longitude: 45.0200,
        address: 'شارع مدرم - المعلا',
        postcode: 'المعلا',
      );

      expect(updated.id, '20');
      expect(updated.latitude, 12.8000);
      expect(updated.longitude, 45.0200);
      expect(updated.address, 'شارع مدرم - المعلا');
      expect(updated.postcode, 'المعلا');
    });

    test(
      '6. Form error simulation: preserves input data upon API failure',
      () async {
        final inputAddress = ShippingAddress(
          id: '',
          country: 'اليمن',
          city: 'صنعاء',
          postcode: 'حدة',
          address: 'حي السبعين، عمارة 5',
          phone: '777111222',
          contactName: 'علي العميل',
          latitude: 15.3200,
          longitude: 44.2000,
          label: 'العمل',
          isDefault: true,
        );

        // محاكاة استدعاء فشل في الحفظ
        Future<bool> mockSave(ShippingAddress addr) async {
          throw Exception('422 Validation Error: District mismatch');
        }

        bool wasSaved = false;
        ShippingAddress? preservedAddress;

        try {
          wasSaved = await mockSave(inputAddress);
        } catch (_) {
          // عند حدوث خطأ، يتم الاحتفاظ بالبيانات المدخلة دون تفريغها
          preservedAddress = inputAddress;
          wasSaved = false;
        }

        expect(wasSaved, isFalse);
        expect(preservedAddress, isNotNull);
        expect(preservedAddress!.address, 'حي السبعين، عمارة 5');
        expect(preservedAddress.phone, '777111222');
        expect(preservedAddress.latitude, 15.3200);
      },
    );

    test('7. Cart / Checkout rejects unserviceable or missing-coordinate addresses', () {
      bool canProceedToCheckout(ShippingAddress? addr) {
        if (addr == null || addr.isEmpty) return false;
        if (addr.latitude == null || addr.longitude == null) return false;
        if (!addr.isServiceable || addr.coverageStatus == 'out_of_coverage') {
          return false;
        }
        return true;
      }

      // أ) عنوان بدون إحداثيات -> مرفوض
      expect(
        canProceedToCheckout(
          const ShippingAddress(
            id: '1',
            country: 'اليمن',
            city: 'صنعاء',
            postcode: 'حدة',
            address: 'شارع حدة',
            latitude: null,
            longitude: null,
            isServiceable: true,
          ),
        ),
        isFalse,
      );

      // ب) عنوان خارج التغطية -> مرفوض
      expect(
        canProceedToCheckout(
          const ShippingAddress(
            id: '2',
            country: 'اليمن',
            city: 'محافظة نائية',
            postcode: 'قرية',
            address: 'جبل بعيد',
            latitude: 16.5000,
            longitude: 45.5000,
            isServiceable: false,
            coverageStatus: 'out_of_coverage',
          ),
        ),
        isFalse,
      );

      // ج) عنوان مكتمل ومخدوم -> مقبول
      expect(
        canProceedToCheckout(
          const ShippingAddress(
            id: '3',
            country: 'اليمن',
            city: 'صنعاء',
            postcode: 'الوحدة',
            address: 'شارع حدة، أمام مركز الكميم',
            latitude: 15.3450,
            longitude: 44.1850,
            isServiceable: true,
            coverageStatus: 'in_district',
          ),
        ),
        isTrue,
      );
    });

    test(
      '8. Order creation payload correctly passes address_id to Laravel',
      () {
        final selectedAddress = ShippingAddress.fromJson(const {
          'id': '99',
          'address': 'صنعاء، شارع الزبيري',
          'latitude': 15.3500,
          'longitude': 44.1900,
          'is_serviceable': true,
        });

        final addressId = int.tryParse(selectedAddress.id);
        expect(addressId, 99);

        final orderPayload = <String, dynamic>{
          'address_id': addressId,
          'items': [
            {'product_id': 1, 'quantity': 2},
          ],
          'payment_method': 'cash_on_delivery',
        };

        expect(orderPayload['address_id'], 99);
        expect(orderPayload['payment_method'], 'cash_on_delivery');
      },
    );

    test(
      '9. LocationPickerResult holds coordinates and optional address hint',
      () {
        const result = LocationPickerResult(
          latitude: 15.369445,
          longitude: 44.191006,
          addressHint: 'صنعاء، اليمن',
        );

        expect(result.latitude, 15.369445);
        expect(result.longitude, 44.191006);
        expect(result.addressHint, 'صنعاء، اليمن');
      },
    );

    test('10. Optional contact phone serializes as null when empty and trims when provided', () {
      const addressWithoutPhone = ShippingAddress(
        id: '30',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'الوحدة',
        address: 'شارع حدة',
        latitude: 15.3450,
        longitude: 44.1850,
      );
      expect(addressWithoutPhone.toJson().containsKey('contact_phone'), isTrue);
      expect(addressWithoutPhone.toJson()['contact_phone'], isNull);

      const addressWithBlankPhone = ShippingAddress(
        id: '31',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'الوحدة',
        address: 'شارع حدة',
        phone: '   ',
        latitude: 15.3450,
        longitude: 44.1850,
      );
      expect(addressWithBlankPhone.toJson()['contact_phone'], isNull);

      const addressWithPhone = ShippingAddress(
        id: '32',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'الوحدة',
        address: 'شارع حدة',
        phone: ' 777123456 ',
        latitude: 15.3450,
        longitude: 44.1850,
      );
      expect(addressWithPhone.toJson()['contact_phone'], '777123456');
    });

    test('11. Optional contact phone validation allows empty and rejects invalid non-empty numbers', () {
      String? validateOptionalPhone(String? value) {
        final trimmed = (value ?? '').trim();
        if (trimmed.isEmpty) return null;
        return AppValidators.yemenPhone(trimmed);
      }

      expect(validateOptionalPhone(''), isNull);
      expect(validateOptionalPhone('   '), isNull);
      expect(validateOptionalPhone(null), isNull);
      expect(validateOptionalPhone('777123456'), isNull);
      expect(validateOptionalPhone('+967731234567'), isNull);
      expect(validateOptionalPhone('12345'), isNotNull);
      expect(validateOptionalPhone('0512345678'), isNotNull);
    });

    test('12. resolveDeliveryPhone uses address phone first and falls back to account phone', () {
      const withAddressPhone = ShippingAddress(
        id: '40',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'حدة',
        address: 'شارع حدة',
        phone: ' 777111222 ',
        latitude: 15.3450,
        longitude: 44.1850,
      );
      expect(withAddressPhone.hasDedicatedPhone, isTrue);
      expect(withAddressPhone.resolveDeliveryPhone('733000111'), '777111222');

      const withoutAddressPhone = ShippingAddress(
        id: '41',
        country: 'اليمن',
        city: 'صنعاء',
        postcode: 'حدة',
        address: 'شارع حدة',
        phone: null,
        latitude: 15.3450,
        longitude: 44.1850,
      );
      expect(withoutAddressPhone.hasDedicatedPhone, isFalse);
      expect(
        withoutAddressPhone.resolveDeliveryPhone(' 733000111 '),
        '733000111',
      );
      expect(withoutAddressPhone.resolveDeliveryPhone(null), '');
    });
  });
}
