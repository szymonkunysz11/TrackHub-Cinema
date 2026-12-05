import 'package:flutter/material.dart';

import '../../auth/domain/app_user.dart';
import '../../notifications/domain/notification_repository.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../social/domain/social_profile.dart';
import '../../social/domain/social_repository.dart';
import '../../social/presentation/connections_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.user,
    required this.onOpenAuth,
    required this.onSignOut,
    required this.socialRepository,
    required this.profile,
    this.profileError,
    required this.onOpenPeople,
    required this.onOpenConnections,
    required this.onSetListVisibility,
    required this.onOpenNotifications,
    required this.notificationRepository,
    required this.isSavingListVisibility,
    super.key,
  });

  final AppUser? user;
  final VoidCallback onOpenAuth;
  final Future<void> Function() onSignOut;
  final SocialRepository socialRepository;
  final SocialProfile? profile;
  final String? profileError;
  final VoidCallback onOpenPeople;
  final ValueChanged<int> onOpenConnections;
  final ValueChanged<ListVisibility> onSetListVisibility;
  final VoidCallback onOpenNotifications;
  final NotificationRepository notificationRepository;
  final bool isSavingListVisibility;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 12),
          Text(
            'Your Profile',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    child: Icon(Icons.person_outline, size: 30),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    user?.displayName ?? 'Sign in to TrackHub Cinema',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    user?.email ??
                        'Sync your lists, reviews, and discussions across devices.',
                  ),
                  const SizedBox(height: 18),
                  if (user == null)
                    FilledButton.icon(
                      onPressed: onOpenAuth,
                      icon: const Icon(Icons.login),
                      label: const Text('Sign In or Create Account'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: onSignOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign Out'),
                    ),
                ],
              ),
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 18),
            if (profileError != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: Text(profileError!),
                ),
              ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.visibility_outlined),
                    title: const Text('Who can see your lists?'),
                    subtitle: const Text(
                      'Follow requests always need your approval.',
                    ),
                    trailing: DropdownButton<ListVisibility>(
                      value: profile?.listVisibility ??
                          ListVisibility.followersOnly,
                      onChanged: isSavingListVisibility || profile == null
                          ? null
                          : (value) {
                              if (value != null) onSetListVisibility(value);
                            },
                      items: [
                        for (final visibility in ListVisibility.values)
                          DropdownMenuItem(
                            value: visibility,
                            child: Text(visibility.label),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: const Text('Find People'),
                    subtitle: const Text(
                      'Search profiles and send follow requests.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onOpenPeople,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.notifications_outlined),
                    title: const Text('Notifications'),
                    subtitle: const Text('View activity from your community.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onOpenNotifications,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Push notification settings',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            NotificationPreferencesCard(
              userId: user!.id,
              repository: notificationRepository,
            ),
            const SizedBox(height: 18),
            Text(
              'Connections',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.group_outlined),
                    title: const Text('Followers'),
                    subtitle: const Text('See who follows you.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        onOpenConnections(ConnectionsScreen.followersTab),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: const Text('Following'),
                    subtitle: const Text('See the people you follow.'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        onOpenConnections(ConnectionsScreen.followingTab),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Follow requests',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _IncomingFollowRequests(
              userId: user!.id,
              repository: socialRepository,
            ),
          ],
        ],
      );
}

class _IncomingFollowRequests extends StatelessWidget {
  const _IncomingFollowRequests({
    required this.userId,
    required this.repository,
  });

  final String userId;
  final SocialRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<FollowRelation>>(
        stream: repository.watchIncomingRequests(userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Card(
              child: ListTile(
                leading: Icon(Icons.error_outline),
                title: Text('Could not load follow requests.'),
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Card(
              child: ListTile(
                leading: Icon(Icons.inbox_outlined),
                title: Text('No pending requests.'),
              ),
            );
          }
          return Column(
            children: [
              for (final request in snapshot.data!)
                _FollowRequestTile(
                  request: request,
                  repository: repository,
                ),
            ],
          );
        },
      );
}

class _FollowRequestTile extends StatelessWidget {
  const _FollowRequestTile({
    required this.request,
    required this.repository,
  });

  final FollowRelation request;
  final SocialRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<SocialProfile?>(
        stream: repository.watchProfile(
          userId: request.followerId,
          fallbackDisplayName: 'Movie fan',
        ),
        builder: (context, snapshot) => Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(snapshot.data?.displayName ?? 'Movie fan'),
            subtitle: const Text('Wants to follow your account'),
            trailing: Wrap(
              spacing: 4,
              children: [
                IconButton(
                  tooltip: 'Approve follow request',
                  onPressed: () => _respond(context, accept: true),
                  icon: const Icon(Icons.check),
                ),
                IconButton(
                  tooltip: 'Decline follow request',
                  onPressed: () => _respond(context, accept: false),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _respond(BuildContext context, {required bool accept}) async {
    try {
      await repository.respondToFollowRequest(
        followerId: request.followerId,
        followedId: request.followedId,
        accept: accept,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this request.')),
        );
      }
    }
  }
}
