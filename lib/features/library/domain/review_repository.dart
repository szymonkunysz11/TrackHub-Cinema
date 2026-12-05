import '../../catalog/domain/media_item.dart';
import 'community_review.dart';
import 'user_review.dart';

abstract interface class ReviewRepository {
  Stream<Map<String, UserReview>> watchUserReviews(String userId);

  Stream<List<CommunityReview>> watchMediaReviews(String mediaId);

  Future<void> saveReview({
    required String userId,
    required String authorName,
    required MediaItem item,
    required UserReview review,
  });
}
