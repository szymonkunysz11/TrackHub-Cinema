import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/app_notification.dart';
import '../domain/notification_repository.dart';

class FirebaseNotificationRepository implements NotificationRepository {
  FirebaseNotificationRepository({FirebaseFirestore? firestore})
      : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  FirebaseFirestore? _firestoreInstance;
  FirebaseFirestore get _firestore =>
      _firestoreInstance ??=
          _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) =>
      _notifications(userId)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((document) => _fromDocument(document.id, document.data()))
                .toList(growable: false),
          );

  @override
  Stream<NotificationPreferences> watchPreferences(String userId) =>
      _preferences(userId).snapshots().map(
            (snapshot) => NotificationPreferences.fromDocument(
              snapshot.data(),
            ),
          );

  @override
  Future<void> setPreference(
    String userId,
    NotificationType type,
    bool enabled,
  ) =>
      _preferences(userId).set(
        {type.preferenceKey: enabled, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );

  @override
  Future<void> markAsRead(String userId, String notificationId) =>
      _notifications(userId).doc(notificationId).update({'isRead': true});

  @override
  Future<void> savePushToken(String userId, String token) {
    final tokenId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    return _tokens(userId).doc(tokenId).set({
      'token': token,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> removePushToken(String userId, String token) {
    final tokenId = base64Url.encode(utf8.encode(token)).replaceAll('=', '');
    return _tokens(userId).doc(tokenId).delete();
  }

  AppNotification _fromDocument(String id, Map<String, dynamic> data) {
    final timestamp = data['createdAt'];
    return AppNotification(
      id: id,
      type: NotificationType.fromValue(data['type']),
      title: data['title'] as String? ?? 'TrackHub Cinema',
      body: data['body'] as String? ?? '',
      actorId: data['actorId'] as String? ?? '',
      actorName: data['actorName'] as String? ?? 'Movie fan',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : DateTime.now(),
      isRead: data['isRead'] as bool? ?? false,
      mediaId: data['mediaId'] as String?,
      mediaTitle: data['mediaTitle'] as String?,
      mediaKind: data['mediaKind'] as String?,
      mediaPosterUrl: data['mediaPosterUrl'] as String?,
      mediaYear: (data['mediaYear'] as num?)?.toInt(),
      mediaScore: _positiveDouble(data['mediaScore']),
      targetId: data['targetId'] as String?,
    );
  }

  double? _positiveDouble(Object? value) {
    if (value is! num || value <= 0) return null;
    return value.toDouble();
  }

  CollectionReference<Map<String, dynamic>> _notifications(String userId) =>
      _firestore.collection('users').doc(userId).collection('notifications');

  DocumentReference<Map<String, dynamic>> _preferences(String userId) =>
      _firestore
          .collection('users')
          .doc(userId)
          .collection('notificationSettings')
          .doc('preferences');

  CollectionReference<Map<String, dynamic>> _tokens(String userId) =>
      _firestore.collection('users').doc(userId).collection('fcmTokens');
}
