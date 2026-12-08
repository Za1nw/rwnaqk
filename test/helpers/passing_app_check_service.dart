import 'package:rwnaqk_frontend/core/services/firebase/firebase_app_check_service.dart';

/// App Check test double for tests that exercise API contracts, not Firebase.
class PassingAppCheckService extends FirebaseAppCheckService {
  @override
  Future<String?> getToken({bool forceRefresh = false}) async =>
      'test-app-check-token';
}
