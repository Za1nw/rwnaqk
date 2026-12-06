import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// معالج إشعارات الخلفية والتطبيق مغلق
/// يجب أن يكون دالة حرة على مستوى الملف وموسومة بـ @pragma('vm:entry-point')
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // تم التهيئة مسبقاً
  }
  debugPrint('[FCM-Background] Message received.');
}

/// خدمة إدارة الإشعارات الفورية Firebase Cloud Messaging (FCM)
/// مصممة للربط مع سيرفر الباك إند المخصص (Laravel) لإرسال واستقبال التوكن
class FirebaseMessagingService {
  static const MethodChannel _notificationSettingsChannel = MethodChannel(
    'com.rwnaqk.app/notification_settings',
  );

  FirebaseMessagingService([this._messaging]);

  static FirebaseMessagingService? _instance;

  static FirebaseMessagingService get instance =>
      _instance ??= FirebaseMessagingService();

  @visibleForTesting
  static set instance(FirebaseMessagingService value) => _instance = value;

  final FirebaseMessaging? _messaging;

  FirebaseMessaging get messaging => _messaging ?? FirebaseMessaging.instance;

  StreamSubscription<RemoteMessage>? _onMessageSubscription;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;

  /// دالة اختيارية يتم استدعاؤها لمزامنة التوكن مع سيرفر الباك إند
  Future<void> Function(String token)? _backendTokenSyncCallback;

  /// تعيين دالة مزامنة التوكن مع سيرفر الباك إند
  void registerBackendTokenSync(Future<void> Function(String token) syncFn) {
    _backendTokenSyncCallback = syncFn;
  }

  /// تهيئة إعدادات FCM والاستماع للأحداث بطريقة غير معطلة للواجهة
  Future<void> initialize() async {
    // 1. تسجيل معالج إشعارات الخلفية
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } catch (e) {
      debugPrint('[FCM] Error setting background handler: $e');
    }

    // 2. إعداد خيارات عرض الإشعارات في الواجهة الأمامية
    try {
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('[FCM] Error setting foreground options: $e');
    }

    // 3. الاستماع لإشعارات التطبيق أثناء فتحه (Foreground)
    _onMessageSubscription = FirebaseMessaging.onMessage.listen(
      _handleForegroundMessage,
    );

    // 4. الاستماع للنقر على الإشعار وفتح التطبيق من الخلفية
    _onMessageOpenedAppSubscription =
        FirebaseMessaging.onMessageOpenedApp.listen(
      _handleNotificationClick,
    );

    // 5. التحقق مما إذا كان فتح التطبيق لأول مرة قد تم عن طريق إشعار
    try {
      final initialMessage = await messaging
          .getInitialMessage()
          .timeout(const Duration(seconds: 3));
      if (initialMessage != null) {
        _handleNotificationClick(initialMessage);
      }
    } catch (e) {
      debugPrint('[FCM] getInitialMessage warning: $e');
    }

    // 6. الاستماع لتحديث التوكن عبر onRegistered
    _tokenRefreshSubscription = messaging.onRegistered.listen((token) {
      debugPrint('[FCM] Registration token refreshed.');
      _syncTokenWithBackend(token);
    });

