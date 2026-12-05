enum NotificationType {
  recommendation,
  reply,
  reviewLike,
  followRequest,
  followAccepted;

  String get preferenceKey => switch (this) {
        NotificationType.recommendation => 'recommendations',
        NotificationType.reply => 'replies',
        NotificationType.reviewLike => 'reviewLikes',
        NotificationType.followRequest || NotificationType.followAccepted =>
          'follows',
      };

  String get label => switch (this) {
        NotificationType.recommendation => 'Movie recommendations',
        NotificationType.reply => 'Replies to your discussions',
        NotificationType.reviewLike => 'Likes on your reviews',
        NotificationType.followRequest || NotificationType.followAccepted =>
          'Follow activity',
      };

  static NotificationType fromValue(Object? value) => switch (value) {
        'recommendation' => NotificationType.recommendation,
        'reply' => NotificationType.reply,
        'review_like' => NotificationType.reviewLike,
        'follow_request' => NotificationType.followRequest,
        'follow_accepted' => NotificationType.followAccepted,
        _ => NotificationType.followRequest,
      };
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.actorId,
    required this.actorName,
    required this.createdAt,
    required this.isRead,
    this.mediaId,
    this.mediaTitle,
    this.mediaKind,
    this.mediaPosterUrl,
    this.mediaYear,
    this.mediaScore,
    this.targetId,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String body;
  final String actorId;
  final String actorName;
  final DateTime createdAt;
  final bool isRead;
  final String? mediaId;
  final String? mediaTitle;
  final String? mediaKind;
  final String? mediaPosterUrl;
  final int? mediaYear;
  final double? mediaScore;
  final String? targetId;
}

class NotificationPreferences {
  const NotificationPreferences({
    this.recommendations = true,
    this.replies = true,
    this.reviewLikes = true,
    this.follows = true,
  });

  final bool recommendations;
  final bool replies;
  final bool reviewLikes;
  final bool follows;

  bool enabledFor(NotificationType type) => switch (type.preferenceKey) {
        'recommendations' => recommendations,
        'replies' => replies,
        'reviewLikes' => reviewLikes,
        'follows' => follows,
        _ => true,
      };

  NotificationPreferences copyWith({
    bool? recommendations,
    bool? replies,
    bool? reviewLikes,
    bool? follows,
  }) =>
      NotificationPreferences(
        recommendations: recommendations ?? this.recommendations,
        replies: replies ?? this.replies,
        reviewLikes: reviewLikes ?? this.reviewLikes,
        follows: follows ?? this.follows,
      );

  factory NotificationPreferences.fromDocument(Map<String, dynamic>? data) =>
      NotificationPreferences(
        recommendations: data?['recommendations'] as bool? ?? true,
        replies: data?['replies'] as bool? ?? true,
        reviewLikes: data?['reviewLikes'] as bool? ?? true,
        follows: data?['follows'] as bool? ?? true,
      );

  Map<String, bool> toDocument() => {
        'recommendations': recommendations,
        'replies': replies,
        'reviewLikes': reviewLikes,
        'follows': follows,
      };
}
