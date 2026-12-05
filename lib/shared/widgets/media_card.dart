import 'package:flutter/material.dart';

import '../../features/catalog/domain/media_item.dart';
import '../../features/library/domain/user_review.dart';

class MediaCard extends StatelessWidget {
  const MediaCard({
    required this.item,
    required this.status,
    required this.onSetStatus,
    this.review,
    this.onWriteReview,
    this.onRemove,
    this.onOpenDetails,
    this.onRecommend,
    this.onCreateDiscussion,
    this.isProgressUpdating = false,
    this.currentSeasonNumber,
    this.currentEpisodeNumber,
    this.releasedEpisodesBySeason = const {},
    this.onUpdateProgress,
    this.onIncrementProgress,
    super.key,
  });

  final MediaItem item;
  final LibraryStatus? status;
  final UserReview? review;
  final ValueChanged<LibraryStatus> onSetStatus;
  final VoidCallback? onWriteReview;
  final VoidCallback? onRemove;
  final VoidCallback? onOpenDetails;
  final VoidCallback? onRecommend;
  final VoidCallback? onCreateDiscussion;
  final bool isProgressUpdating;
  final int? currentSeasonNumber;
  final int? currentEpisodeNumber;
  final Map<int, int> releasedEpisodesBySeason;
  final VoidCallback? onUpdateProgress;
  final VoidCallback? onIncrementProgress;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: InkWell(
              onTap: onOpenDetails,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      item.posterColor,
                      item.posterColor.withValues(alpha: 0.45),
                      const Color(0xFF211D2B)
                    ],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (item.posterUrl != null)
                      Image.network(
                        item.posterUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.75),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      right: 12,
                      top: 12,
                      child: Icon(Icons.local_movies_outlined,
                          color: Colors.white38, size: 34),
                    ),
                    if (status != null)
                      Positioned(
                        left: 10,
                        top: 10,
                        child: _StatusBadge(status: status!),
                      ),
                    if (onOpenDetails != null)
                      const Positioned(
                        right: 12,
                        bottom: 12,
                        child: Chip(
                          avatar: Icon(Icons.info_outline, size: 16),
                          label: Text('Details'),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Color(0xB9201D28),
                          side: BorderSide(color: Colors.white24),
                        ),
                      ),
                    Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            shadows: const [
                              Shadow(color: Colors.black54, blurRadius: 8)
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (onRecommend != null || onCreateDiscussion != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (onRecommend != null)
                            SizedBox(
                              width: 32,
                              height: 32,
                              child: Tooltip(
                                message: 'Recommend to a friend',
                                child: IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 32,
                                    height: 32,
                                  ),
                                  onPressed: onRecommend,
                                  icon: const Icon(
                                    Icons.share_outlined,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          if (onCreateDiscussion != null)
                            Tooltip(
                              message: 'Start a discussion',
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  minimumSize: const Size(0, 32),
                                ),
                                onPressed: onCreateDiscussion,
                                icon: const Icon(
                                  Icons.forum_outlined,
                                  size: 18,
                                ),
                                label: const Text('Discuss'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Text(item.year?.toString() ?? '—'),
                      const SizedBox(width: 6),
                      Tooltip(
                        message:
                            item.kind == MediaKind.film ? 'Movie' : 'TV Show',
                        child: Icon(
                          item.kind == MediaKind.film
                              ? Icons.movie_outlined
                              : Icons.live_tv_outlined,
                          size: 16,
                          color: Colors.white60,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.star,
                          color: Color(0xFFFFC857), size: 16),
                      const SizedBox(width: 4),
                      Text(item.score.toStringAsFixed(1)),
                    ],
                  ),
                  if (status == LibraryStatus.watching &&
                      item.kind == MediaKind.series &&
                      currentSeasonNumber != null) ...[
                    const SizedBox(height: 6),
                    _EpisodeProgress(
                      currentSeasonNumber: currentSeasonNumber,
                      currentEpisodeNumber: currentEpisodeNumber,
                      releasedBySeason: releasedEpisodesBySeason,
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    item.genres.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.white60),
                  ),
                  if (review != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      'Your rating: ${review!.score}/10 · ${UserReview.labelFor(review!.score)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: const Color(0xFFFFC857)),
                    ),
                    if (review!.comment.isNotEmpty)
                      Text(
                        review!.comment,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: Colors.white60),
                      ),
                  ],
                  const Spacer(),
                  if (onRemove != null)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: onWriteReview,
                            icon: const Icon(Icons.rate_review_outlined,
                                size: 17),
                            label:
                                Text(review == null ? 'Rate' : 'Edit Review'),
                          ),
                        ),
                        if (item.kind == MediaKind.series &&
                            (onUpdateProgress != null ||
                                (status == LibraryStatus.watching &&
                                    onIncrementProgress != null)))
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (onUpdateProgress != null)
                                IconButton(
                                  tooltip: 'Edit season progress',
                                  onPressed: isProgressUpdating
                                      ? null
                                      : onUpdateProgress,
                                  icon: isProgressUpdating
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.edit_note_outlined),
                                ),
                              if (status == LibraryStatus.watching &&
                                  onIncrementProgress != null)
                                IconButton(
                                  tooltip: _canIncrementProgress
                                      ? 'Mark next episode watched'
                                      : 'All released episodes watched',
                                  onPressed: _canIncrementProgress &&
                                          !isProgressUpdating
                                      ? onIncrementProgress
                                      : null,
                                  icon: isProgressUpdating
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.add_circle_outline),
                                ),
                            ],
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: PopupMenuButton<LibraryStatus>(
                                tooltip: 'Change status',
                                onSelected: onSetStatus,
                                itemBuilder: (context) => [
                                  for (final value in LibraryStatus.values)
                                    PopupMenuItem(
                                      value: value,
                                      child: Text(value.label),
                                    ),
                                ],
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(status?.icon, size: 18),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          status?.label ?? 'Status',
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const Icon(Icons.arrow_drop_down),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove from list',
                              onPressed: onRemove,
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ],
                    )
                  else ...[
                    _StatusSelector(status: status, onChanged: onSetStatus),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _canIncrementProgress {
    if (releasedEpisodesBySeason.isEmpty) return true;
    final seasons = releasedEpisodesBySeason.keys.toList()..sort();
    final currentSeason = seasons.contains(currentSeasonNumber)
        ? currentSeasonNumber!
        : seasons.first;
    final currentEpisode = currentEpisodeNumber ?? 0;
    if (currentEpisode < releasedEpisodesBySeason[currentSeason]!) return true;
    return seasons.any((season) => season > currentSeason);
  }
}