    // التسجيل وجلب/تحديث FCM Token مستقلان عن إذن عرض الإشعارات.
    // طلب الإذن المجدول بعد ظهور أول إطار مستقل عن تسجيل FCM Token.
    unawaited(_registerAndSyncToken());
  }

  /// يسجل الجهاز في FCM عند بدء التطبيق حتى يبقى التوكن متاحًا للخدمة الخلفية.
  /// لا يعتمد التسجيل على منح إذن الإشعارات.
  Future<void> _registerAndSyncToken() async {
    try {
      await messaging.register().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[FCM] Register failed, trying legacy token: $e');
      try {
        // ignore: deprecated_member_use
        final legacyToken = await messaging.getToken().timeout(const Duration(seconds: 5));
        if (legacyToken != null) {
          await _syncTokenWithBackend(legacyToken);
        }
      } catch (e2) {
        debugPrint('[FCM] Legacy token fetch warning: $e2');
      }
    }
  }

  /// يعيد حالة إذن الإشعارات الفعلية في النظام.
  Future<bool> areNotificationsEnabled() async {
    final settings = await messaging.getNotificationSettings().timeout(
      const Duration(seconds: 5),
    );
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// يطلب الإذن تلقائيًا مرة واحدة بعد بدء الواجهة، مع احترام أي قرار محفوظ.
  Future<void> requestNotificationPermissionOnFirstLaunch() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final promptHandled =
          preferences.getBool(
            LocalStorageKeys.notificationPermissionPromptHandled,
          ) ??
          false;
      if (promptHandled) return;

      if (await areNotificationsEnabled()) {
        await _rememberNotificationPermissionDecision();
        return;
      }

      await requestNotificationPermissions();
    } catch (error) {
      // لا نحفظ القرار عند فشل الطلب حتى يعاد التحقق في تشغيل لاحق.
      debugPrint(
        '[FCM] First-launch notification permission request failed: $error',
      );
    }
  }

  /// طلب صلاحية استقبال الإشعارات
  Future<NotificationSettings> requestNotificationPermissions() async {
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
      debugPrint('[FCM] Permission status: ${settings.authorizationStatus}');
      await _rememberNotificationPermissionDecision();
      return settings;
    } catch (e) {
      debugPrint('[FCM] Error requesting permissions: $e');
      rethrow;
    }
  }

  Future<void> _rememberNotificationPermissionDecision() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(
        LocalStorageKeys.notificationPermissionPromptHandled,
        true,
      );
      if (!saved) {
        debugPrint('[FCM] Could not persist notification permission decision.');
      }
    } catch (error) {
      // الإذن تغيّر بالفعل؛ تعذر حفظ علامة التذكّر فقط.
      debugPrint(
        '[FCM] Could not persist notification permission decision: $error',
      );
    }
  }

  /// يفتح صفحة إعدادات إشعارات التطبيق كي يستطيع العميل إيقافها من النظام.
  Future<void> openAppNotificationSettings() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _notificationSettingsChannel.invokeMethod<void>(
        'openAppNotificationSettings',
      );
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final opened = await launchUrl(
        Uri.parse('app-settings:'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw StateError('Could not open notification settings.');
      }
      return;
    }

    throw UnsupportedError(
      'Notification settings are not available on this platform.',
    );
  }

  /// جلب توكن الجهاز الحالي
  Future<String?> getDeviceToken() async {
    try {
      // ignore: deprecated_member_use
      final token = await messaging.getToken().timeout(const Duration(seconds: 5));
      debugPrint('[FCM] Device token retrieved.');
      return token;
    } catch (e) {
      debugPrint('[FCM] Failed to retrieve device token: $e');
      return null;
    }
  }

  /// حذف توكن الجهاز / إلغاء التسجيل (عند تسجيل الخروج مثلاً)
  Future<void> deleteToken() async {
    try {
      // ignore: deprecated_member_use
      await messaging.deleteToken().timeout(const Duration(seconds: 5));
      debugPrint('[FCM] Device token deleted');
    } catch (e) {
      debugPrint('[FCM] Failed to delete token: $e');
    }
  }

  /// الاشتراك في موضوع محدد (Topic) مثل العروض أو الإعلانات العامة
  Future<void> subscribeToTopic(String topic) async {
    try {
      await messaging.subscribeToTopic(topic).timeout(const Duration(seconds: 5));
      debugPrint('[FCM] Subscribed to topic: $topic');
    } catch (e) {
      debugPrint('[FCM] Failed to subscribe to topic $topic: $e');
    }
  }

  /// إلغاء الاشتراك في موضوع محدد
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await messaging.unsubscribeFromTopic(topic).timeout(const Duration(seconds: 5));
      debugPrint('[FCM] Unsubscribed from topic: $topic');
    } catch (e) {
      debugPrint('[FCM] Failed to unsubscribe from topic $topic: $e');
    }
  }

  /// معالجة وصول إشعار والتطبيق في الواجهة الأمامية
  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[FCM-Foreground] Notification received.');
  }

  /// معالجة النقر على الإشعار للتوجيه إلى الصفحة المناسبة
  void _handleNotificationClick(RemoteMessage message) {
    debugPrint('[FCM-Click] Notification opened.');

    final route = message.data['route']?.toString();
    if (route != null && route.isNotEmpty) {
      AppNav.toNamed(route, arguments: message.data['arguments']);
    }
  }

  /// مزامنة التوكن مع سيرفر الباك إند
  Future<void> _syncTokenWithBackend(String token) async {
    if (_backendTokenSyncCallback == null) return;
    try {
      await _backendTokenSyncCallback!(token);
      debugPrint('[FCM] Successfully synced token with backend');
    } catch (e) {
      debugPrint('[FCM] Backend token sync error: $e');
    }
  }

  /// إيقاف الاشتراكات عند الإغلاق
  void dispose() {
    _onMessageSubscription?.cancel();
    _onMessageOpenedAppSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
  }
}
