import 'media_item.dart';
import 'media_details.dart';
import 'released_season.dart';
import 'person.dart';

abstract interface class CatalogRepository {
  Future<List<MediaItem>> getTrending();

  Future<List<MediaItem>> getNewReleases();

  Future<List<MediaItem>> getDiscoverPicks();

  Future<List<MediaItem>> search(String query);

  Future<Person?> searchPerson(String query);

  Future<PersonDetails> getPersonDetails(Person person);

  Future<MediaDetails> getDetails(MediaItem item);

  Future<List<ReleasedSeason>> getReleasedSeasons(String mediaId);
}
