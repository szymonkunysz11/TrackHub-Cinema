import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trackhub_cinema/features/catalog/data/tmdb_catalog_repository.dart';
import 'package:trackhub_cinema/features/catalog/domain/media_item.dart';
import 'package:trackhub_cinema/features/catalog/domain/person.dart';

void main() {
  group('TmdbCatalogRepository', () {
    test('loads trending movies and TV with posters and metadata', () async {
      late Uri requestedUri;
      late Map<String, String> requestHeaders;
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requestedUri = request.url;
          requestHeaders = request.headers;
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 123,
                  'media_type': 'movie',
                  'title': 'Example Movie',
                  'release_date': '2024-06-15',
                  'vote_average': 8.2,
                  'genre_ids': [878, 28],
                  'overview': 'A science-fiction action movie.',
                  'poster_path': '/example.jpg',
                },
                {
                  'id': 456,
                  'media_type': 'tv',
                  'name': 'Example Show',
                  'first_air_date': '2022-01-03',
                  'vote_average': 7.5,
                  'genre_ids': [18],
                  'overview': 'A drama series.',
                  'poster_path': null,
                },
                {
                  'id': 789,
                  'media_type': 'person',
                  'name': 'Ignored Person',
                },
              ],
            }),
            200,
          );
        }),
      );

      final items = await repository.getTrending();

      expect(requestedUri.path, '/3/trending/all/week');
      expect(requestedUri.queryParameters['language'], 'en-US');
      expect(requestHeaders['Authorization'], 'Bearer test-token');
      expect(items, hasLength(2));
      expect(items.first.id, 'movie-123');
      expect(items.first.kind, MediaKind.film);
      expect(items.first.year, 2024);
      expect(items.first.genres, ['Sci-Fi', 'Action']);
      expect(
          items.first.posterUrl, 'https://image.tmdb.org/t/p/w500/example.jpg');
      expect(items[1].id, 'tv-456');
      expect(items[1].kind, MediaKind.series);
      expect(items[1].posterUrl, isNull);
    });

    test('searches movies and TV and sorts by popularity', () async {
      final requestedPaths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requestedPaths.add(request.url.path);
          final isMovie = request.url.path.endsWith('/movie');
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': isMovie ? 1 : 2,
                  if (isMovie) 'title': 'Movie Result' else 'name': 'TV Result',
                  'popularity': isMovie ? 10 : 30,
                  'vote_average': 7.0,
                  'genre_ids': [],
                },
              ],
            }),
            200,
          );
        }),
      );

      final results = await repository.search('  example title  ');

      expect(requestedPaths, containsAll(['/3/search/movie', '/3/search/tv']));
      expect(results.map((item) => item.title), ['TV Result', 'Movie Result']);
      expect(results.map((item) => item.kind), [
        MediaKind.series,
        MediaKind.film,
      ]);
    });

    test('searches for the most popular matching person', () async {
      late Uri requestedUri;
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 42,
                  'name': 'Less Popular Actor',
                  'popularity': 5,
                  'known_for_department': 'Acting',
                },
                {
                  'id': 84,
                  'name': 'Example Actor',
                  'popularity': 50,
                  'known_for_department': 'Acting',
                  'profile_path': '/example-actor.jpg',
                },
              ],
            }),
            200,
          );
        }),
      );

      final person = await repository.searchPerson('  Example Actor  ');

      expect(requestedUri.path, '/3/search/person');
      expect(requestedUri.queryParameters['query'], 'Example Actor');
      expect(requestedUri.queryParameters['include_adult'], 'false');
      expect(person?.id, 84);
      expect(person?.name, 'Example Actor');
      expect(person?.knownForDepartment, 'Acting');
      expect(
        person?.profileUrl,
        'https://image.tmdb.org/t/p/w500/example-actor.jpg',
      );
    });

    test('sorts person filmography by popularity and deduplicates credits',
        () async {
      final paths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path == '/3/person/84') {
            return http.Response(
              jsonEncode({
                'name': 'Example Actor',
                'biography': 'An actor biography.',
                'birthday': '1980-01-02',
                'place_of_birth': 'Example City',
                'known_for_department': 'Acting',
                'profile_path': '/example-actor.jpg',
              }),
              200,
            );
          }
          if (request.url.path == '/3/person/84/combined_credits') {
            return http.Response(
              jsonEncode({
                'cast': [
                  {
                    'id': 7,
                    'media_type': 'movie',
                    'title': 'Popular Older Movie',
                    'release_date': '2003-01-01',
                    'popularity': 90,
                    'vote_average': 7.1,
                    'poster_path': '/movie.jpg',
                  },
                  {
                    'id': 7,
                    'media_type': 'movie',
                    'title': 'Popular Older Movie',
                    'release_date': '2003-01-01',
                    'popularity': 90,
                    'vote_average': 7.1,
                  },
                  {
                    'id': 8,
                    'media_type': 'tv',
                    'name': 'Recent Less Popular Show',
                    'first_air_date': '2025-01-01',
                    'popularity': 12,
                    'vote_average': 7.5,
                  },
                  {
                    'id': 9,
                    'media_type': 'person',
                    'name': 'Not A Title',
                  },
                ],
              }),
              200,
            );
          }
          fail('Unexpected TMDB request: ${request.url.path}');
        }),
      );

      final details = await repository.getPersonDetails(
        const Person(id: 84, name: 'Search Result Name'),
      );

      expect(
          paths,
          containsAll([
            '/3/person/84',
            '/3/person/84/combined_credits',
          ]));
      expect(details.person.name, 'Example Actor');
      expect(details.biography, 'An actor biography.');
      expect(details.birthday, DateTime(1980, 1, 2));
      expect(details.placeOfBirth, 'Example City');
      expect(details.filmography, hasLength(2));
      expect(details.filmography.first.title, 'Popular Older Movie');
      expect(details.filmography.first.kind, MediaKind.film);
      expect(details.filmography.last.title, 'Recent Less Popular Show');
      expect(details.filmography.last.kind, MediaKind.series);
    });

    test('loads movie details and top cast in one TMDB request', () async {
      late Uri requestedUri;
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requestedUri = request.url;
          return http.Response(
            jsonEncode({
              'overview': 'A detailed story.',
              'release_date': '2024-03-01',
              'runtime': 128,
              'genres': [
                {'name': 'Drama'},
                {'name': 'Adventure'},
              ],
              'credits': {
                'cast': [
                  {
                    'name': 'Lead Actor',
                    'character': 'The Hero',
                    'profile_path': '/lead.jpg',
                  },
                ],
              },
            }),
            200,
          );
        }),
      );

      final details = await repository.getDetails(
        const MediaItem(
          id: 'movie-123',
          title: 'Example Movie',
          kind: MediaKind.film,
          year: 2024,
          score: 8,
          genres: [],
          synopsis: '',
          posterColor: Color(0xFF000000),
        ),
      );

      expect(requestedUri.path, '/3/movie/123');
      expect(requestedUri.queryParameters['append_to_response'], 'credits');
      expect(details.overview, 'A detailed story.');
      expect(details.runtimeMinutes, 128);
      expect(details.genres, ['Drama', 'Adventure']);
      expect(details.cast.single.name, 'Lead Actor');
      expect(details.cast.single.character, 'The Hero');
      expect(
        details.cast.single.profileUrl,
        'https://image.tmdb.org/t/p/w185/lead.jpg',
      );
    });

    test('loads and chronologically sorts movies in a collection', () async {
      final requestedPaths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          requestedPaths.add(request.url.path);
          if (request.url.path == '/3/movie/123') {
            return http.Response(
              jsonEncode({
                'overview': 'A detailed story.',
                'genres': [],
                'credits': {'cast': []},
                'belongs_to_collection': {
                  'id': 42,
                  'name': 'Example Collection',
                },
              }),
              200,
            );
          }
          if (request.url.path == '/3/collection/42') {
            return http.Response(
              jsonEncode({
                'parts': [
                  {
                    'id': 124,
                    'title': 'Later Movie',
                    'release_date': '2022-01-01',
                    'vote_average': 7.5,
                    'poster_path': '/later.jpg',
                  },
                  {
                    'id': 122,
                    'title': 'Earlier Movie',
                    'release_date': '2018-01-01',
                    'vote_average': 8.0,
                  },
                ],
              }),
              200,
            );
          }
          fail('Unexpected TMDB request: ${request.url.path}');
        }),
      );

      final details = await repository.getDetails(
        const MediaItem(
          id: 'movie-123',
          title: 'Example Movie',
          kind: MediaKind.film,
          year: 2020,
          score: 8,
          genres: [],
          synopsis: '',
          posterColor: Color(0xFF000000),
        ),
      );

      expect(requestedPaths, ['/3/movie/123', '/3/collection/42']);
      expect(details.collection?.name, 'Example Collection');
      expect(
        details.collection?.items.map((item) => item.title),
        ['Earlier Movie', 'Later Movie'],
      );
      expect(details.collection?.items.first.id, 'movie-122');
      expect(
        details.collection?.items.last.posterUrl,
        'https://image.tmdb.org/t/p/w500/later.jpg',
      );
    });

    test('loads current movie releases and on-air TV shows', () async {
      final paths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          paths.add(request.url.path);
          final isMovie = request.url.path.endsWith('now_playing');
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': isMovie ? 11 : 22,
                  if (isMovie) 'title': 'New Movie',
                  if (!isMovie) 'name': 'On Air Show',
                  'popularity': isMovie ? 5 : 10,
                  'vote_average': 7.0,
                },
              ],
            }),
            200,
          );
        }),
      );

      final items = await repository.getNewReleases();

      expect(paths, containsAll(['/3/movie/now_playing', '/3/tv/on_the_air']));
      expect(items.map((item) => item.title), ['On Air Show', 'New Movie']);
    });

    test('loads popular movie and TV discovery feeds', () async {
      final paths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          paths.add(request.url.path);
          expect(request.url.queryParameters['include_adult'], 'false');
          expect(request.url.queryParameters['sort_by'], 'popularity.desc');
          return http.Response('{"results":[]}', 200);
        }),
      );

      await repository.getDiscoverPicks();

      expect(paths, containsAll(['/3/discover/movie', '/3/discover/tv']));
    });

    test('limits TV progress metadata to episodes that have aired', () async {
      final paths = <String>[];
      final repository = TmdbCatalogRepository(
        accessToken: 'test-token',
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path == '/3/tv/123') {
            return http.Response(
              jsonEncode({
                'seasons': [
                  {'season_number': 0, 'name': 'Specials'},
                  {'season_number': 1, 'name': 'Season 1'},
                  {'season_number': 2, 'name': 'Season 2'},
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/3/tv/123/season/1') {
            return http.Response(
              jsonEncode({
                'episodes': [
                  {'air_date': '2020-01-01'},
                  {'air_date': '2020-01-08'},
                  {'air_date': '2999-01-01'},
                  {'air_date': null},
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'episodes': [
                {'air_date': '2999-01-01'},
              ],
            }),
            200,
          );
        }),
      );

      final seasons = await repository.getReleasedSeasons('tv-123');

      expect(paths, contains('/3/tv/123/season/1'));
      expect(paths, contains('/3/tv/123/season/2'));
      expect(seasons, hasLength(1));
      expect(seasons.single.number, 1);
      expect(seasons.single.releasedEpisodeCount, 2);
    });

    test('fails clearly when access token is missing', () async {
      final repository = TmdbCatalogRepository(accessToken: '');

      await expectLater(
        repository.getTrending(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('TMDB_READ_TOKEN'),
          ),
        ),
      );
    });

    test('surfaces TMDB HTTP errors', () async {
      final repository = TmdbCatalogRepository(
        accessToken: 'invalid-token',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'status_message': 'Invalid token'}),
            401,
          ),
        ),
      );

      await expectLater(
        repository.getTrending(),
        throwsA(
          isA<TmdbApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having((error) => error.message, 'message', 'Invalid token'),
        ),
      );
    });
  });
}
