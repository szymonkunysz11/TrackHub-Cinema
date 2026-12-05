import 'package:flutter/material.dart';

import '../domain/community_reaction.dart';

class ReactionButtons extends StatelessWidget {
  const ReactionButtons({
    required this.summary,
    required this.isSignedIn,
    required this.onVote,
    this.compact = false,
    super.key,
  });

  final ReactionSummary summary;
  final bool isSignedIn;
  final ValueChanged<CommunityVote> onVote;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 17.0 : 20.0;
    return Wrap(
      spacing: compact ? 0 : 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _VoteButton(
          tooltip: 'Like',
          count: summary.upvotes,
          selected: summary.currentUserVote == CommunityVote.up,
          icon: Icons.thumb_up_alt_outlined,
          selectedIcon: Icons.thumb_up,
          iconSize: iconSize,
          compact: compact,
          onPressed: () => onVote(CommunityVote.up),
        ),
        _VoteButton(
          tooltip: 'Dislike',
          count: summary.downvotes,
          selected: summary.currentUserVote == CommunityVote.down,
          icon: Icons.thumb_down_alt_outlined,
          selectedIcon: Icons.thumb_down,
          iconSize: iconSize,
          compact: compact,
          onPressed: () => onVote(CommunityVote.down),
        ),
        if (!isSignedIn)
          const Padding(
            padding: EdgeInsets.only(left: 4),
            child: Text(
              'Sign in to vote',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.tooltip,
    required this.count,
    required this.selected,
    required this.icon,
    required this.selectedIcon,
    required this.iconSize,
    required this.compact,
    required this.onPressed,
  });

  final String tooltip;
  final int count;
  final bool selected;
  final IconData icon;
  final IconData selectedIcon;
  final double iconSize;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: TextButton.icon(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: selected
                ? Theme.of(context).colorScheme.primary
                : Colors.white70,
            minimumSize: compact ? const Size(40, 34) : null,
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 6)
                : null,
            visualDensity:
                compact ? VisualDensity.compact : VisualDensity.standard,
          ),
          icon: Icon(selected ? selectedIcon : icon, size: iconSize),
          label: Text('$count'),
        ),
      );
}
