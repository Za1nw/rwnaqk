import 'dart:convert';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.uuid,
    required this.type,
    required this.title,
    required this.body,
    required this.scope,
    required this.payload,
    this.customerId,
    this.imageUrl,
    this.createdAt,
    this.isRead = false,
  });

  final int id;
  final String uuid, type, title, body, scope;
  final String? customerId, imageUrl;
  final Map<String, dynamic> payload;
  final DateTime? createdAt;
  final bool isRead;

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    final payload = rawPayload is String ? jsonDecode(rawPayload) : rawPayload;
    final id = int.tryParse('${json['id'] ?? json['notification_id']}');
    final uuid = (json['uuid'] ?? json['notification_uuid'])?.toString() ?? '';
    if (id == null || id <= 0 || uuid.isEmpty) {
      throw const FormatException('Invalid notification identity');
    }
    return AppNotificationItem(
      id: id,
      uuid: uuid,
      type: json['type']?.toString() ?? 'general',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      scope: json['scope']?.toString() ?? 'personal',
      customerId: json['customer_id']?.toString(),
      imageUrl: json['image_url']?.toString(),
      payload: Map.unmodifiable(
        payload is Map
            ? Map<String, dynamic>.from(payload)
            : <String, dynamic>{},
      ),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
      isRead: json['is_read'] == true || json['is_read'] == 1,
    );
  }
}

class NotificationsPage {
  const NotificationsPage({
    this.items = const [],
    this.page = 1,
    this.lastPage = 1,
    this.unreadCount = 0,
  });
  final List<AppNotificationItem> items;
  final int page, lastPage, unreadCount;
  factory NotificationsPage.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['meta'];
    final meta = rawMeta is Map
        ? Map<String, dynamic>.from(rawMeta)
        : const <String, dynamic>{};
    final rawData = json['data'];
    final list = rawData is List ? rawData : const <dynamic>[];
    int parseInt(Object? value, int fallback) =>
        value is int ? value : int.tryParse(value?.toString() ?? '') ?? fallback;
    return NotificationsPage(
      items: List.unmodifiable(
        list.whereType<Map>().map(
          (e) => AppNotificationItem.fromJson(Map<String, dynamic>.from(e)),
        ),
      ),
      page: parseInt(meta['current_page'], 1),
      lastPage: parseInt(meta['last_page'], 1),
      unreadCount: parseInt(meta['unread_count'], 0),
    );
  }
}
