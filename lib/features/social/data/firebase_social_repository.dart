import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/friend_recommendation.dart';
import '../domain/media_recommendation.dart';
import '../domain/social_profile.dart';
import '../domain/social_repository.dart';

class FirebaseSocialRepository implements SocialRepository {
  FirebaseSocialRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<SocialProfile?> watchProfile({
    required String userId,
    required String fallbackDisplayName,
  }) async* {
    final reference = _profiles.doc(userId);
    final initial = await reference.get();
    if (!initial.exists) {
      final name = _normalizedDisplayName(fallbackDisplayName);
      await reference.set({
        'displayName': name,
        'displayNameLower': name.toLowerCase(),
        'listVisibility': ListVisibility.followersOnly.firestoreValue,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final data = initial.data();
      final existingName = data?['displayName'] as String?;
      final needsNameRepair = existingName == null ||
          existingName.trim().isEmpty ||
          (existingName == 'Movie fan' && fallbackDisplayName != 'Movie fan');
      if (data != null &&
          (needsNameRepair ||
              !data.containsKey('displayNameLower') ||
              !data.containsKey('listVisibility') ||
              data.containsKey('isPrivate'))) {
        final name = _normalizedDisplayName(
          needsNameRepair ? fallbackDisplayName : existingName ?? fallbackDisplayName,
        );
        await reference.set({
          'displayName': name,
          'displayNameLower': name.toLowerCase(),
          'listVisibility': data['listVisibility'] as String? ??
              ((data['isPrivate'] as bool?) == false
                  ? ListVisibility.public.firestoreValue
                  : ListVisibility.followersOnly.firestoreValue),
          'isPrivate': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }

    yield* reference.snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return SocialProfile(
        id: snapshot.id,
        displayName: data['displayName'] as String? ?? 'Movie fan',
        listVisibility: ListVisibility.fromValue(
          data['listVisibility'] ??
              ((data['isPrivate'] as bool?) == false ? 'public' : 'followers'),
        ),
      );
    });
  }

  @override
  Future<void> setListVisibility({
    required String userId,
    required String displayName,
    required ListVisibility visibility,
  }) async {
    final reference = _profiles.doc(userId);
    final normalizedName = _normalizedDisplayName(displayName);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      final now = FieldValue.serverTimestamp();
      transaction.set(
        reference,
        {
          'displayName': normalizedName,
          'displayNameLower': normalizedName.toLowerCase(),
          'listVisibility': visibility.firestoreValue,
          'isPrivate': FieldValue.delete(),
          if (!snapshot.exists) 'createdAt': now,
          'updatedAt': now,
        },
        SetOptions(merge: true),
      );
    });
  }

  @override
  Stream<List<SocialProfile>> searchProfiles(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return Stream.value(const []);
    return _profiles
        .orderBy('displayNameLower')
        .startAt([normalizedQuery])
        .endAt(['$normalizedQuery\uf8ff'])
        .limit(20)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((document) {
            final data = document.data();
            return SocialProfile(
              id: document.id,
              displayName: data['displayName'] as String? ?? 'Movie fan',
              listVisibility: ListVisibility.fromValue(
                data['listVisibility'] ??
                    ((data['isPrivate'] as bool?) == false
                        ? 'public'
                        : 'followers'),
              ),
            );
          }).toList(growable: false),
        );
  }

  @override
  Stream<List<SocialProfile>> watchFollowers(String userId) =>
      _followers(userId)
          .where('state', isEqualTo: 'accepted')
          .snapshots()
          .asyncMap(
            (snapshot) => _profilesForIds(
              snapshot.docs.map((document) => document.id),
            ),
          );

  @override
  Stream<List<SocialProfile>> watchFollowing(String userId) => _firestore
      .collectionGroup('followers')
      .where('followerId', isEqualTo: userId)
      .snapshots()
      .asyncMap(
        (snapshot) => _profilesForIds(
          snapshot.docs
              .where((document) => document.data()['state'] == 'accepted')
              .map((document) => document.data()['followedId'] as String),
        ),
      );

