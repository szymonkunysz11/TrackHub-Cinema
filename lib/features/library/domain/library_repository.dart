import '../../catalog/domain/media_item.dart';
import 'library_entry.dart';

abstract interface class LibraryRepository {
  Stream<Map<String, LibraryEntry>> watchLibrary(String userId);

  Future<void> setStatus({
    required String userId,
    required MediaItem item,
    required LibraryStatus status,
  });

  Future<void> setEpisodePosition({
    required String userId,
    required String mediaId,
    required int seasonNumber,
    required int episodeNumber,
    required int releasedEpisodeCount,
    required Map<int, int> releasedEpisodesBySeason,
  });

  Future<void> remove({
    required String userId,
    required String mediaId,
  });
}
