import '../models/app_notification_item.dart';

abstract interface class NotificationsRepository {
  Future<NotificationsPage> list({int page = 1});
  Future<AppNotificationItem> get(int id);
  Future<void> markRead(int id);
  Future<void> markAllRead();
  Future<void> registerToken(String token, String platform);
  Future<void> removeToken(String token);
  Future<void> syncCartReminder({required bool hasItems});
}
