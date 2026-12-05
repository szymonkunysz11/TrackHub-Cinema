import 'package:flutter/material.dart';

import '../domain/media_item.dart';

const demoCatalog = <MediaItem>[
  MediaItem(
    id: 'dune-part-two',
    title: 'Dune: Part Two',
    kind: MediaKind.film,
    year: 2024,
    score: 8.5,
    genres: ['Sci-fi', 'Adventure'],
    synopsis:
        'Paul Atreides unites with Chani and the Fremen to seek justice against the conspirators.',
    posterColor: Color(0xFF9B6745),
  ),
  MediaItem(
    id: 'the-bear',
    title: 'The Bear',
    kind: MediaKind.series,
    year: 2022,
    score: 8.6,
    genres: ['Drama', 'Comedy'],
    synopsis:
        'A young chef returns to Chicago to run his family restaurant and put his life back together.',
    posterColor: Color(0xFF9C493E),
  ),
  MediaItem(
    id: 'poor-things',
    title: 'Poor Things',
    kind: MediaKind.film,
    year: 2023,
    score: 7.8,
    genres: ['Sci-fi', 'Romance'],
    synopsis:
        'An extraordinary story about Bella Baxter, who discovers the world on her own terms.',
    posterColor: Color(0xFF597E8D),
  ),
  MediaItem(
    id: 'severance',
    title: 'Severance',
    kind: MediaKind.series,
    year: 2022,
    score: 8.7,
    genres: ['Thriller', 'Sci-fi'],
    synopsis:
        'Lumon employees undergo a procedure that separates their work and personal memories.',
    posterColor: Color(0xFF627A67),
  ),
  MediaItem(
    id: 'past-lives',
    title: 'Past Lives',
    kind: MediaKind.film,
    year: 2023,
    score: 7.9,
    genres: ['Drama', 'Romance'],
    synopsis:
        'Two childhood friends reunite years later and reflect on the paths they did not take.',
    posterColor: Color(0xFF536B8A),
  ),
  MediaItem(
    id: 'blue-eye-samurai',
    title: 'Blue Eye Samurai',
    kind: MediaKind.series,
    year: 2023,
    score: 8.7,
    genres: ['Animation', 'Action'],
    synopsis:
        'Mizu, a blue-eyed warrior, travels through Edo-period Japan on a quest for revenge.',
    posterColor: Color(0xFF3C668A),
  ),
];

List<MediaItem> get trendingMedia => demoCatalog.take(4).toList();
