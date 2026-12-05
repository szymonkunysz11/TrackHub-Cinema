import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../domain/catalog_repository.dart';
import '../domain/media_details.dart';
import '../domain/media_item.dart';
import '../domain/person.dart';
import '../domain/released_season.dart';

class TmdbCatalogRepository implements CatalogRepository {
  TmdbCatalogRepository({
    required String accessToken,
    http.Client? client,
  })  : _accessToken = accessToken.trim(),
        _client = client ?? http.Client();

  final String _accessToken;
  final http.Client _client;

  static const _baseUrl = 'https://api.themoviedb.org/3';
  static const _posterBaseUrl = 'https://image.tmdb.org/t/p/w500';
  static const _profileBaseUrl = 'https://image.tmdb.org/t/p/w185';
  static const _personProfileBaseUrl = 'https://image.tmdb.org/t/p/w500';

  static const _genres = <int, String>{
    12: 'Adventure',
    14: 'Fantasy',
    16: 'Animation',
    18: 'Drama',
    27: 'Horror',
    28: 'Action',
    35: 'Comedy',
    36: 'History',
    37: 'Western',
    53: 'Thriller',
    80: 'Crime',
    99: 'Documentary',
    878: 'Sci-Fi',
    9648: 'Mystery',
    10402: 'Music',
    10749: 'Romance',
    10751: 'Family',
    10752: 'War',
    10759: 'Action & Adventure',
    10762: 'Kids',
    10763: 'News',
    10764: 'Reality',
    10765: 'Sci-Fi & Fantasy',
    10766: 'Soap',
    10767: 'Talk',
    10768: 'War & Politics',
  };

  @override
  Future<List<MediaItem>> getTrending() async {
    final results = await _getResults('/trending/all/week');
    return results
        .where(_isSupportedMedia)
        .map(_toMediaItem)
        .toList(growable: false);
  }

  @override
  Future<List<MediaItem>> getNewReleases() async {
    final responses = await Future.wait([
      _getResults('/movie/now_playing', mediaType: 'movie'),
      _getResults('/tv/on_the_air', mediaType: 'tv'),
    ]);

    return _combineAndSort(responses);
  }

  @override
  Future<List<MediaItem>> getDiscoverPicks() async {
    final responses = await Future.wait([
      _getResults(
        '/discover/movie',
        mediaType: 'movie',
        queryParameters: {
          'include_adult': 'false',
          'sort_by': 'popularity.desc',
          'vote_count.gte': '50',
        },
      ),
      _getResults(
        '/discover/tv',
        mediaType: 'tv',
        queryParameters: {
          'include_adult': 'false',
          'sort_by': 'popularity.desc',
          'vote_count.gte': '25',
        },
      ),
    ]);

    return _combineAndSort(responses);
  }

  @override
  Future<List<MediaItem>> search(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return getTrending();

    final responses = await Future.wait([
      _getResults(
        '/search/movie',
        mediaType: 'movie',
        queryParameters: {'query': normalizedQuery, 'include_adult': 'false'},
      ),
      _getResults(
        '/search/tv',
        mediaType: 'tv',
        queryParameters: {'query': normalizedQuery, 'include_adult': 'false'},
      ),
    ]);

    return _combineAndSort(responses);
  }

  @override
  Future<Person?> searchPerson(String query) async {
    final normalizedQuery = query.trim();
    if (normalizedQuery.isEmpty) return null;

    final results = await _getResults(
      '/search/person',
      queryParameters: {
        'query': normalizedQuery,
        'include_adult': 'false',
      },
    );
    final people = results
        .where((result) => result['id'] is num && result['name'] is String)
        .toList()
      ..sort((left, right) =>
          _number(right['popularity']).compareTo(_number(left['popularity'])));
    if (people.isEmpty) return null;
    return _toPerson(people.first);
  }

