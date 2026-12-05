import 'package:flutter/material.dart';

import '../../catalog/domain/media_item.dart';
import '../../catalog/domain/catalog_repository.dart';
import '../domain/library_entry.dart';
import '../domain/user_review.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/firestore_error_message.dart';
import '../../social/domain/friend_recommendation.dart';
import '../../social/domain/media_recommendation.dart';
import 'series_progress_dialog.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    required this.entries,
    required this.catalogRepository,
    required this.reviews,
    required this.onSetStatus,
    required this.onRemove,
    required this.onWriteReview,
    required this.onOpenDetails,
    this.onRecommend,
    this.onCreateDiscussion,
    this.recommendations,
    this.onRemoveRecommendation,
    required this.onEditProgress,
    required this.onSaveProgress,
    this.isLoading = false,
    this.errorMessage,
    super.key,
  });

  final Map<String, LibraryEntry> entries;
  final CatalogRepository catalogRepository;
  final Map<String, UserReview> reviews;
  final void Function(MediaItem item, LibraryStatus status) onSetStatus;
  final void Function(MediaItem item) onRemove;
  final void Function(MediaItem item) onWriteReview;
  final void Function(MediaItem item) onOpenDetails;
  final ValueChanged<MediaItem>? onRecommend;
  final ValueChanged<MediaItem>? onCreateDiscussion;
  final Stream<List<FriendRecommendation>>? recommendations;
  final ValueChanged<String>? onRemoveRecommendation;
  final Future<SeasonProgressUpdate?> Function(
    MediaItem item,
    int? currentSeasonNumber,
    int? currentEpisodeNumber,
  ) onEditProgress;
  final Future<bool> Function(
    MediaItem item,
    SeasonProgressUpdate update,
  ) onSaveProgress;
  final bool isLoading;
  final String? errorMessage;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  LibraryStatus _filter = LibraryStatus.planned;
  final Map<String, LibraryEntry> _optimisticEntries = {};
  final Set<String> _busyMediaIds = {};
  final Set<String> _editingMediaIds = {};

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final entry in _optimisticEntries.entries.toList()) {
      final remote = widget.entries[entry.key];
      if (remote != null && _matchesProgress(remote, entry.value)) {
        _optimisticEntries.remove(entry.key);
      }
    }
  }

  bool _matchesProgress(LibraryEntry left, LibraryEntry right) {
    if (left.currentSeasonNumber != right.currentSeasonNumber ||
        left.currentEpisodeNumber != right.currentEpisodeNumber ||
        left.releasedEpisodesBySeason.length !=
            right.releasedEpisodesBySeason.length) {
      return false;
    }
    return left.releasedEpisodesBySeason.entries.every(
        (entry) => right.releasedEpisodesBySeason[entry.key] == entry.value);
  }

  LibraryEntry _entryWithProgress(
    LibraryEntry entry,
    SeasonProgressUpdate update,
  ) =>
      LibraryEntry(
        item: entry.item,
        status: entry.status,
        currentSeasonNumber: update.seasonNumber,
        currentEpisodeNumber: update.episodeNumber,
        releasedEpisodesBySeason: Map.of(update.releasedEpisodesBySeason),
      );

  Future<void> _editProgress(LibraryEntry entry) async {
    final item = entry.item;
    if (!_editingMediaIds.add(item.id)) return;
    try {
      final update = await widget.onEditProgress(
        item,
        entry.currentSeasonNumber,
        entry.currentEpisodeNumber,
      );
      if (update != null && mounted) {
        await _saveProgress(item, update, entry);
      }
    } catch (error, stackTrace) {
      _reportProgressError(error, stackTrace, 'editing episode progress');
      _showMessage(
        'Could not edit episode progress. Check your connection and try again.',
      );
    } finally {
      _editingMediaIds.remove(item.id);
    }
  }

  Future<void> _incrementProgress(LibraryEntry entry) async {
    final item = entry.item;
    if (!_busyMediaIds.add(item.id)) return;
    setState(() {});
    try {
      final seasons =
          await widget.catalogRepository.getReleasedSeasons(item.id);
      seasons.sort((left, right) => left.number.compareTo(right.number));
      if (seasons.isEmpty) {
        _showMessage('No released episodes are available for this title yet.');
        return;
      }

      final matchingSeason = seasons.where(
        (season) => season.number == entry.currentSeasonNumber,
      );
      final season =
          matchingSeason.isEmpty ? seasons.first : matchingSeason.first;
      final episode = entry.currentSeasonNumber == null
          ? 0
          : entry.currentEpisodeNumber ?? 0;
      final int nextSeasonNumber;
      final int nextEpisodeNumber;
      if (episode < season.releasedEpisodeCount) {
        nextSeasonNumber = season.number;
        nextEpisodeNumber = episode + 1;
      } else {
        final nextSeasons = seasons.where(
          (value) => value.number > season.number,
        );
        if (nextSeasons.isEmpty) {
          _showMessage('You have watched all episodes released so far.');
          return;
        }
        nextSeasonNumber = nextSeasons.first.number;
        nextEpisodeNumber = 1;
      }

      final nextSeason =
          seasons.firstWhere((value) => value.number == nextSeasonNumber);
      final counts = {
        for (final value in seasons) value.number: value.releasedEpisodeCount,
      };
      await _saveProgress(
        item,
        SeasonProgressUpdate(
          seasonNumber: nextSeasonNumber,
          episodeNumber: nextEpisodeNumber,
          releasedEpisodeCount: nextSeason.releasedEpisodeCount,
          releasedEpisodesBySeason: counts,
        ),
        entry,
      );
    } catch (error, stackTrace) {
      _reportProgressError(error, stackTrace, 'loading released episodes');
      _showMessage(
        'Could not load released episodes. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _busyMediaIds.remove(item.id));
    }
  }

  Future<bool> _saveProgress(
    MediaItem item,
    SeasonProgressUpdate update,
    LibraryEntry previous,
  ) async {
    final optimistic = _entryWithProgress(previous, update);
    setState(() {
      _busyMediaIds.add(item.id);
      _optimisticEntries[item.id] = optimistic;
    });
    try {
      final saved = await widget.onSaveProgress(item, update);
      if (!saved && mounted) {
        setState(() {
          if (identical(_optimisticEntries[item.id], optimistic)) {
            _optimisticEntries.remove(item.id);
          }
        });
      }
      return saved;
    } catch (error, stackTrace) {
      _reportProgressError(error, stackTrace, 'saving episode progress');
      if (mounted) {
        setState(() {
          if (identical(_optimisticEntries[item.id], optimistic)) {
            _optimisticEntries.remove(item.id);
          }
        });
        _showMessage('Could not save episode progress. Please try again.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _busyMediaIds.remove(item.id));
    }
  }

  void _reportProgressError(
    Object error,
    StackTrace stackTrace,
    String action,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'TrackHub Cinema library',
        context: ErrorDescription('while $action'),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final entries = {
      ...widget.entries,
      ..._optimisticEntries,
    };
    final items =
        entries.values.where((entry) => entry.status == _filter).toList();
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1050
        ? 4
        : width >= 650
            ? 3
            : 2;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('My List',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text(
                    'Keep track of what you want to watch and what you have seen.'),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          sliver: SliverToBoxAdapter(
            child: Wrap(
              spacing: 8,
              children: [
                for (final status in LibraryStatus.values)
                  ChoiceChip(
                    label: Text(status.label),
                    selected: _filter == status,
                    onSelected: (_) => setState(() => _filter = status),
                  ),
              ],
            ),
          ),
        ),
        if (widget.isLoading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (widget.errorMessage != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  widget.errorMessage!,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        else if (items.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_filter.icon, size: 42, color: Colors.white38),
                    const SizedBox(height: 12),
                    Text('This list is empty for now',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    const Text('Add titles from Discover.',
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 500,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final entry = items[index];
                  final item = entry.item;
                  return MediaCard(
                    item: item,
                    status: entry.status,
                    review: widget.reviews[item.id],
                    releasedEpisodesBySeason: entry.releasedEpisodesBySeason,
                    currentSeasonNumber: entry.currentSeasonNumber,
                    currentEpisodeNumber: entry.currentEpisodeNumber,
                    onSetStatus: (status) => widget.onSetStatus(item, status),
                    onWriteReview: () => widget.onWriteReview(item),
                    onOpenDetails: () => widget.onOpenDetails(item),
                    onRecommend: widget.onRecommend == null
                        ? null
                        : () => widget.onRecommend!(item),
                    onCreateDiscussion: widget.onCreateDiscussion == null
                        ? null
                        : () => widget.onCreateDiscussion!(item),
                    isProgressUpdating: _busyMediaIds.contains(item.id),
                    onRemove: () => widget.onRemove(item),
                    onUpdateProgress: item.kind == MediaKind.series &&
                            entry.status == LibraryStatus.watching
                        ? () => _editProgress(entry)
                        : null,
                    onIncrementProgress: item.kind == MediaKind.series
                        ? () => _incrementProgress(entry)
                        : null,
                  );
                },
                childCount: items.length,
              ),
            ),
          ),
        if (widget.recommendations != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            sliver: SliverToBoxAdapter(
              child: StreamBuilder<List<FriendRecommendation>>(
                stream: widget.recommendations,
                builder: (context, snapshot) {
                  final recommendations = snapshot.data ?? const [];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recommendations from friends',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (snapshot.hasError)
                        Text(
                          firestoreReadErrorMessage(
                            snapshot.error!,
                            contentType: 'friend recommendations',
                          ),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        )
                      else if (!snapshot.hasData)
                        const LinearProgressIndicator()
                      else if (recommendations.isEmpty)
                        const Text('No recommendations from friends yet.')
                      else
                        for (final recommendation in recommendations)
                          _FriendRecommendationCard(
                            recommendation: recommendation,
                            onSetStatus: (status) => widget.onSetStatus(
                              _mediaItem(recommendation.media),
                              status,
                            ),
                            onRemove: widget.onRemoveRecommendation == null
                                ? null
                                : () => widget.onRemoveRecommendation!(
                                      recommendation.id,
                                    ),
                          ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }

  MediaItem _mediaItem(MediaRecommendation recommendation) => MediaItem(
        id: recommendation.id,
        title: recommendation.title,
        kind: recommendation.kind == 'tv' ? MediaKind.series : MediaKind.film,
        year: recommendation.year,
        score: recommendation.score,
        genres: const [],
        synopsis: '',
        posterColor: const Color(0xFF393342),
        posterUrl: recommendation.posterUrl,
      );
}

class _FriendRecommendationCard extends StatelessWidget {
  const _FriendRecommendationCard({
    required this.recommendation,
    required this.onSetStatus,
    required this.onRemove,
  });

  final FriendRecommendation recommendation;
  final ValueChanged<LibraryStatus> onSetStatus;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final media = recommendation.media;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: media.posterUrl == null || media.posterUrl!.isEmpty
            ? const SizedBox(
                width: 48,
                height: 68,
                child: Icon(Icons.local_movies_outlined),
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Image.network(
                  media.posterUrl!,
                  width: 48,
                  height: 68,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    width: 48,
                    height: 68,
                    child: Icon(Icons.local_movies_outlined),
                  ),
                ),
              ),
        title: Text(media.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            'Recommended by ${recommendation.senderName}',
            if (media.year != null) '${media.year}',
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Wrap(
          spacing: 2,
          children: [
            PopupMenuButton<LibraryStatus>(
              tooltip: 'Add to My List',
              onSelected: onSetStatus,
              itemBuilder: (context) => [
                for (final status in LibraryStatus.values)
                  PopupMenuItem(
                    value: status,
                    child: Text(status.label),
                  ),
              ],
              icon: const Icon(Icons.add_to_queue_outlined),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: 'Remove recommendation',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      ),
    );
  }
}
