import 'package:flutter/material.dart';

import '../../auth/domain/app_user.dart';
import '../../community/domain/community_reaction.dart';
import '../../community/presentation/reaction_buttons.dart';
import '../../discussions/domain/discussion_repository.dart';
import '../../discussions/domain/discussion_thread.dart';
import '../../library/domain/community_review.dart';
import '../../library/domain/review_repository.dart';
import '../../library/domain/user_review.dart';
import '../domain/catalog_repository.dart';
import '../domain/media_details.dart';
import '../domain/media_item.dart';
import '../domain/person.dart';
import '../../../shared/firestore_error_message.dart';

class MediaDetailsScreen extends StatefulWidget {
  const MediaDetailsScreen({
    required this.item,
    required this.catalogRepository,
    required this.reviewRepository,
    required this.discussionRepository,
    required this.reactionRepository,
    required this.currentUser,
    required this.authorName,
    required this.status,
    required this.onSetStatus,
    required this.onWriteReview,
    required this.onOpenDiscussion,
    required this.onCreateDiscussion,
    required this.onOpenMedia,
    required this.onOpenPerson,
    this.initialReview,
    super.key,
  });

  final MediaItem item;
  final CatalogRepository catalogRepository;
  final ReviewRepository reviewRepository;
  final DiscussionRepository discussionRepository;
  final CommunityReactionRepository reactionRepository;
  final AppUser? currentUser;
  final String authorName;
  final LibraryStatus? status;
  final ValueChanged<LibraryStatus> onSetStatus;
  final VoidCallback onWriteReview;
  final ValueChanged<DiscussionThread> onOpenDiscussion;
  final VoidCallback onCreateDiscussion;
  final ValueChanged<MediaItem> onOpenMedia;
  final ValueChanged<Person> onOpenPerson;
  final UserReview? initialReview;

  @override
  State<MediaDetailsScreen> createState() => _MediaDetailsScreenState();
}

