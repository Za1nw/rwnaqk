import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/network/api_exceptions.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/api_error_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiErrorUtils Unit Tests', () {
    test('extracts invalid credentials message when Laravel returns auth.failed in 422', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
          statusCode: 422,
          data: {
            'message': 'These credentials do not match our records.',
            'errors': {
              'email': ['These credentials do not match our records.'],
            },
          },
        ),
        type: DioExceptionType.badResponse,
      );

      final message = ApiErrorUtils.toMessage(dioException);
      expect(message, Tk.loginInvalidCredentials.tr);
      expect(message, contains('البريد الإلكتروني أو كلمة المرور غير صحيحة'));
    });

    test('extracts Arabic auth.failed message from Arabic Laravel response', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
          statusCode: 422,
          data: {
            'message': 'بيانات الاعتماد هذه غير متطابقة مع سجلاتنا.',
            'errors': {
              'email': ['بيانات الاعتماد هذه غير متطابقة مع سجلاتنا.'],
            },
          },
        ),
        type: DioExceptionType.badResponse,
      );

      final message = ApiErrorUtils.toMessage(dioException);
      expect(message, Tk.loginInvalidCredentials.tr);
    });

    test('extracts invalid credentials from ValidationException with email error', () {
      const valException = ValidationException(
        message: 'The given data was invalid.',
        errors: {
          'email': ['auth.failed'],
        },
      );

      final message = ApiErrorUtils.toMessage(valException);
      expect(message, Tk.loginInvalidCredentials.tr);
    });

    test('extracts specific field validation error when not credentials failure', () {
      const valException = ValidationException(
        message: 'The given data was invalid.',
        errors: {
          'phone': ['رقم الهاتف المدخل غير صالح'],
        },
      );

      final message = ApiErrorUtils.toMessage(valException);
      expect(message, 'رقم الهاتف المدخل غير صالح');
    });

    test('extracts AccountBannedException message accurately', () {
      const bannedException = AccountBannedException(
        message: 'تم حظر حسابك. يرجى التواصل مع إدارة المتجر لمزيد من التفاصيل.',
      );

      final message = ApiErrorUtils.toMessage(bannedException);
      expect(message, contains('تم حظر حسابك'));
    });

    test('extracts NetworkException message accurately', () {
      final networkError = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
        type: DioExceptionType.connectionError,
      );

      final message = ApiErrorUtils.toMessage(networkError);
      expect(message, Tk.commonNetworkError.tr);
    });

    test('extracts TimeoutException message accurately', () {
      final timeoutError = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/auth/login'),
        type: DioExceptionType.connectionTimeout,
      );

      final message = ApiErrorUtils.toMessage(timeoutError);
      expect(message, Tk.commonTimeoutError.tr);
    });

    test('redacts raw SQLSTATE 500 DioException message from Laravel debug responses', () {
      final sqlLeakError = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/payment-methods'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/customer/payment-methods'),
          statusCode: 500,
          data: {
            'message':
                "SQLSTATE[42S02]: Base table or view not found: 1146 Table 'rwnaqk.wallet_payment_accounts' doesn't exist (SQL: select * from `wallet_payment_accounts`)",
          },
        ),
        type: DioExceptionType.badResponse,
      );

      final message = ApiErrorUtils.toMessage(sqlLeakError);
      expect(message, Tk.commonServerError.tr);
      expect(message, isNot(contains('SQLSTATE')));
      expect(message, isNot(contains('wallet_payment_accounts')));
      expect(message, isNot(contains('select * from')));
    });

    test('redacts ServerException carrying internal SQL message even inside DioException', () {
      final wrappedServerError = DioException(
        requestOptions: RequestOptions(path: '/api/v1/customer/payment-methods'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/customer/payment-methods'),
          statusCode: 500,
        ),
        error: const ServerException(
          statusCode: 500,
          message:
              "SQLSTATE[42S02]: Base table or view not found: 1146 Table 'rwnaqk.wallet_payment_accounts' doesn't exist",
        ),
        type: DioExceptionType.badResponse,
      );

      final message = ApiErrorUtils.toMessage(wrappedServerError);
      expect(message, Tk.commonServerError.tr);
      expect(message, isNot(contains('SQLSTATE')));
    });

    test('maps direct 503 ServerException to service unavailable without leaking stack trace', () {
      const serviceDown = ServerException(
        statusCode: 503,
        message: 'Stack trace: FatalError in /var/www/app.php on line 42',
      );

      final message = ApiErrorUtils.toMessage(serviceDown);
      expect(message, Tk.commonServiceUnavailable.tr);
      expect(message, isNot(contains('Stack trace')));
      expect(message, isNot(contains('.php on line')));
    });
  });
}

