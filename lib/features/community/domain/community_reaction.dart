enum ReactionTarget {
  review,
  thread,
}

String reactionTargetKey(ReactionTarget target, String targetId) =>
    '${target.name}:$targetId';

enum CommunityVote {
  up(1),
  down(-1);

  const CommunityVote(this.value);

  final int value;

  static CommunityVote? fromValue(Object? value) => switch (value) {
        1 => CommunityVote.up,
        -1 => CommunityVote.down,
        _ => null,
      };
}

class ReactionSummary {
  const ReactionSummary({
    this.upvotes = 0,
    this.downvotes = 0,
    this.currentUserVote,
  });

  final int upvotes;
  final int downvotes;
  final CommunityVote? currentUserVote;
}

abstract interface class CommunityReactionRepository {
  Stream<Map<String, ReactionSummary>> watchMediaReactions({
    required String mediaId,
    String? userId,
  });

  Stream<ReactionSummary> watchTargetReactions({
    required ReactionTarget target,
    required String targetId,
    String? userId,
  });

  Future<void> toggleVote({
    required ReactionTarget target,
    required String targetId,
    required String mediaId,
    required String userId,
    required CommunityVote vote,
  });
}