class _MediaDetailsScreenState extends State<MediaDetailsScreen> {
  late Future<MediaDetails> _detailsFuture;
  LibraryStatus? _selectedStatus;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.status;
    _loadDetails();
  }

  void _loadDetails() {
    _detailsFuture = widget.catalogRepository.getDetails(widget.item);
  }

  void _setStatus(LibraryStatus status) {
    setState(() => _selectedStatus = status);
    widget.onSetStatus(status);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 300,
            title:
                Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.posterUrl != null)
                    Image.network(
                      item.posterUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xE6000000)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: FutureBuilder<MediaDetails>(
                future: _detailsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return _DetailsError(
                      onRetry: () => setState(_loadDetails),
                    );
                  }

                  final details = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StatusPicker(
                            status: _selectedStatus,
                            onSetStatus: _setStatus,
                          ),
                          _InfoChip(
                            icon: item.kind == MediaKind.film
                                ? Icons.movie_outlined
                                : Icons.live_tv_outlined,
                            label: item.kind == MediaKind.film
                                ? 'Movie'
                                : 'TV Show',
                          ),
                          if (details.releaseDate != null)
                            _InfoChip(
                              icon: Icons.calendar_today_outlined,
                              label: '${details.releaseDate!.year}',
                            ),
                          if (details.runtimeMinutes != null)
                            _InfoChip(
                              icon: Icons.schedule_outlined,
                              label: item.kind == MediaKind.film
                                  ? _formatRuntime(details.runtimeMinutes!)
                                  : '${details.runtimeMinutes} min/episode',
                            ),
                          if (details.seasonCount != null)
                            _InfoChip(
                              icon: Icons.video_library_outlined,
                              label: '${details.seasonCount} seasons',
                            ),
                          if (item.score > 0)
                            _InfoChip(
                              icon: Icons.star_outline,
                              label:
                                  '${item.score.toStringAsFixed(1)} / 10 TMDB',
                            ),
                        ],
                      ),
                      if (details.genres.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Text(
                          details.genres.join(' · '),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Text(
                        'Overview',
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        details.overview.isEmpty
                            ? 'No overview is available yet.'
                            : details.overview,
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                      ),
                      if (details.collection case final collection?)
                        _CollectionSection(
                          collection: collection,
                          onOpenMedia: widget.onOpenMedia,
                        ),
                      if (details.cast.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Text(
                          'Top cast',
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 185,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: details.cast.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final member = details.cast[index];
                              return _CastCard(
                                member: member,
                                onTap: member.personId == null
                                    ? null
                                    : () => widget.onOpenPerson(
                                          Person(
                                            id: member.personId!,
                                            name: member.name,
                                            profileUrl: member.profileUrl,
                                          ),
                                        ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      _CommunitySections(
                        item: item,
                        reviewRepository: widget.reviewRepository,
                        discussionRepository: widget.discussionRepository,
                        reactionRepository: widget.reactionRepository,
                        currentUser: widget.currentUser,
                        authorName: widget.authorName,
                        initialReview: widget.initialReview,
                        onWriteReview: widget.onWriteReview,
                        onOpenDiscussion: widget.onOpenDiscussion,
                        onCreateDiscussion: widget.onCreateDiscussion,
                      ),
                      if (details.status != null) ...[
                        const SizedBox(height: 18),
                        Text(
                          'TMDB status: ${details.status}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: Colors.white54),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatRuntime(int minutes) {
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    if (hours == 0) return '$minutes min';
    if (remainingMinutes == 0) return '${hours}h';
    return '${hours}h ${remainingMinutes}m';
  }
}

class _StatusPicker extends StatelessWidget {
  const _StatusPicker({required this.status, required this.onSetStatus});

  final LibraryStatus? status;
  final ValueChanged<LibraryStatus> onSetStatus;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(context, status);
    return PopupMenuButton<LibraryStatus>(
      onSelected: onSetStatus,
      itemBuilder: (context) => [
        for (final value in LibraryStatus.values)
          PopupMenuItem(value: value, child: Text(value.label)),
      ],
      child: Chip(
        avatar: Icon(status?.icon ?? Icons.add, size: 18, color: color),
        label: Text(status?.label ?? 'Add to List'),
        backgroundColor: color.withValues(alpha: 0.18),
        side: BorderSide(color: color.withValues(alpha: 0.7)),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Chip(
        avatar: Icon(icon, size: 16),
        label: Text(label),
        visualDensity: VisualDensity.compact,
      );
}

class _CollectionSection extends StatelessWidget {
  const _CollectionSection({
    required this.collection,
    required this.onOpenMedia,
  });

  final MediaCollection collection;
  final ValueChanged<MediaItem> onOpenMedia;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Movie Collection',
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            collection.name,
            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 245,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: collection.items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = collection.items[index];
                return _CollectionCard(
                  item: item,
                  onTap: () => onOpenMedia(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({required this.item, required this.onTap});

  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 140,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SizedBox(
                    width: double.infinity,
                    child: item.posterUrl == null
                        ? ColoredBox(
                            color: item.posterColor,
                            child: const Icon(
                              Icons.movie_outlined,
                              size: 38,
                              color: Colors.white54,
                            ),
                          )
                        : Image.network(
                            item.posterUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => ColoredBox(
                              color: item.posterColor,
                              child: const Icon(
                                Icons.movie_outlined,
                                size: 38,
                                color: Colors.white54,
                              ),
                            ),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  child: Text(
                    item.year?.toString() ?? 'Release date unavailable',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelSmall
                        ?.copyWith(color: Colors.white60),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _CastCard extends StatelessWidget {
  const _CastCard({required this.member, this.onTap});

  final CastMember member;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 112,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 112,
                    height: 118,
                    child: member.profileUrl == null
                        ? const ColoredBox(
                            color: Color(0xFF393342),
                            child: Icon(Icons.person_outline, size: 40),
                          )
                        : Image.network(
                            member.profileUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFF393342),
                              child: Icon(Icons.person_outline, size: 40),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  member.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                Text(
                  member.character,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: Colors.white54),
                ),
              ],
            ),
          ),
        ),
      );
}

class _CommunitySections extends StatefulWidget {
  const _CommunitySections({
    required this.item,
    required this.reviewRepository,
    required this.discussionRepository,
    required this.reactionRepository,
    required this.currentUser,
    required this.authorName,
    required this.initialReview,
    required this.onWriteReview,
    required this.onOpenDiscussion,
    required this.onCreateDiscussion,
  });

  final MediaItem item;
  final ReviewRepository reviewRepository;
  final DiscussionRepository discussionRepository;
  final CommunityReactionRepository reactionRepository;
  final AppUser? currentUser;
  final String authorName;
  final UserReview? initialReview;
  final VoidCallback onWriteReview;
  final ValueChanged<DiscussionThread> onOpenDiscussion;
  final VoidCallback onCreateDiscussion;

  @override
  State<_CommunitySections> createState() => _CommunitySectionsState();
}

class _CommunitySectionsState extends State<_CommunitySections> {
  _ReviewOrder _reviewOrder = _ReviewOrder.latest;
  bool _showAllReviews = false;
  bool _showAllDiscussions = false;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<Map<String, ReactionSummary>>(
        stream: widget.reactionRepository.watchMediaReactions(
          mediaId: widget.item.id,
          userId: widget.currentUser?.id,
        ),
        builder: (context, reactionsSnapshot) {
          final reactions =
              reactionsSnapshot.data ?? const <String, ReactionSummary>{};
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildReviews(context, reactions),
              const SizedBox(height: 30),
              _buildDiscussions(context, reactions),
              if (reactionsSnapshot.hasError) ...[
                const SizedBox(height: 8),
                const Text(
                  'Community votes could not be loaded.',
                  style: TextStyle(color: Colors.white60),
                ),
              ],
            ],
          );
        },
      );

  Widget _buildReviews(
    BuildContext context,
    Map<String, ReactionSummary> reactions,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Community reviews',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Newest'),
                      selected: _reviewOrder == _ReviewOrder.latest,
                      onSelected: (_) =>
                          setState(() => _reviewOrder = _ReviewOrder.latest),
                    ),
                    ChoiceChip(
                      label: const Text('Top rated'),
                      selected: _reviewOrder == _ReviewOrder.topRated,
                      onSelected: (_) =>
                          setState(() => _reviewOrder = _ReviewOrder.topRated),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onWriteReview,
                icon: const Icon(Icons.rate_review_outlined),
                label: Text(widget.initialReview == null ? 'Review' : 'Edit'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<CommunityReview>>(
            stream: widget.reviewRepository.watchMediaReviews(widget.item.id),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _CommunityMessage(
                  text: firestoreReadErrorMessage(
                    snapshot.error!,
                    contentType: 'community reviews',
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const _CommunityMessage(
                  text: 'No reviews yet. Be the first to share your thoughts.',
                );
              }

              final reviews = List<CommunityReview>.of(
                snapshot.data ?? const <CommunityReview>[],
              );
              reviews.sort((left, right) {
                if (_reviewOrder == _ReviewOrder.topRated) {
                  final scoreOrder = right.score.compareTo(left.score);
                  if (scoreOrder != 0) return scoreOrder;
                }
                return right.createdAt.compareTo(left.createdAt);
              });
              if (reviews.isEmpty) {
                return const _CommunityMessage(
                  text: 'No reviews yet. Be the first to share your thoughts.',
                );
              }

              final visibleReviews =
                  _showAllReviews ? reviews : reviews.take(3).toList();
              return Column(
                children: [
                  for (final review in visibleReviews)
                    _ReviewCard(
                      review: review,
                      reactions: reactions[reactionTargetKey(
                            ReactionTarget.review,
                            review.id,
                          )] ??
                          const ReactionSummary(),
                      isSignedIn: widget.currentUser != null,
                      onVote: (vote) => _toggleVote(
                        ReactionTarget.review,
                        review.id,
                        vote,
                      ),
                      onSignInRequired: _showSignInMessage,
                    ),
                  if (reviews.length > 3)
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _showAllReviews = !_showAllReviews,
                      ),
                      icon: Icon(
                        _showAllReviews ? Icons.expand_less : Icons.expand_more,
                      ),
                      label: Text(
                        _showAllReviews
                            ? 'Show fewer reviews'
                            : 'Show all ${reviews.length} reviews',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );

  Widget _buildDiscussions(
    BuildContext context,
    Map<String, ReactionSummary> reactions,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Discussions',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              FilledButton.tonalIcon(
                onPressed: widget.onCreateDiscussion,
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: const Text('New Discussion'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          StreamBuilder<List<DiscussionThread>>(
            stream:
                widget.discussionRepository.watchMediaThreads(widget.item.id),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _CommunityMessage(
                  text: firestoreReadErrorMessage(
                    snapshot.error!,
                    contentType: 'discussions',
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const _CommunityMessage(
                  text: 'No discussions linked to this title yet.',
                );
              }

              final threads = snapshot.data ?? const <DiscussionThread>[];
              if (threads.isEmpty) {
                return const _CommunityMessage(
                  text: 'No discussions linked to this title yet.',
                );
              }

              final visibleThreads =
                  _showAllDiscussions ? threads : threads.take(3).toList();
              return Column(
                children: [
                  for (final thread in visibleThreads)
                    _DiscussionCard(
                      thread: thread,
                      reactions: reactions[reactionTargetKey(
                            ReactionTarget.thread,
                            thread.id,
                          )] ??
                          const ReactionSummary(),
                      isSignedIn: widget.currentUser != null,
                      onVote: (vote) => _toggleVote(
                        ReactionTarget.thread,
                        thread.id,
                        vote,
                      ),
                      onSignInRequired: _showSignInMessage,
                      onOpen: () => widget.onOpenDiscussion(thread),
                    ),
                  if (threads.length > 3)
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _showAllDiscussions = !_showAllDiscussions,
                      ),
                      icon: Icon(
                        _showAllDiscussions
                            ? Icons.expand_less
                            : Icons.expand_more,
                      ),
                      label: Text(
                        _showAllDiscussions
                            ? 'Show fewer discussions'
                            : 'Show all ${threads.length} discussions',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );

  Future<void> _toggleVote(
    ReactionTarget target,
    String targetId,
    CommunityVote vote,
  ) async {
    final user = widget.currentUser;
    if (user == null) {
      _showSignInMessage();
      return;
    }

    try {
      await widget.reactionRepository.toggleVote(
        target: target,
        targetId: targetId,
        mediaId: widget.item.id,
        userId: user.id,
        vote: vote,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'TrackHub Cinema community',
          context: ErrorDescription('while voting on community content'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your vote. Please try again.'),
          ),
        );
      }
    }
  }

  void _showSignInMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sign in to like or dislike content.')),
    );
  }
}

enum _ReviewOrder { latest, topRated }

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.reactions,
    required this.isSignedIn,
    required this.onVote,
    required this.onSignInRequired,
  });

  final CommunityReview review;
  final ReactionSummary reactions;
  final bool isSignedIn;
  final ValueChanged<CommunityVote> onVote;
  final VoidCallback onSignInRequired;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF201D28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.star, color: Color(0xFFFFC857), size: 20),
                const SizedBox(width: 6),
                Text(
                  '${review.score}/10 · ${UserReview.labelFor(review.score)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  review.authorName,
                  style: const TextStyle(color: Colors.white60),
                ),
              ],
            ),
            if (review.comment.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(review.comment),
            ],
            const SizedBox(height: 8),
            ReactionButtons(
              summary: reactions,
              isSignedIn: isSignedIn,
              onVote: isSignedIn ? onVote : (_) => onSignInRequired(),
              compact: true,
            ),
          ],
        ),
      );
}

class _DiscussionCard extends StatelessWidget {
  const _DiscussionCard({
    required this.thread,
    required this.reactions,
    required this.isSignedIn,
    required this.onVote,
    required this.onSignInRequired,
    required this.onOpen,
  });

  final DiscussionThread thread;
  final ReactionSummary reactions;
  final bool isSignedIn;
  final ValueChanged<CommunityVote> onVote;
  final VoidCallback onSignInRequired;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  thread.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  '${thread.authorName} · ${thread.replies} '
                  '${thread.replies == 1 ? 'reply' : 'replies'}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                if (thread.body.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    thread.body,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 4),
                ReactionButtons(
                  summary: reactions,
                  isSignedIn: isSignedIn,
                  onVote: isSignedIn ? onVote : (_) => onSignInRequired(),
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      );
}

class _CommunityMessage extends StatelessWidget {
  const _CommunityMessage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF201D28),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          children: [
            const Icon(Icons.forum_outlined, color: Colors.white54),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Text(text, style: const TextStyle(color: Colors.white70))),
          ],
        ),
      );
}

class _DetailsError extends StatelessWidget {
  const _DetailsError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          children: [
            const Text(
              'Could not load title details. Check your connection and TMDB setup.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
}

Color _statusColor(BuildContext context, LibraryStatus? status) =>
    switch (status) {
      LibraryStatus.watching => const Color(0xFF57D9A3),
      LibraryStatus.planned => const Color(0xFFB69CFF),
      LibraryStatus.completed => const Color(0xFFFFC857),
      null => Theme.of(context).colorScheme.primary,
    };
