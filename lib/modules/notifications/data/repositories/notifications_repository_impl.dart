import 'package:rwnaqk_frontend/core/network/api_client.dart';

import '../notification_endpoints.dart';
import '../models/app_notification_item.dart';
import 'notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(this.api);
  final ApiClient api;
  @override
  Future<NotificationsPage> list({int page = 1}) async {
    final response = await api.get<Map<String, dynamic>>(
      NotificationEndpoints.notifications,
      queryParameters: {'page': page},
    );
    return NotificationsPage.fromJson(response.data!);
  }

  @override
  Future<AppNotificationItem> get(int id) async {
    final response = await api.get<Map<String, dynamic>>(
      NotificationEndpoints.details(id),
    );
    return AppNotificationItem.fromJson(
      Map<String, dynamic>.from(response.data!['data'] as Map),
    );
  }

  @override
  Future<void> markRead(int id) async {
    await api.post<dynamic>(NotificationEndpoints.read(id));
  }

  @override
  Future<void> markAllRead() async {
    await api.post<dynamic>(NotificationEndpoints.readAll);
  }

  @override
  Future<void> registerToken(String token, String platform) async {
    await api.post<dynamic>(
      NotificationEndpoints.token,
      data: {'token': token, 'platform': platform},
    );
  }

  @override
  Future<void> removeToken(String token) async {
    await api.delete<dynamic>(
      NotificationEndpoints.token,
      data: {'token': token},
    );
  }

  @override
  Future<void> syncCartReminder({required bool hasItems}) async {
    await api.put<dynamic>(
      NotificationEndpoints.cartReminder,
      data: {'has_items': hasItems},
    );
  }
}