  @override
  Future<PersonDetails> getPersonDetails(Person person) async {
    final responses = await Future.wait([
      _getObject('/person/${person.id}'),
      _getObject('/person/${person.id}/combined_credits'),
    ]);
    final details = responses[0];
    final credits = responses[1];
    final rawCredits = (credits['cast'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((credit) => _isSupportedMedia(credit) && credit['id'] is num)
        .toList()
      ..sort(_comparePersonCreditsByPopularity);
    final uniqueItems = <String, MediaItem>{};
    for (final credit in rawCredits) {
      final item = _toMediaItem(credit);
      uniqueItems.putIfAbsent(item.id, () => item);
    }
    return PersonDetails(
      person: Person(
        id: person.id,
        name: details['name'] as String? ?? person.name,
        profileUrl: details['profile_path'] is String
            ? '$_personProfileBaseUrl${details['profile_path']}'
            : person.profileUrl,
        knownForDepartment: details['known_for_department'] as String? ??
            person.knownForDepartment,
      ),
      biography: details['biography'] as String? ?? '',
      birthday: details['birthday'] is String
          ? DateTime.tryParse(details['birthday'] as String)
          : null,
      placeOfBirth: details['place_of_birth'] as String?,
      filmography: uniqueItems.values.toList(growable: false),
    );
  }

  int _comparePersonCreditsByPopularity(
    Map<String, dynamic> left,
    Map<String, dynamic> right,
  ) {
    final popularityOrder =
        _number(right['popularity']).compareTo(_number(left['popularity']));
    if (popularityOrder != 0) return popularityOrder;

    final ratingOrder =
        _number(right['vote_average']).compareTo(_number(left['vote_average']));
    if (ratingOrder != 0) return ratingOrder;

    return _personCreditYear(right).compareTo(_personCreditYear(left));
  }

  int _personCreditYear(Map<String, dynamic> result) {
    final date = result[
        result['media_type'] == 'movie' ? 'release_date' : 'first_air_date'];
    if (date is! String || date.length < 4) return 0;
    return int.tryParse(date.substring(0, 4)) ?? 0;
  }

  @override
  Future<MediaDetails> getDetails(MediaItem item) async {
    final match = RegExp(r'^(movie|tv)-(\d+)$').firstMatch(item.id);
    if (match == null) {
      throw ArgumentError.value(
        item.id,
        'item.id',
        'Expected a TMDB movie or TV id.',
      );
    }

    final mediaType = match.group(1)!;
    final details = await _getObject(
      '/$mediaType/${match.group(2)}',
      queryParameters: {'append_to_response': 'credits'},
    );
    final collection = mediaType == 'movie'
        ? await _getMovieCollection(details['belongs_to_collection'])
        : null;
    final rawGenres = details['genres'];
    final credits = details['credits'];
    final rawCast = credits is Map<String, dynamic> ? credits['cast'] : null;
    final cast = rawCast is List
        ? rawCast
            .whereType<Map<String, dynamic>>()
            .take(20)
            .map(
              (person) => CastMember(
                personId: (person['id'] as num?)?.toInt(),
                name: person['name'] as String? ?? 'Unknown',
                character: person['character'] as String? ?? '',
                profileUrl: person['profile_path'] is String
                    ? '$_profileBaseUrl${person['profile_path']}'
                    : null,
              ),
            )
            .toList(growable: false)
        : const <CastMember>[];
    final rawRuntime = details['runtime'];
    final rawEpisodeRuntime = details['episode_run_time'];
    final episodeRuntime = rawEpisodeRuntime is List &&
            rawEpisodeRuntime.isNotEmpty &&
            rawEpisodeRuntime.first is num
        ? (rawEpisodeRuntime.first as num).toInt()
        : null;
    final rawReleaseDate =
        details[mediaType == 'movie' ? 'release_date' : 'first_air_date'];

    return MediaDetails(
      overview: details['overview'] as String? ?? '',
      genres: rawGenres is List
          ? rawGenres
              .whereType<Map<String, dynamic>>()
              .map((genre) => genre['name'])
              .whereType<String>()
              .toList(growable: false)
          : item.genres,
      cast: cast,
      collection: collection,
      releaseDate:
          rawReleaseDate is String ? DateTime.tryParse(rawReleaseDate) : null,
      runtimeMinutes: rawRuntime is num ? rawRuntime.toInt() : episodeRuntime,
      seasonCount: (details['number_of_seasons'] as num?)?.toInt(),
      status: details['status'] as String?,
    );
  }

  Person _toPerson(Map<String, dynamic> result) => Person(
        id: (result['id'] as num).toInt(),
        name: result['name'] as String,
        profileUrl: result['profile_path'] is String
            ? '$_personProfileBaseUrl${result['profile_path']}'
            : null,
        knownForDepartment: result['known_for_department'] as String?,
      );

  Future<MediaCollection?> _getMovieCollection(Object? rawCollection) async {
    if (rawCollection is! Map<String, dynamic> || rawCollection['id'] is! num) {
      return null;
    }

    final name = rawCollection['name'];
    if (name is! String || name.isEmpty) return null;

    final collection = await _getObject('/collection/${rawCollection['id']}');
    final rawParts = collection['parts'];
    if (rawParts is! List) {
      throw const FormatException(
          'TMDB returned no collection movie metadata.');
    }
    final parts = rawParts
        .whereType<Map<String, dynamic>>()
        .where((part) => part['id'] is num)
        .map((part) => _toMediaItem({...part, 'media_type': 'movie'}))
        .toList()
      ..sort((left, right) {
        final leftYear = left.year;
        final rightYear = right.year;
        if (leftYear == null) return rightYear == null ? 0 : 1;
        if (rightYear == null) return -1;
        return leftYear.compareTo(rightYear);
      });

    return parts.isEmpty ? null : MediaCollection(name: name, items: parts);
  }

  @override
  Future<List<ReleasedSeason>> getReleasedSeasons(String mediaId) async {
    final match = RegExp(r'^tv-(\d+)$').firstMatch(mediaId);
    if (match == null) {
      throw ArgumentError.value(mediaId, 'mediaId', 'Expected a TMDB TV id.');
    }

    final showId = match.group(1)!;
    final show = await _getObject('/tv/$showId');
    final rawSeasons = show['seasons'];
    if (rawSeasons is! List) {
      throw const FormatException('TMDB returned no TV season metadata.');
    }

    final seasons = rawSeasons.whereType<Map<String, dynamic>>().where(
          (season) =>
              season['season_number'] is int &&
              (season['season_number'] as int) > 0,
        );
    final releasedSeasons = await Future.wait(
      seasons.map((season) async {
        final number = season['season_number'] as int;
        final seasonDetails = await _getObject('/tv/$showId/season/$number');
        final episodes = seasonDetails['episodes'];
        if (episodes is! List) return null;

        final releasedCount = episodes
            .whereType<Map<String, dynamic>>()
            .where((episode) => _hasAired(episode['air_date']))
            .length;
        if (releasedCount == 0) return null;

        return ReleasedSeason(
          number: number,
          title: season['name'] as String? ?? 'Season $number',
          releasedEpisodeCount: releasedCount,
        );
      }),
    );

    return releasedSeasons.whereType<ReleasedSeason>().toList()
      ..sort((left, right) => left.number.compareTo(right.number));
  }

  List<MediaItem> _combineAndSort(
    List<List<Map<String, dynamic>>> responses,
  ) {
    final combined = responses
        .expand((results) => results)
        .where(_isSupportedMedia)
        .toList()
      ..sort(
        (left, right) =>
            _number(right['popularity']).compareTo(_number(left['popularity'])),
      );

    return combined.map(_toMediaItem).toList(growable: false);
  }

  Future<Map<String, dynamic>> _getObject(
    String path, {
    Map<String, String> queryParameters = const {},
  }) async {
    if (_accessToken.isEmpty) {
      throw StateError(
        'TMDB_READ_TOKEN is missing. Add your TMDB API Read Access Token '
        'to the root .env file and restart the app.',
      );
    }

    final uri = Uri.parse('$_baseUrl$path').replace(
      queryParameters: {'language': 'en-US', ...queryParameters},
    );
    final response = await _client.get(
      uri,
      headers: {
        'Authorization': 'Bearer $_accessToken',
        'Accept': 'application/json',
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TmdbApiException(
        statusCode: response.statusCode,
        message: _errorMessage(response.body),
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('TMDB returned an unexpected response.');
    }
    return decoded;
  }

  bool _hasAired(Object? airDate) {
    if (airDate is! String) return false;
    final date = DateTime.tryParse(airDate);
    if (date == null) return false;
    final today = DateTime.now();
    return !date.isAfter(DateTime(today.year, today.month, today.day));
  }

  Future<List<Map<String, dynamic>>> _getResults(
    String path, {
    String? mediaType,
    Map<String, String> queryParameters = const {},
  }) async {
    if (_accessToken.isEmpty) {
      throw StateError(
        'TMDB_READ_TOKEN is missing. Add your TMDB API Read Access Token '
        'to the root .env file and restart the app.',
      );
    }

    final uri = Uri.parse('$_baseUrl$path').replace(
      queryParameters: {'language': 'en-US', 'page': '1', ...queryParameters},
    );
    final response = await _client.get(
      uri,
      headers: {
        'Authorization': 'Bearer $_accessToken',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TmdbApiException(
        statusCode: response.statusCode,
        message: _errorMessage(response.body),
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['results'] is! List) {
      throw const FormatException('TMDB returned an unexpected response.');
    }

    return (decoded['results'] as List)
        .whereType<Map<String, dynamic>>()
        .map(
          (result) =>
              mediaType == null ? result : {...result, 'media_type': mediaType},
        )
        .toList(growable: false);
  }

  bool _isSupportedMedia(Map<String, dynamic> result) =>
      result['media_type'] == 'movie' || result['media_type'] == 'tv';

  MediaItem _toMediaItem(Map<String, dynamic> result) {
    final isMovie =
        result['media_type'] == 'movie' || result.containsKey('title');
    final rawTitle =
        result[isMovie ? 'title' : 'name'] as String? ?? 'Untitled';
    final date = result[isMovie ? 'release_date' : 'first_air_date'] as String?;
    final genreIds = result['genre_ids'];
    final posterPath = result['poster_path'] as String?;

    return MediaItem(
      id: '${isMovie ? 'movie' : 'tv'}-${result['id']}',
      title: rawTitle,
      kind: isMovie ? MediaKind.film : MediaKind.series,
      year: _releaseYear(date),
      score: _number(result['vote_average']),
      genres: genreIds is List
          ? genreIds
              .whereType<num>()
              .map((id) => _genres[id.toInt()] ?? 'Other')
              .toSet()
              .toList(growable: false)
          : const [],
      synopsis: result['overview'] as String? ?? '',
      posterColor: const Color(0xFF393342),
      posterUrl: posterPath == null ? null : '$_posterBaseUrl$posterPath',
    );
  }

  int? _releaseYear(String? date) {
    if (date == null || date.length < 4) return null;
    return int.tryParse(date.substring(0, 4));
  }

  double _number(Object? value) => value is num ? value.toDouble() : 0;

  String _errorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['status_message'];
        if (message is String && message.isNotEmpty) return message;
      }
    } on FormatException {
      return 'TMDB request failed.';
    }
    return 'TMDB request failed.';
  }
}

class TmdbApiException implements Exception {
  const TmdbApiException({required this.statusCode, required this.message});

  final int statusCode;
  final String message;

  @override
  String toString() => 'TMDB request failed ($statusCode): $message';
}
