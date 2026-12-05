import 'social_profile.dart';
import 'friend_recommendation.dart';
import 'media_recommendation.dart';

abstract interface class SocialRepository {
  Stream<SocialProfile?> watchProfile({
    required String userId,
    required String fallbackDisplayName,
  });

  Future<void> setListVisibility({
    required String userId,
    required String displayName,
    required ListVisibility visibility,
  });

  Stream<List<SocialProfile>> searchProfiles(String query);

  Stream<List<SocialProfile>> watchFollowers(String userId);

  Stream<List<SocialProfile>> watchFollowing(String userId);

  Stream<List<SocialProfile>> watchFriends(String userId);

  Stream<List<FriendRecommendation>> watchRecommendations(String userId);

  Stream<FollowRelation?> watchRelation({
    required String followerId,
    required String followedId,
  });

  Stream<List<FollowRelation>> watchIncomingRequests(String userId);

  Future<void> follow({
    required String followerId,
    required String followedId,
  });

  Future<void> respondToFollowRequest({
    required String followerId,
    required String followedId,
    required bool accept,
  });

  Future<void> unfollow({
    required String followerId,
    required String followedId,
  });

  Stream<bool> watchAreFriends({
    required String firstUserId,
    required String secondUserId,
  });

  Future<void> sendRecommendation({
    required String senderId,
    required String senderName,
    required String recipientId,
    required MediaRecommendation recommendation,
  });

  Future<void> removeRecommendation({
    required String recipientId,
    required String recommendationId,
  });

  Future<void> removeRecommendationsForMedia({
    required String recipientId,
    required String mediaId,
  });
}
