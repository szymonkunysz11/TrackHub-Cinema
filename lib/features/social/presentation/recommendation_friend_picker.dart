import 'package:flutter/material.dart';

import '../../../shared/firestore_error_message.dart';
import '../domain/social_profile.dart';
import '../domain/social_repository.dart';

class RecommendationFriendPicker extends StatefulWidget {
  const RecommendationFriendPicker({
    required this.repository,
    required this.userId,
    super.key,
  });

  final SocialRepository repository;
  final String userId;

  @override
  State<RecommendationFriendPicker> createState() =>
      _RecommendationFriendPickerState();
}

class _RecommendationFriendPickerState
    extends State<RecommendationFriendPicker> {
  String _query = '';
  late Stream<List<SocialProfile>> _friendsStream;

  @override
  void initState() {
    super.initState();
    _friendsStream = widget.repository.watchFriends(widget.userId);
  }

  @override
  void didUpdateWidget(covariant RecommendationFriendPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.userId != widget.userId) {
      _friendsStream = widget.repository.watchFriends(widget.userId);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Recommend to a friend'),
        content: SizedBox(
          width: 420,
          height: 420,
          child: StreamBuilder<List<SocialProfile>>(
            stream: _friendsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    firestoreReadErrorMessage(
                      snapshot.error!,
                      contentType: 'friends',
                    ),
                    textAlign: TextAlign.center,
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final friends = snapshot.data!;
              if (friends.isEmpty) {
                return const Center(
                  child: Text(
                    'You do not have any friends yet. Recommendations are '
                    'available after you both accept each other’s follow '
                    'requests.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final filteredFriends = friends
                  .where(
                    (profile) => profile.displayName
                        .toLowerCase()
                        .contains(_query.toLowerCase()),
                  )
                  .toList(growable: false);
              return Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search friends',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(() => _query = value.trim()),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: filteredFriends.isEmpty
                        ? const Center(child: Text('No matching friends.'))
                        : ListView.builder(
                            itemCount: filteredFriends.length,
                            itemBuilder: (context, index) {
                              final friend = filteredFriends[index];
                              return ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.person_outline),
                                ),
                                title: Text(friend.displayName),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.of(context).pop(friend),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      );
}
