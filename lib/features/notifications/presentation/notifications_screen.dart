import 'package:flutter/material.dart';

import '../../../shared/firestore_error_message.dart';
import '../domain/app_notification.dart';
import '../domain/notification_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    required this.userId,
    required this.repository,
    required this.onOpenNotification,
    super.key,
  });

  final String userId;
  final NotificationRepository repository;
  final ValueChanged<AppNotification> onOpenNotification;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: StreamBuilder<List<AppNotification>>(
          stream: repository.watchNotifications(userId),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    firestoreReadErrorMessage(
                      snapshot.error!,
                      contentType: 'notifications',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final notifications = snapshot.data!;
            if (notifications.isEmpty) {
              return const Center(
                child: Text('You have no notifications yet.'),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return Card(
                  color: notification.isRead
                      ? null
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListTile(
                    leading: notification.type ==
                                NotificationType.recommendation &&
                            notification.mediaPosterUrl?.isNotEmpty == true
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.network(
                              notification.mediaPosterUrl!,
                              width: 52,
                              height: 76,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => SizedBox(
                                width: 52,
                                height: 76,
                                child: Icon(_iconFor(notification.type)),
                              ),
                            ),
                          )
                        : Icon(_iconFor(notification.type)),
                    title: Text(
                      notification.type ==
                                  NotificationType.recommendation &&
                              notification.mediaTitle?.isNotEmpty == true
                          ? notification.mediaTitle!
                          : notification.title,
                    ),
                    subtitle: Text(
                      [
                        notification.body,
                        if (notification.type ==
                                NotificationType.recommendation &&
                            notification.mediaYear != null)
                          '${notification.mediaYear}',
                        if (notification.type ==
                                NotificationType.recommendation &&
                            notification.mediaScore != null)
                          'TMDB ${notification.mediaScore!.toStringAsFixed(1)}/10',
                        _formatDate(notification.createdAt),
                      ].join(' · '),
                    ),
                    isThreeLine: true,
                    trailing: notification.isRead
                        ? null
                        : Icon(
                            Icons.circle,
                            size: 10,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    onTap: () async {
                      if (!notification.isRead) {
                        try {
                          await repository.markAsRead(userId, notification.id);
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Could not update this notification.'),
                              ),
                            );
                          }
                        }
                      }
                      if (context.mounted) onOpenNotification(notification);
                    },
                  ),
                );
              },
            );
          },
        ),
      );
}

class NotificationPreferencesCard extends StatelessWidget {
  const NotificationPreferencesCard({
    required this.userId,
    required this.repository,
    super.key,
  });

  final String userId;
  final NotificationRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<NotificationPreferences>(
        stream: repository.watchPreferences(userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Card(
              child: ListTile(
                leading: Icon(Icons.error_outline),
                title: Text(
                  firestoreReadErrorMessage(
                    snapshot.error!,
                    contentType: 'notification settings',
                  ),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: LinearProgressIndicator(),
              ),
            );
          }
          final preferences = snapshot.data!;
          return Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.notifications_active_outlined),
                  title: Text('Push notification settings'),
                  subtitle:
                      Text('Choose which alerts may appear on your device.'),
                ),
                for (final type in NotificationType.values)
                  SwitchListTile(
                    title: Text(type.label),
                    value: preferences.enabledFor(type),
                    onChanged: (enabled) async {
                      try {
                        await repository.setPreference(
                          userId,
                          type,
                          enabled,
                        );
                      } catch (error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content:
                                  Text('Could not save notification settings.'),
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
          );
        },
      );
}

IconData _iconFor(NotificationType type) => switch (type) {
      NotificationType.recommendation => Icons.movie_filter_outlined,
      NotificationType.reply => Icons.reply_outlined,
      NotificationType.reviewLike => Icons.thumb_up_alt_outlined,
      NotificationType.followRequest ||
      NotificationType.followAccepted =>
        Icons.person_add_alt_outlined,
    };

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final datePart =
      '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  final timePart =
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  return '$datePart · $timePart';
}
