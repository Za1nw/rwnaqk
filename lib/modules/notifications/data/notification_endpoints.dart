abstract final class NotificationEndpoints {
  static const notifications = '/api/v1/customer/notifications';
  static const token = '/api/v1/customer/fcm-token';
  static String details(int id) => '$notifications/$id';
  static String read(int id) => '$notifications/$id/read';
  static const readAll = '$notifications/read-all';
  static const cartReminder = '/api/v1/customer/cart/reminder';
}