  @override
  Stream<List<SocialProfile>> watchFriends(String userId) => _firestore
          .collectionGroup('followers')
          .where('followerId', isEqualTo: userId)
          .snapshots()
          .asyncMap((snapshot) async {
        final reciprocalRelations = await Future.wait(
          snapshot.docs.map((document) async {
            final relation = document.data();
            if (relation['state'] != 'accepted') return null;
            final followedId = relation['followedId'] as String?;
            if (followedId == null) return null;
            final reciprocal = await _relation(followedId, userId).get();
            if (reciprocal.data()?['state'] != 'accepted') return null;
            return followedId;
          }),
        );
        return _profilesForIds(reciprocalRelations.whereType<String>());
      });

  @override
  Stream<List<FriendRecommendation>> watchRecommendations(String userId) =>
      _recommendations
          .where('recipientId', isEqualTo: userId)
          .snapshots()
          .map((snapshot) {
        final recommendations = snapshot.docs
            .map(
              (document) =>
                  _recommendationFromDocument(document.id, document.data()),
            )
            .toList();
        recommendations.sort(
          (left, right) =>
              (right.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(
            left.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
        );
        return recommendations;
      });

  @override
  Stream<FollowRelation?> watchRelation({
    required String followerId,
    required String followedId,
  }) =>
      _relation(followerId, followedId).snapshots().map((snapshot) {
        final data = snapshot.data();
        if (!snapshot.exists || data == null) return null;
        return _relationFromDocument(data);
      });

  @override
  Stream<List<FollowRelation>> watchIncomingRequests(String userId) =>
      _followers(userId)
          .where('followedId', isEqualTo: userId)
          .where('state', isEqualTo: 'pending')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((document) => _relationFromDocument(document.data()))
                .toList(growable: false),
          );

  @override
  Future<void> follow({
    required String followerId,
    required String followedId,
  }) async {
    if (followerId == followedId) {
      throw ArgumentError.value(
          followerId, 'followerId', 'Cannot follow self.');
    }
    final profile = await _profiles.doc(followedId).get();
    if (!profile.exists) {
      throw StateError('The profile no longer exists.');
    }
    final reference = _relation(followerId, followedId);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(reference);
      if (existing.exists) return;
      final now = FieldValue.serverTimestamp();
      transaction.set(reference, {
        'followerId': followerId,
        'followedId': followedId,
        'state': 'pending',
        'createdAt': now,
        'updatedAt': now,
      });
    });
  }

  @override
  Future<void> respondToFollowRequest({
    required String followerId,
    required String followedId,
    required bool accept,
  }) async {
    final reference = _relation(followerId, followedId);
    if (accept) {
      await reference.update({
        'state': 'accepted',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await reference.delete();
    }
  }

  @override
  Future<void> unfollow({
    required String followerId,
    required String followedId,
  }) =>
      _relation(followerId, followedId).delete();

  @override
  Stream<bool> watchAreFriends({
    required String firstUserId,
    required String secondUserId,
  }) =>
      watchRelation(followerId: firstUserId, followedId: secondUserId)
          .asyncExpand((outgoing) {
        if (outgoing?.state != FollowState.accepted) return Stream.value(false);
        return watchRelation(
          followerId: secondUserId,
          followedId: firstUserId,
        ).map((incoming) => incoming?.state == FollowState.accepted);
      });

  @override
  Future<void> sendRecommendation({
    required String senderId,
    required String senderName,
    required String recipientId,
    required MediaRecommendation recommendation,
  }) async {
    final outgoing = _relation(senderId, recipientId);
    final incoming = _relation(recipientId, senderId);
    final recipientLibraryEntry = _library(recipientId).doc(recommendation.id);
    await _firestore.runTransaction((transaction) async {
      final outgoingSnapshot = await transaction.get(outgoing);
      final incomingSnapshot = await transaction.get(incoming);
      final librarySnapshot = await transaction.get(recipientLibraryEntry);
      if (outgoingSnapshot.data()?['state'] != 'accepted' ||
          incomingSnapshot.data()?['state'] != 'accepted') {
        throw StateError('Recommendations require mutual follows.');
      }
      if (librarySnapshot.exists) {
        throw StateError('This title is already on your friend’s list.');
      }

      final reference = _firestore.collection('recommendations').doc();
      transaction.set(reference, {
        'senderId': senderId,
        'senderName': _normalizedDisplayName(senderName),
        'recipientId': recipientId,
        'mediaId': recommendation.id,
        'mediaTitle': recommendation.title,
        'mediaKind': recommendation.kind,
        'mediaPosterUrl': recommendation.posterUrl ?? '',
        'mediaYear': recommendation.year ?? 0,
        'mediaScore': recommendation.score,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> removeRecommendation({
    required String recipientId,
    required String recommendationId,
  }) async {
    final reference = _recommendations.doc(recommendationId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) return;
      if (snapshot.data()?['recipientId'] != recipientId) {
        throw StateError('Only the recipient can remove this recommendation.');
      }
      transaction.delete(reference);
    });
  }

  @override
  Future<void> removeRecommendationsForMedia({
    required String recipientId,
    required String mediaId,
  }) async {
    final snapshot = await _recommendations
        .where('recipientId', isEqualTo: recipientId)
        .get();
    final matching = snapshot.docs
        .where((document) => document.data()['mediaId'] == mediaId)
        .toList(growable: false);
    if (matching.isEmpty) return;

    for (var start = 0; start < matching.length; start += 450) {
      final batch = _firestore.batch();
      final end = start + 450 < matching.length ? start + 450 : matching.length;
      for (final document in matching.sublist(start, end)) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  FriendRecommendation _recommendationFromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final timestamp = data['createdAt'];
    return FriendRecommendation(
      id: id,
      senderId: data['senderId'] as String? ?? '',
      senderName: data['senderName'] as String? ?? 'A friend',
      media: MediaRecommendation(
        id: data['mediaId'] as String? ?? '',
        title: data['mediaTitle'] as String? ?? 'Untitled',
        kind: data['mediaKind'] as String? ?? 'movie',
        posterUrl: data['mediaPosterUrl'] as String?,
        year: (data['mediaYear'] as num?)?.toInt(),
        score: (data['mediaScore'] as num?)?.toDouble() ?? 0,
      ),
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }

  FollowRelation _relationFromDocument(Map<String, dynamic> data) =>
      FollowRelation(
        followerId: data['followerId'] as String,
        followedId: data['followedId'] as String,
        state: switch (data['state']) {
          'pending' => FollowState.pending,
          'accepted' => FollowState.accepted,
          _ => FollowState.none,
        },
      );

  String _normalizedDisplayName(String displayName) {
    final normalized = displayName.trim();
    if (normalized.isEmpty || normalized.length > 50) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'Must be between 1 and 50 characters.',
      );
    }
    return normalized;
  }

  Future<List<SocialProfile>> _profilesForIds(Iterable<String> userIds) async {
    final uniqueIds = userIds.toSet().toList(growable: false);
    final snapshots = await Future.wait(
      uniqueIds.map((userId) => _profiles.doc(userId).get()),
    );
    final profiles = <SocialProfile>[];
    for (final snapshot in snapshots) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) continue;
      profiles.add(
        SocialProfile(
          id: snapshot.id,
          displayName: data['displayName'] as String? ?? 'Movie fan',
          listVisibility: ListVisibility.fromValue(
            data['listVisibility'] ??
                ((data['isPrivate'] as bool?) == false
                    ? 'public'
                    : 'followers'),
          ),
        ),
      );
    }
    profiles.sort(
      (left, right) => left.displayName
          .toLowerCase()
          .compareTo(right.displayName.toLowerCase()),
    );
    return profiles;
  }

  DocumentReference<Map<String, dynamic>> _relation(
    String followerId,
    String followedId,
  ) =>
      _followers(followedId).doc(followerId);

  CollectionReference<Map<String, dynamic>> _followers(String followedId) =>
      _firestore.collection('users').doc(followedId).collection('followers');

  CollectionReference<Map<String, dynamic>> get _profiles =>
      _firestore.collection('profiles');

  CollectionReference<Map<String, dynamic>> get _recommendations =>
      _firestore.collection('recommendations');

  CollectionReference<Map<String, dynamic>> _library(String userId) =>
      _firestore.collection('users').doc(userId).collection('library');
}
