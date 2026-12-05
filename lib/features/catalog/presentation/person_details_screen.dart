import 'package:flutter/material.dart';

import '../../../shared/widgets/media_card.dart';
import '../domain/catalog_repository.dart';
import '../domain/media_item.dart';
import '../domain/person.dart';

class PersonDetailsScreen extends StatefulWidget {
  const PersonDetailsScreen({
    required this.person,
    required this.catalogRepository,
    required this.library,
    required this.onSetStatus,
    required this.onOpenMedia,
    super.key,
  });

  final Person person;
  final CatalogRepository catalogRepository;
  final Map<String, LibraryStatus> library;
  final void Function(MediaItem item, LibraryStatus status) onSetStatus;
  final ValueChanged<MediaItem> onOpenMedia;

  @override
  State<PersonDetailsScreen> createState() => _PersonDetailsScreenState();
}

class _PersonDetailsScreenState extends State<PersonDetailsScreen> {
  late Future<PersonDetails> _detailsFuture;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  void _loadDetails() {
    _detailsFuture = widget.catalogRepository.getPersonDetails(widget.person);
  }

  @override
  Widget build(BuildContext context) {
    final columns = switch (MediaQuery.sizeOf(context).width) {
      >= 1050 => 4,
      >= 650 => 3,
      _ => 2,
    };

    return Scaffold(
      appBar: AppBar(title: Text(widget.person.name)),
      body: FutureBuilder<PersonDetails>(
        future: _detailsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Could not load this person’s details. Check your '
                      'connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(_loadDetails),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final details = snapshot.data!;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(24),
                sliver: SliverToBoxAdapter(
                  child: _PersonBio(details: details),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'Movies & Shows',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (details.filmography.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text('No movies or shows found for this person.'),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      mainAxisExtent: 350,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = details.filmography[index];
                        return MediaCard(
                          item: item,
                          status: widget.library[item.id],
                          onSetStatus: (status) =>
                              widget.onSetStatus(item, status),
                          onOpenDetails: () => widget.onOpenMedia(item),
                        );
                      },
                      childCount: details.filmography.length,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PersonBio extends StatelessWidget {
  const _PersonBio({required this.details});

  final PersonDetails details;

  @override
  Widget build(BuildContext context) {
    final person = details.person;
    final theme = Theme.of(context);
    final facts = [
      if (person.knownForDepartment?.isNotEmpty == true)
        person.knownForDepartment!,
      if (details.birthday != null) 'Born ${_formatDate(details.birthday!)}',
      if (details.placeOfBirth?.isNotEmpty == true) details.placeOfBirth!,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 130,
                height: 170,
                child: person.profileUrl == null
                    ? const ColoredBox(
                        color: Color(0xFF393342),
                        child: Icon(Icons.person_outline, size: 52),
                      )
                    : Image.network(
                        person.profileUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(
                          color: Color(0xFF393342),
                          child: Icon(Icons.person_outline, size: 52),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      facts.join(' · '),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'Biography',
          style:
              theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          details.biography.isEmpty
              ? 'No biography is available yet.'
              : details.biography,
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
