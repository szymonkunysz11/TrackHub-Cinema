import 'package:flutter/material.dart';

import '../../../shared/firestore_error_message.dart';
import '../domain/social_profile.dart';
import '../domain/social_repository.dart';

class PeopleSearchScreen extends StatefulWidget {
  const PeopleSearchScreen({
    required this.userId,
    required this.repository,
    required this.onOpenProfile,
    super.key,
  });

  final String userId;
  final SocialRepository repository;
  final ValueChanged<SocialProfile> onOpenProfile;

  @override
  State<PeopleSearchScreen> createState() => _PeopleSearchScreenState();
}

class _PeopleSearchScreenState extends State<PeopleSearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Find People')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onChanged: (query) => setState(() => _query = query.trim()),
                onSubmitted: (query) => setState(() => _query = query.trim()),
                decoration: InputDecoration(
                  labelText: 'Search by display name',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Search',
                    onPressed: () =>
                        setState(() => _query = _controller.text.trim()),
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _query.isEmpty
                  ? const Center(
                      child: Text('Search for someone by their display name.'),
                    )
                  : StreamBuilder<List<SocialProfile>>(
                      stream: widget.repository.searchProfiles(_query),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                firestoreReadErrorMessage(
                                  snapshot.error!,
                                  contentType: 'profiles',
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final profiles = snapshot.data!
                            .where((profile) => profile.id != widget.userId)
                            .toList();
                        if (profiles.isEmpty) {
                          return const Center(
                            child: Text('No matching profiles found.'),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          itemCount: profiles.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final profile = profiles[index];
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: const Icon(Icons.person_outline),
                                ),
                                title: Text(profile.displayName),
                                subtitle: Text(profile.listVisibility.label),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => widget.onOpenProfile(profile),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      );
}
