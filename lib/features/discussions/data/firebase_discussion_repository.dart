import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/discussion_repository.dart';
import '../domain/discussion_thread.dart';

class FirebaseDiscussionRepository implements DiscussionRepository {
  FirebaseDiscussionRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<List<DiscussionThread>> watchThreads() => _threads
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((document) =>
                DiscussionThread.fromDocument(document.id, document.data()))
            .toList(growable: false),
      );

  @override
  Stream<List<DiscussionThread>> watchMediaThreads(String mediaId) => _threads
      .where('mediaId', isEqualTo: mediaId)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((document) =>
                DiscussionThread.fromDocument(document.id, document.data()))
            .toList()
          ..sort((left, right) => right.createdAt.compareTo(left.createdAt)),
      );

  @override
  Stream<List<DiscussionReply>> watchReplies(String threadId) => _threads
      .doc(threadId)
      .collection('replies')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((document) =>
                DiscussionReply.fromDocument(document.id, document.data()))
            .toList(growable: false),
      );

  @override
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
  }) async {
    final now = FieldValue.serverTimestamp();
    await _threads.add({
      'authorId': authorId,
      'authorName': authorName,
      'title': title.trim(),
      'body': body.trim(),
      'category': category,
      'mediaId': mediaId ?? '',
      'mediaTitle': mediaTitle ?? '',
      'mediaKind': mediaKind ?? '',
      'mediaPosterUrl': mediaPosterUrl ?? '',
      'mediaYear': mediaYear ?? 0,
      'mediaScore': mediaScore ?? 0,
      'replyCount': 0,
      'createdAt': now,
      'lastActivity': now,
    });
  }

  @override
  Future<void> addReply({
    required String threadId,
    required String authorId,
    required String authorName,
    required String body,
  }) async {
    final thread = _threads.doc(threadId);
    final reply = thread.collection('replies').doc();
    final batch = _firestore.batch();
    batch.set(reply, {
      'authorId': authorId,
      'authorName': authorName,
      'body': body.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(thread, {
      'replyCount': FieldValue.increment(1),
      'lastActivity': FieldValue.serverTimestamp(),
      'lastReplyId': reply.id,
    });
    await batch.commit();
  }

  @override
  Future<void> deleteThread(String threadId) async {
    final thread = _threads.doc(threadId);
    while (true) {
      final replies = await thread.collection('replies').limit(450).get();
      if (replies.docs.isEmpty) break;

      final batch = _firestore.batch();
      for (final reply in replies.docs) {
        batch.delete(reply.reference);
      }
      await batch.commit();
    }

    await thread.delete();
  }

  @override
  Future<void> deleteReply({
    required String threadId,
    required String replyId,
  }) async {
    final thread = _threads.doc(threadId);
    final reply = thread.collection('replies').doc(replyId);

    await _firestore.runTransaction((transaction) async {
      final threadSnapshot = await transaction.get(thread);
      final replySnapshot = await transaction.get(reply);
      if (!threadSnapshot.exists || !replySnapshot.exists) {
        throw StateError('The discussion or reply no longer exists.');
      }

      final replyCount =
          (threadSnapshot.data()?['replyCount'] as num?)?.toInt();
      if (replyCount == null || replyCount < 1) {
        throw StateError('The discussion reply count is invalid.');
      }

      transaction.delete(reply);
      transaction.update(thread, {
        'replyCount': replyCount - 1,
        'lastActivity': FieldValue.serverTimestamp(),
        'lastDeletedReplyId': replyId,
      });
    });
  }

  CollectionReference<Map<String, dynamic>> get _threads =>
      _firestore.collection('threads');
}
