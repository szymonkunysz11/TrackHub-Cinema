import 'package:flutter/material.dart';

import '../../auth/domain/app_user.dart';
import '../../catalog/domain/media_item.dart';
import '../../community/domain/community_reaction.dart';
import '../../community/presentation/reaction_buttons.dart';
import '../domain/discussion_repository.dart';
import '../domain/discussion_thread.dart';

class DiscussionDetailScreen extends StatefulWidget {
  const DiscussionDetailScreen({
    required this.thread,
    required this.repository,
    required this.reactionRepository,
    required this.currentUser,
    required this.authorName,
    required this.onOpenMedia,
    super.key,
  });

  final DiscussionThread thread;
  final DiscussionRepository repository;
  final CommunityReactionRepository reactionRepository;
  final AppUser? currentUser;
  final String authorName;
  final ValueChanged<MediaItem> onOpenMedia;

  @override
  State<DiscussionDetailScreen> createState() => _DiscussionDetailScreenState();
}

class _DiscussionDetailScreenState extends State<DiscussionDetailScreen> {
  final _replyController = TextEditingController();
  bool _isSending = false;
  final Set<String> _deletingReplyIds = {};
  bool _isDeletingThread = false;
  String? _errorMessage;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final user = widget.currentUser;
    final body = _replyController.text.trim();
    if (user == null || body.isEmpty || _isSending) return;
    setState(() {
      _isSending = true;
      _errorMessage = null;
    });
    try {
      await widget.repository.addReply(
        threadId: widget.thread.id,
        authorId: user.id,
        authorName: widget.authorName,
        body: body,
      );
      _replyController.clear();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'TrackHub Cinema discussions',
          context: ErrorDescription('while adding a discussion reply'),
        ),
      );
      setState(() => _errorMessage =
          'Could not post your reply. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<bool> _confirmDelete(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deleteThread() async {
    if (_isDeletingThread ||
        !await _confirmDelete(
          'Delete discussion?',
          'This will permanently delete the discussion and all its replies.',
        )) {
      return;
    }

    setState(() {
      _isDeletingThread = true;
      _errorMessage = null;
    });
    try {
      await widget.repository.deleteThread(widget.thread.id);
      if (mounted) Navigator.of(context).pop();
    } catch (error, stackTrace) {
      _reportDeleteError(error, stackTrace, 'deleting a discussion');
      if (mounted) {
        setState(() {
          _isDeletingThread = false;
          _errorMessage = 'Could not delete the discussion. Please try again.';
        });
      }
    }
  }

  Future<void> _deleteReply(DiscussionReply reply) async {
    if (_deletingReplyIds.contains(reply.id) ||
        !await _confirmDelete(
          'Delete reply?',
          'This reply will be permanently deleted.',
        )) {
      return;
    }

    setState(() {
      _deletingReplyIds.add(reply.id);
      _errorMessage = null;
    });
    try {
      await widget.repository.deleteReply(
        threadId: widget.thread.id,
        replyId: reply.id,
      );
    } catch (error, stackTrace) {
      _reportDeleteError(error, stackTrace, 'deleting a discussion reply');
      if (mounted) {
        setState(() =>
            _errorMessage = 'Could not delete the reply. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _deletingReplyIds.remove(reply.id));
    }
  }

  void _reportDeleteError(
    Object error,
    StackTrace stackTrace,
    String action,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'TrackHub Cinema discussions',
        context: ErrorDescription('while $action'),
      ),
    );
  }

  Future<void> _vote(CommunityVote vote) async {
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
        targetId: widget.thread.id,
        mediaId: widget.thread.mediaId ?? '',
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
    final thread = widget.thread;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          thread.mediaTitle ?? 'Discussion',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.currentUser?.id == thread.authorId)
            IconButton(
              tooltip: 'Delete discussion',
              onPressed: _isDeletingThread ? null : _deleteThread,
              icon: _isDeletingThread
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<DiscussionReply>>(
              stream: widget.repository.watchReplies(thread.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load replies. Please try again.'),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final replies = snapshot.data ?? const <DiscussionReply>[];
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    if (thread.linkedMediaItem case final media?)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => widget.onOpenMedia(media),
                          icon: const Icon(Icons.local_movies_outlined),
                          label: Text('View ${media.title}'),
                        ),
                      ),
                    Text(
                      thread.title,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${thread.category} · ${thread.authorName} · '
                      '${_timeAgo(thread.createdAt)}',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.white60),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      thread.body,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            height: 1.5,
                          ),
                    ),
                    StreamBuilder<ReactionSummary>(
                      stream: widget.reactionRepository.watchTargetReactions(
                        target: ReactionTarget.thread,
                        targetId: thread.id,
                        userId: widget.currentUser?.id,
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: Text(
                              'Votes could not be loaded.',
                              style: TextStyle(color: Colors.white60),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: ReactionButtons(
                            summary:
                                snapshot.data ?? const ReactionSummary(),
                            isSignedIn: widget.currentUser != null,
                            onVote: _vote,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Replies (${replies.length})',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    if (replies.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          'No replies yet. Start the conversation.',
                          style: TextStyle(color: Colors.white60),
                        ),
                      )
                    else
                      for (final reply in replies)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${reply.authorName} · '
                                        '${_timeAgo(reply.createdAt)}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(color: Colors.white60),
                                      ),
                                    ),
                                    if (widget.currentUser?.id ==
                                        reply.authorId)
                                      IconButton(
                                        tooltip: 'Delete reply',
                                        visualDensity: VisualDensity.compact,
                                        onPressed:
                                            _deletingReplyIds.contains(reply.id)
                                                ? null
                                                : () => _deleteReply(reply),
                                        icon:
                                            _deletingReplyIds.contains(reply.id)
                                                ? const SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons.delete_outline,
                                                    size: 20,
                                                  ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(reply.body),
                              ],
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (widget.currentUser == null)
                    const Text('Sign in to join the discussion.')
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _replyController,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 2000,
                            decoration: const InputDecoration(
                              hintText: 'Write a reply...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          tooltip: 'Post reply',
                          onPressed: _isSending ? null : _sendReply,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
