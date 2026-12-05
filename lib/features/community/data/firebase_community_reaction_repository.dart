import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/community_reaction.dart';

class FirebaseCommunityReactionRepository
    implements CommunityReactionRepository {
  FirebaseCommunityReactionRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<Map<String, ReactionSummary>> watchMediaReactions({
    required String mediaId,
    String? userId,
  }) =>
      _reactions
          .where('mediaId', isEqualTo: mediaId)
          .snapshots()
          .map((snapshot) => _summarize(snapshot.docs, userId));

  @override
  Stream<ReactionSummary> watchTargetReactions({
    required ReactionTarget target,
    required String targetId,
    String? userId,
  }) =>
      _reactions
          .where('targetId', isEqualTo: targetId)
          .snapshots()
          .map((snapshot) {
            final matching = snapshot.docs.where(
              (document) => document.data()['targetType'] == target.name,
            );
            final summaries = _summarize(matching, userId);
            return summaries[reactionTargetKey(target, targetId)] ??
                const ReactionSummary();
          });

  @override
  Future<void> toggleVote({
    required ReactionTarget target,
    required String targetId,
    required String mediaId,
    required String userId,
    required CommunityVote vote,
  }) async {
    final reaction = _reactions.doc('${target.name}_${targetId}_$userId');

    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(reaction);
      if (CommunityVote.fromValue(existing.data()?['vote']) == vote) {
        transaction.delete(reaction);
        return;
      }

      final now = FieldValue.serverTimestamp();
      transaction.set(reaction, {
        'targetType': target.name,
        'targetId': targetId,
        'mediaId': mediaId,
        'userId': userId,
        'vote': vote.value,
        if (!existing.exists) 'createdAt': now,
        'updatedAt': now,
      });
    });
  }

  Map<String, ReactionSummary> _summarize(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
    String? userId,
  ) {
    final counts = <String, _MutableReactionSummary>{};
    for (final document in documents) {
      final data = document.data();
      final targetId = data['targetId'] as String?;
      final targetType = data['targetType'] as String?;
      final vote = CommunityVote.fromValue(data['vote']);
      if (targetId == null || targetType == null || vote == null) continue;

      final key = '$targetType:$targetId';
      final summary = counts.putIfAbsent(key, _MutableReactionSummary.new);
      if (vote == CommunityVote.up) {
        summary.upvotes++;
      } else {
        summary.downvotes++;
      }
      if (userId != null && data['userId'] == userId) {
        summary.currentUserVote = vote;
      }
    }

    return {
      for (final entry in counts.entries)
        entry.key: ReactionSummary(
          upvotes: entry.value.upvotes,
          downvotes: entry.value.downvotes,
          currentUserVote: entry.value.currentUserVote,
        ),
    };
  }

  CollectionReference<Map<String, dynamic>> get _reactions =>
      _firestore.collection('reactions');
}

class _MutableReactionSummary {
  int upvotes = 0;
  int downvotes = 0;
  CommunityVote? currentUserVote;
}
