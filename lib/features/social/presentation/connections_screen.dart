import 'package:flutter/material.dart';

import '../../../shared/firestore_error_message.dart';
import '../domain/social_profile.dart';
import '../domain/social_repository.dart';

class ConnectionsScreen extends StatelessWidget {
  const ConnectionsScreen({
    required this.userId,
    required this.repository,
    required this.onOpenProfile,
    this.initialTab = 0,
    super.key,
  });

  static const followersTab = 0;
  static const followingTab = 1;

  final String userId;
  final SocialRepository repository;
  final ValueChanged<SocialProfile> onOpenProfile;
  final int initialTab;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Connections'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Followers'),
                Tab(text: 'Following'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _ConnectionList(
                stream: repository.watchFollowers(userId),
                emptyMessage: 'No one is following you yet.',
                onOpenProfile: onOpenProfile,
              ),
              _ConnectionList(
                stream: repository.watchFollowing(userId),
                emptyMessage: 'You are not following anyone yet.',
                onOpenProfile: onOpenProfile,
              ),
            ],
          ),
        ),
      );
}

class _ConnectionList extends StatelessWidget {
  const _ConnectionList({
    required this.stream,
    required this.emptyMessage,
    required this.onOpenProfile,
  });

  final Stream<List<SocialProfile>> stream;
  final String emptyMessage;
  final ValueChanged<SocialProfile> onOpenProfile;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SocialProfile>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  firestoreReadErrorMessage(
                    snapshot.error!,
                    contentType: 'connections',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final profiles = snapshot.data!;
          if (profiles.isEmpty) return Center(child: Text(emptyMessage));
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: profiles.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final profile = profiles[index];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(profile.displayName),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpenProfile(profile),
                ),
              );
            },
          );
        },
      );
}
