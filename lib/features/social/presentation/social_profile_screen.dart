import 'package:flutter/material.dart';

import '../../catalog/domain/media_item.dart';
import '../../library/domain/library_entry.dart';
import '../../library/domain/library_repository.dart';
import '../domain/social_profile.dart';
import '../domain/social_repository.dart';

class SocialProfileScreen extends StatelessWidget {
  const SocialProfileScreen({
    required this.profile,
    required this.currentUserId,
    required this.socialRepository,
    required this.libraryRepository,
    required this.onRecommend,
    super.key,
  });

  final SocialProfile profile;
  final String currentUserId;
  final SocialRepository socialRepository;
  final LibraryRepository libraryRepository;
  final ValueChanged<SocialProfile> onRecommend;

  @override
  Widget build(BuildContext context) {
    final isOwnProfile = currentUserId == profile.id;
    return Scaffold(
      appBar: AppBar(title: Text(profile.displayName)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  child: const Icon(Icons.person_outline),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.displayName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(profile.listVisibility.label),
                    ],
                  ),
                ),
                if (!isOwnProfile)
                  _FollowButton(
                    followerId: currentUserId,
                    profile: profile,
                    repository: socialRepository,
                  ),
              ],
            ),
          ),
          if (!isOwnProfile)
            _RecommendButton(
              currentUserId: currentUserId,
              profileId: profile.id,
              repository: socialRepository,
              onRecommend: () => onRecommend(profile),
            ),
          const Divider(height: 1),
          Expanded(
            child: _ProfileLibrary(
              profile: profile,
              currentUserId: currentUserId,
              isOwnProfile: isOwnProfile,
              socialRepository: socialRepository,
              libraryRepository: libraryRepository,
            ),
          ),
        ],
      ),
    );
  }
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({
    required this.followerId,
    required this.profile,
    required this.repository,
  });

  final String followerId;
  final SocialProfile profile;
  final SocialRepository repository;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<FollowRelation?>(
        stream: repository.watchRelation(
          followerId: followerId,
          followedId: profile.id,
        ),
        builder: (context, snapshot) {
          final relation = snapshot.data;
          final state = relation?.state ?? FollowState.none;
          final label = switch (state) {
            FollowState.pending => 'Requested',
            FollowState.accepted => 'Following',
            FollowState.none => 'Follow',
          };
          return OutlinedButton(
            onPressed: snapshot.hasError || snapshot.connectionState ==
                    ConnectionState.waiting
                ? null
                : () async {
                    try {
                      if (state == FollowState.none) {
                        await repository.follow(
                          followerId: followerId,
                          followedId: profile.id,
                        );
                      } else {
                        await repository.unfollow(
                          followerId: followerId,
                          followedId: profile.id,
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not update follow status. Please try again.',
                            ),
                          ),
                        );
                      }
                    }
                  },
            child: Text(label),
          );
        },
      );
}

class _RecommendButton extends StatelessWidget {
  const _RecommendButton({
    required this.currentUserId,
    required this.profileId,
    required this.repository,
    required this.onRecommend,
  });

  final String currentUserId;
  final String profileId;
  final SocialRepository repository;
  final VoidCallback onRecommend;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: repository.watchAreFriends(
          firstUserId: currentUserId,
          secondUserId: profileId,
        ),
        builder: (context, snapshot) {
          if (snapshot.data != true) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onRecommend,
                icon: const Icon(Icons.recommend_outlined),
                label: const Text('Recommend a title'),
              ),
            ),
          );
        },
      );
}

class _ProfileLibrary extends StatelessWidget {
  const _ProfileLibrary({
    required this.profile,
    required this.currentUserId,
    required this.isOwnProfile,
    required this.socialRepository,
    required this.libraryRepository,
  });

  final SocialProfile profile;
  final String currentUserId;
  final bool isOwnProfile;
  final SocialRepository socialRepository;
  final LibraryRepository libraryRepository;

  @override
  Widget build(BuildContext context) {
    if (isOwnProfile) return _libraryStream(context);
    return StreamBuilder<FollowRelation?>(
      stream: socialRepository.watchRelation(
        followerId: currentUserId,
        followedId: profile.id,
      ),
      builder: (context, snapshot) {
        final canView = profile.listIsPublic ||
            snapshot.data?.state == FollowState.accepted;
        if (!canView) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.data?.state == FollowState.pending
                    ? 'This list is for approved followers. Your follow '
                        'request is waiting for approval.'
                    : 'This list is for approved followers. Follow this '
                        'account and wait for approval to see it.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return _libraryStream(context);
      },
    );
  }

  Widget _libraryStream(BuildContext context) =>
      StreamBuilder<Map<String, LibraryEntry>>(
        stream: libraryRepository.watchLibrary(profile.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'This list is not available. Check your access and try again.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snapshot.data!.values.toList()
            ..sort((left, right) => left.item.title
                .toLowerCase()
                .compareTo(right.item.title.toLowerCase()));
          if (entries.isEmpty) {
            return const Center(child: Text('This list is empty.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.local_movies_outlined),
                  title: Text(entry.item.title),
                  subtitle: Text(entry.status.label),
                ),
              );
            },
          );
        },
      );
}
