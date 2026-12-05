import 'app_notification.dart';

abstract interface class NotificationRepository {
  Stream<List<AppNotification>> watchNotifications(String userId);

  Stream<NotificationPreferences> watchPreferences(String userId);

  Future<void> setPreference(
    String userId,
    NotificationType type,
    bool enabled,
  );

  Future<void> markAsRead(String userId, String notificationId);

  Future<void> savePushToken(String userId, String token);

  Future<void> removePushToken(String userId, String token);
}
