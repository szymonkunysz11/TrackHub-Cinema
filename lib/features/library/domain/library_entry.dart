import 'package:flutter/material.dart';

import '../../catalog/domain/media_item.dart';

class LibraryEntry {
  const LibraryEntry({
    required this.item,
    required this.status,
    this.currentSeasonNumber,
    this.currentEpisodeNumber,
    this.releasedEpisodesBySeason = const {},
  });

  final MediaItem item;
  final LibraryStatus status;
  final int? currentSeasonNumber;
  final int? currentEpisodeNumber;
  final Map<int, int> releasedEpisodesBySeason;

  factory LibraryEntry.fromDocument(Map<String, dynamic> data) {
    final type = data['type'] as String? ?? 'movie';
    final posterUrl = data['posterUrl'] as String?;
    final rawGenres = data['genres'];
    final statusName = data['status'];
    final status = LibraryStatus.values.where(
      (value) => value.name == statusName,
    );
    if (status.isEmpty) {
      throw FormatException('Unknown library status: $statusName');
    }

    final releasedEpisodes = data['seasonEpisodeCounts'];
    final releasedCounts = releasedEpisodes is Map
        ? {
            for (final entry in releasedEpisodes.entries)
              if (int.tryParse(entry.key.toString()) != null &&
                  entry.value is num &&
                  (entry.value as num) > 0)
                int.parse(entry.key.toString()): (entry.value as num).toInt(),
          }
        : <int, int>{};

    final legacyProgress = data['seasonProgress'];
    final legacyWatchedBySeason = legacyProgress is Map
        ? {
            for (final entry in legacyProgress.entries)
              if (int.tryParse(entry.key.toString()) != null &&
                  entry.value is num)
                int.parse(entry.key.toString()): (entry.value as num).toInt(),
          }
        : <int, int>{};
    final legacySeason = legacyWatchedBySeason.entries
        .where((entry) => entry.value > 0)
        .fold<int?>(
          null,
          (latest, entry) =>
              latest == null || entry.key > latest ? entry.key : latest,
        );
    final currentSeason = (data['currentSeasonNumber'] as num?)?.toInt() ??
        legacySeason;
    final legacyEpisode = currentSeason == null
        ? null
        : (legacyWatchedBySeason[currentSeason] ?? 0) + 1;
    final currentEpisode =
        (data['currentEpisodeNumber'] as num?)?.toInt() ?? legacyEpisode;

    return LibraryEntry(
      item: MediaItem(
        id: data['mediaId'] as String,
        title: data['title'] as String,
        kind: type == 'tv' ? MediaKind.series : MediaKind.film,
        year: (data['year'] as num?)?.toInt(),
        score: (data['score'] as num?)?.toDouble() ?? 0,
        genres: rawGenres is List
            ? rawGenres.whereType<String>().toList(growable: false)
            : const [],
        synopsis: data['synopsis'] as String? ?? '',
        posterColor: const Color(0xFF393342),
        posterUrl: posterUrl,
      ),
      status: status.first,
      currentSeasonNumber: currentSeason,
      currentEpisodeNumber: currentEpisode,
      releasedEpisodesBySeason: releasedCounts,
    );
  }
}
