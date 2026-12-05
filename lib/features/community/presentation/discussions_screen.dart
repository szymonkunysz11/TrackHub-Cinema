import 'package:flutter/material.dart';

import '../../auth/domain/app_user.dart';
import '../../catalog/domain/media_item.dart';
import '../../community/domain/community_reaction.dart';
import '../../community/presentation/reaction_buttons.dart';
import '../../discussions/domain/discussion_repository.dart';
import '../../discussions/domain/discussion_thread.dart';
import '../../library/domain/library_entry.dart';
import '../../discussions/presentation/discussion_detail_screen.dart';

class DiscussionsScreen extends StatefulWidget {
  const DiscussionsScreen({
    required this.threads,
    required this.entries,
    required this.repository,
    required this.reactionRepository,
    required this.currentUser,
    required this.authorName,
    required this.onCreateThread,
    required this.onOpenMedia,
    this.isLoading = false,
    this.errorMessage,
    super.key,
  });

  final List<DiscussionThread> threads;
  final Map<String, LibraryEntry> entries;
  final DiscussionRepository repository;
  final CommunityReactionRepository reactionRepository;
  final AppUser? currentUser;
  final String authorName;
  final VoidCallback onCreateThread;
  final ValueChanged<MediaItem> onOpenMedia;
  final bool isLoading;
  final String? errorMessage;

  @override
  State<DiscussionsScreen> createState() => _DiscussionsScreenState();
}

class _DiscussionsScreenState extends State<DiscussionsScreen> {
  _DiscussionFeed _selectedFeed = _DiscussionFeed.latest;

  List<DiscussionThread> get _visibleThreads {
    final threads = switch (_selectedFeed) {
      _DiscussionFeed.latest => List<DiscussionThread>.of(widget.threads)
        ..sort((left, right) => right.createdAt.compareTo(left.createdAt)),
      _DiscussionFeed.trending => List<DiscussionThread>.of(widget.threads)
        ..sort((left, right) {
          final replyOrder = right.replies.compareTo(left.replies);
          return replyOrder != 0
              ? replyOrder
              : right.lastActivity.compareTo(left.lastActivity);
        }),
      _DiscussionFeed.myTitles => widget.threads
          .where((thread) => widget.entries.containsKey(thread.mediaId))
          .toList(),
    };
    return threads;
  }

  void _openThread(DiscussionThread thread) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DiscussionDetailScreen(
          thread: thread,
          repository: widget.repository,
          reactionRepository: widget.reactionRepository,
          currentUser: widget.currentUser,
          authorName: widget.authorName,
          onOpenMedia: widget.onOpenMedia,
        ),
      ),
    );
  }

  Future<void> _vote(DiscussionThread thread, CommunityVote vote) async {
    final user = widget.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to like or dislike discussions.')),
      );
      return;
    }

    try {
      await widget.reactionRepository.toggleVote(
        target: ReactionTarget.thread,
        targetId: thread.id,
        mediaId: thread.mediaId ?? '',
        userId: user.id,
        vote: vote,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'TrackHub Cinema discussions',
          context: ErrorDescription('while voting on a discussion'),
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

  @override
  Widget build(BuildContext context) {
    final threads = _visibleThreads;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Discussions',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Join conversations about the stories that stay with you.',
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: widget.onCreateThread,
                      icon: const Icon(Icons.add),
                      label: const Text('New Discussion'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final feed in _DiscussionFeed.values)
                      ChoiceChip(
                        avatar: Icon(feed.icon, size: 17),
                        label: Text(feed.label),
                        selected: _selectedFeed == feed,
                        onSelected: (_) => setState(() => _selectedFeed = feed),
                      ),
                  ],
                ),
                if (_selectedFeed == _DiscussionFeed.myTitles)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Threads linked to titles in your Watching, Completed, '
                        'or Plan to Watch lists. Anyone can start a discussion '
                        'about any movie or show.',
                      style: TextStyle(color: Colors.white60),
                    ),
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
                padding: const EdgeInsets.all(24),
                child: Text(
                  widget.errorMessage!,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          )
        else if (threads.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.forum_outlined, size: 42),
                    const SizedBox(height: 12),
                    Text(
                      _selectedFeed == _DiscussionFeed.myTitles
                          ? 'No discussions match titles in your list yet.'
                          : 'No discussions yet. Start the conversation.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: widget.onCreateThread,
                      child: const Text('Create a Discussion'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            sliver: SliverList.separated(
              itemCount: threads.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final thread = threads[index];
                final linkedTitle = thread.mediaTitle?.isNotEmpty == true;
                final linkedMedia = thread.linkedMediaItem;
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(18),
                    leading: CircleAvatar(
                      backgroundColor:
                          Theme.of(context).colorScheme.primary.withValues(
                                alpha: 0.16,
                              ),
                      child: Icon(
                        _selectedFeed == _DiscussionFeed.trending &&
                                index < 3 &&
                                thread.replies > 0
                            ? Icons.local_fire_department_outlined
                            : Icons.forum_outlined,
                      ),
                    ),
                    title: Text(
                      thread.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${thread.category} · ${thread.authorName} · '
                            '${_timeAgo(thread.createdAt)}',
                          ),
                          if (linkedTitle) ...[
                            const SizedBox(height: 8),
                            if (linkedMedia != null)
                              TextButton.icon(
                                onPressed: () =>
                                    widget.onOpenMedia(linkedMedia),
                                icon: const Icon(
                                  Icons.local_movies_outlined,
                                  size: 16,
                                ),
                                label: Text('View ${linkedMedia.title}'),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 32),
                                  alignment: Alignment.centerLeft,
                                ),
                              )
                            else
                              Chip(
                                avatar: const Icon(
                                  Icons.local_movies_outlined,
                                  size: 16,
                                ),
                                label: Text(thread.mediaTitle!),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                          if (thread.body.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              thread.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          StreamBuilder<ReactionSummary>(
                            stream:
                                widget.reactionRepository.watchTargetReactions(
                              target: ReactionTarget.thread,
                              targetId: thread.id,
                              userId: widget.currentUser?.id,
                            ),
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return const Text(
                                  'Votes unavailable.',
                                  style: TextStyle(color: Colors.white60),
                                );
                              }
                              return ReactionButtons(
                                summary:
                                    snapshot.data ?? const ReactionSummary(),
                                isSignedIn: widget.currentUser != null,
                                compact: true,
                                onVote: (vote) => _vote(thread, vote),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.chat_bubble_outline, size: 18),
                        const SizedBox(height: 4),
                        Text('${thread.replies}'),
                      ],
                    ),
                    onTap: () => _openThread(thread),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

enum _DiscussionFeed {
  latest('Latest', Icons.schedule),
  trending('Trending', Icons.local_fire_department_outlined),
  myTitles('My titles', Icons.bookmarks_outlined);

  const _DiscussionFeed(this.label, this.icon);

  final String label;
  final IconData icon;
}

String _timeAgo(DateTime dateTime) {
  final difference = DateTime.now().difference(dateTime);
  if (difference.isNegative || difference.inMinutes < 1) return 'just now';
  if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
  if (difference.inHours < 24) return '${difference.inHours}h ago';
  if (difference.inDays < 7) return '${difference.inDays}d ago';
  return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-'
      '${dateTime.day.toString().padLeft(2, '0')}';
}
