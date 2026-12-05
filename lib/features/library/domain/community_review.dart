import 'package:cloud_firestore/cloud_firestore.dart';

class CommunityReview {
  const CommunityReview({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.mediaId,
    required this.score,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String mediaId;
  final int score;
  final String comment;
  final DateTime createdAt;

  factory CommunityReview.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final createdAt = data['createdAt'];
    return CommunityReview(
      id: id,
      authorId: data['authorId'] as String? ?? '',
      authorName: data['authorName'] as String? ?? 'Movie fan',
      mediaId: data['mediaId'] as String? ?? '',
      score: (data['rating'] as num?)?.toInt() ?? 0,
      comment: data['comment'] as String? ?? '',
      createdAt: createdAt is Timestamp
          ? createdAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
