import 'discussion_thread.dart';

abstract interface class DiscussionRepository {
  Stream<List<DiscussionThread>> watchThreads();

  Stream<List<DiscussionThread>> watchMediaThreads(String mediaId);

  Stream<List<DiscussionReply>> watchReplies(String threadId);

  Future<void> createThread({
    required String authorId,
    required String authorName,
    required String title,
    required String body,
    required String category,
    String? mediaId,
    String? mediaTitle,
    String? mediaKind,
    String? mediaPosterUrl,
    int? mediaYear,
    double? mediaScore,
  });

  Future<void> addReply({
    required String threadId,
    required String authorId,
    required String authorName,
    required String body,
  });

  Future<void> deleteThread(String threadId);

  Future<void> deleteReply({
    required String threadId,
    required String replyId,
  });
}
