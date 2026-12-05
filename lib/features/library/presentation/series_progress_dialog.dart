import 'package:flutter/material.dart';

import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/domain/media_item.dart';
import '../../catalog/domain/released_season.dart';

class SeasonProgressUpdate {
  const SeasonProgressUpdate({
    required this.seasonNumber,
    required this.episodeNumber,
    required this.releasedEpisodeCount,
    required this.releasedEpisodesBySeason,
  });

  final int seasonNumber;
  final int episodeNumber;
  final int releasedEpisodeCount;
  final Map<int, int> releasedEpisodesBySeason;
}

class SeriesProgressDialog extends StatefulWidget {
  const SeriesProgressDialog({
    required this.item,
    required this.catalogRepository,
    this.initialSeasonNumber,
    this.initialEpisodeNumber,
    super.key,
  });

  final MediaItem item;
  final CatalogRepository catalogRepository;
  final int? initialSeasonNumber;
  final int? initialEpisodeNumber;

  @override
  State<SeriesProgressDialog> createState() => _SeriesProgressDialogState();
}

class _SeriesProgressDialogState extends State<SeriesProgressDialog> {
  late final Future<List<ReleasedSeason>> _seasonsFuture =
      widget.catalogRepository.getReleasedSeasons(widget.item.id);
  int? _selectedSeason;
  int? _selectedEpisode;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Episode Progress · ${widget.item.title}'),
        content: FutureBuilder<List<ReleasedSeason>>(
          future: _seasonsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 100,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return const Text(
                'Could not load released episodes. Check your connection and try again.',
              );
            }

            final seasons = snapshot.data ?? const <ReleasedSeason>[];
            if (seasons.isEmpty) {
              return const Text(
                'TMDB has no released episodes for this series yet.',
              );
            }

            final initialSeason = seasons.where(
              (value) => value.number == widget.initialSeasonNumber,
            );
            final seasonNumber = _selectedSeason ??
                (initialSeason.isNotEmpty
                    ? initialSeason.first.number
                    : seasons.first.number);
            final season = seasons.firstWhere(
              (value) => value.number == seasonNumber,
              orElse: () => seasons.first,
            );
            final initialEpisode = season.number == widget.initialSeasonNumber
                ? widget.initialEpisodeNumber ?? 0
                : 0;
            final episodeNumber = (_selectedEpisode ?? initialEpisode)
                .clamp(0, season.releasedEpisodeCount)
                .toInt();

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Choose your current season and episode.'),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  key: ValueKey('season-${season.number}'),
                  initialValue: season.number,
                  decoration:
                      const InputDecoration(labelText: 'Released season'),
                  items: [
                    for (final value in seasons)
                      DropdownMenuItem(
                        value: value.number,
                        child: Text(
                          '${value.title} · ${value.releasedEpisodeCount} aired',
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedSeason = value;
                      _selectedEpisode = 0;
                    });
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('episodes-${season.number}'),
                  initialValue: episodeNumber,
                  decoration: const InputDecoration(
                    labelText: 'Current episode',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 0,
                      child: Text('Not started'),
                    ),
                    for (var count = 1;
                        count <= season.releasedEpisodeCount;
                        count++)
                      DropdownMenuItem(value: count, child: Text('$count')),
                  ],
                  onChanged: (value) => setState(
                    () => _selectedEpisode = value ?? 0,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Only episodes already aired on TMDB can be selected.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FutureBuilder<List<ReleasedSeason>>(
            future: _seasonsFuture,
            builder: (context, snapshot) {
              final seasons = snapshot.data ?? const <ReleasedSeason>[];
              if (snapshot.hasError || seasons.isEmpty) {
                return const SizedBox.shrink();
              }

              final initialSeason = seasons.where(
                (value) => value.number == widget.initialSeasonNumber,
              );
              final number = _selectedSeason ??
                  (initialSeason.isNotEmpty
                      ? initialSeason.first.number
                      : seasons.first.number);
              final season = seasons.firstWhere(
                (value) => value.number == number,
                orElse: () => seasons.first,
              );
              final initialEpisode = season.number == widget.initialSeasonNumber
                  ? widget.initialEpisodeNumber ?? 0
                  : 0;

              return FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  SeasonProgressUpdate(
                    seasonNumber: season.number,
                    episodeNumber: (_selectedEpisode ?? initialEpisode)
                        .clamp(0, season.releasedEpisodeCount)
                        .toInt(),
                    releasedEpisodeCount: season.releasedEpisodeCount,
                    releasedEpisodesBySeason: {
                      for (final value in seasons)
                        value.number: value.releasedEpisodeCount,
                    },
                  ),
                ),
                child: const Text('Save Progress'),
              );
            },
          ),
        ],
      );
}