class _EpisodeProgress extends StatelessWidget {
  const _EpisodeProgress({
    required this.currentSeasonNumber,
    required this.currentEpisodeNumber,
    required this.releasedBySeason,
  });

  final int? currentSeasonNumber;
  final int? currentEpisodeNumber;
  final Map<int, int> releasedBySeason;

  @override
  Widget build(BuildContext context) {
    final seasons = releasedBySeason.keys.toList()..sort();
    if (seasons.isEmpty) {
      final episode = currentEpisodeNumber ?? 0;
      return Text(
        episode == 0
            ? 'Season ${currentSeasonNumber ?? 1} · Not started'
            : 'Season ${currentSeasonNumber ?? 1} · Episode $episode',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: Colors.white70),
      );
    }

    final totalReleased =
        releasedBySeason.values.fold<int>(0, (sum, count) => sum + count);
    final currentSeason = releasedBySeason.containsKey(currentSeasonNumber)
        ? currentSeasonNumber!
        : seasons.first;
    final totalInSeason = releasedBySeason[currentSeason]!;
    final currentEpisode =
        (currentEpisodeNumber ?? 0).clamp(0, totalInSeason).toInt();
    final watchedBeforeSeason = seasons
        .where((season) => season < currentSeason)
        .fold<int>(0, (sum, season) => sum + releasedBySeason[season]!);
    final totalWatched =
        (watchedBeforeSeason + currentEpisode).clamp(0, totalReleased).toInt();
    final episodeLabel = currentEpisode == 0
        ? 'Season $currentSeason · Not started'
        : 'Season $currentSeason · Episode $currentEpisode of $totalInSeason';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          episodeLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: totalReleased == 0 ? 0 : totalWatched / totalReleased,
          minHeight: 4,
          borderRadius: BorderRadius.circular(4),
        ),
        const SizedBox(height: 3),
        Text(
          '$totalWatched / $totalReleased episodes',
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: Colors.white54),
        ),
      ],
    );
  }
}

class _StatusSelector extends StatelessWidget {
  const _StatusSelector({required this.status, required this.onChanged});

  final LibraryStatus? status;
  final ValueChanged<LibraryStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, status);
    return SizedBox(
      width: double.infinity,
      child: PopupMenuButton<LibraryStatus>(
        onSelected: onChanged,
        itemBuilder: (context) => [
          for (final value in LibraryStatus.values)
            PopupMenuItem(
              value: value,
              child: Row(
                children: [
                  Icon(value.icon, size: 18),
                  const SizedBox(width: 10),
                  Text(value.label),
                ],
              ),
            ),
        ],
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: status == null
                ? Theme.of(context).colorScheme.secondaryContainer
                : color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(20),
            border: status == null ? null : Border.all(color: color),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(status?.icon ?? Icons.add, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    status?.label ?? 'Add to List',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final LibraryStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, status);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xE6201D28),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(status.icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              status.label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _statusColor(BuildContext context, LibraryStatus? status) =>
    switch (status) {
      LibraryStatus.watching => const Color(0xFF57D9A3),
      LibraryStatus.planned => const Color(0xFFB69CFF),
      LibraryStatus.completed => const Color(0xFFFFC857),
      null => Theme.of(context).colorScheme.primary,
    };
