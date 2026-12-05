import 'package:cloud_firestore/cloud_firestore.dart';

import '../../catalog/domain/media_item.dart';
import '../domain/library_entry.dart';
import '../domain/library_repository.dart';

class FirebaseLibraryRepository implements LibraryRepository {
  FirebaseLibraryRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<Map<String, LibraryEntry>> watchLibrary(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('library')
        .snapshots()
        .map(
          (snapshot) => {
            for (final document in snapshot.docs)
              document.id: LibraryEntry.fromDocument(document.data()),
          },
        );
  }

  @override
  Future<void> setStatus({
    required String userId,
    required MediaItem item,
    required LibraryStatus status,
  }) async {
    await _libraryCollection(userId).doc(item.id).set(
      {
        'mediaId': item.id,
        'title': item.title,
        'type': item.kind == MediaKind.film ? 'movie' : 'tv',
        'status': status.name,
        if (item.year != null) 'year': item.year,
        'score': item.score,
        'genres': item.genres,
        'synopsis': item.synopsis,
        if (item.posterUrl != null) 'posterUrl': item.posterUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> setEpisodePosition({
    required String userId,
    required String mediaId,
    required int seasonNumber,
    required int episodeNumber,
    required int releasedEpisodeCount,
    required Map<int, int> releasedEpisodesBySeason,
  }) async {
    if (seasonNumber < 1 ||
        releasedEpisodeCount < 1 ||
        episodeNumber < 0 ||
        episodeNumber > releasedEpisodeCount ||
        releasedEpisodesBySeason.length > 500 ||
        releasedEpisodesBySeason[seasonNumber] != releasedEpisodeCount ||
        releasedEpisodesBySeason.entries.any(
          (entry) =>
              entry.key < 1 ||
              entry.key > 500 ||
              entry.value < 1 ||
              entry.value > 10000,
        )) {
      throw ArgumentError('Episode position must be within released limits.');
    }

    final document = _libraryCollection(userId).doc(mediaId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      if (!snapshot.exists) {
        throw StateError(
            'The title must be in the library before tracking it.');
      }

      transaction.update(document, {
        'seasonProgress': FieldValue.delete(),
        'seasonEpisodeCounts': {
          for (final entry in releasedEpisodesBySeason.entries)
            '${entry.key}': entry.value,
        },
        'currentSeasonNumber': seasonNumber,
        'currentEpisodeNumber': episodeNumber,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> remove({
    required String userId,
    required String mediaId,
  }) async {
    await _libraryCollection(userId).doc(mediaId).delete();
  }

  CollectionReference<Map<String, dynamic>> _libraryCollection(String userId) =>
      _firestore.collection('users').doc(userId).collection('library');
}
