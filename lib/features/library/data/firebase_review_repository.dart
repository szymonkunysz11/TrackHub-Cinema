import 'package:cloud_firestore/cloud_firestore.dart';

import '../../catalog/domain/media_item.dart';
import '../domain/community_review.dart';
import '../domain/review_repository.dart';
import '../domain/user_review.dart';

class FirebaseReviewRepository implements ReviewRepository {
  FirebaseReviewRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<Map<String, UserReview>> watchUserReviews(String userId) {
    return _firestore
        .collection('reviews')
        .where('authorId', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) => {
            for (final document in snapshot.docs)
              document.data()['mediaId'] as String: UserReview(
                score: (document.data()['rating'] as num).toInt(),
                comment: document.data()['comment'] as String? ?? '',
              ),
          },
        );
  }

  @override
  Stream<List<CommunityReview>> watchMediaReviews(String mediaId) =>
        _firestore
            .collection('reviews')
            .where('mediaId', isEqualTo: mediaId)
            .snapshots()
            .map(
              (snapshot) => snapshot.docs
                  .map(
                    (document) => CommunityReview.fromDocument(
                      document.id,
                      document.data(),
                    ),
                  )
                  .toList(growable: false),
            );

  @override
  Future<void> saveReview({
    required String userId,
    required String authorName,
    required MediaItem item,
    required UserReview review,
  }) async {
    if (review.score < 1 || review.score > 10) {
      throw ArgumentError.value(review.score, 'score', 'Must be 1 through 10.');
    }

    final reviewId = '${userId}_${item.id}';
    final document = _firestore.collection('reviews').doc(reviewId);
    final existing = await document.get();
    final now = FieldValue.serverTimestamp();
    await document.set(
      {
        'authorId': userId,
        'authorName': authorName,
        'mediaId': item.id,
        'rating': review.score,
        'comment': review.comment,
        'spoiler': false,
        if (!existing.exists) 'createdAt': now,
        'updatedAt': now,
      },
      SetOptions(merge: true),
    );
  }
}
