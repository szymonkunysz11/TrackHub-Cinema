import 'media_recommendation.dart';

class FriendRecommendation {
  const FriendRecommendation({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.media,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String senderName;
  final MediaRecommendation media;
  final DateTime? createdAt;
}
