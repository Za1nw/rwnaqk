import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_analytics_service.dart';
import 'firebase_app_check_service.dart';
import 'firebase_messaging_service.dart';

/// حالة إذن الإشعارات كما يراها نظام التشغيل.
final notificationPermissionProvider = FutureProvider<bool>((ref) {
  return ref.watch(firebaseMessagingServiceProvider).areNotificationsEnabled();
});

/// مزود خدمة تحليلات Firebase
final firebaseAnalyticsServiceProvider = Provider<FirebaseAnalyticsService>((ref) {
  return FirebaseAnalyticsService.instance;
});

/// مزود خدمة الإشعارات FCM
final firebaseMessagingServiceProvider = Provider<FirebaseMessagingService>((ref) {
  return FirebaseMessagingService.instance;
});

/// مزود خدمة التحقق من سلامة التطبيق App Check
final firebaseAppCheckServiceProvider = Provider<FirebaseAppCheckService>((ref) {
  return FirebaseAppCheckService.instance;
});
