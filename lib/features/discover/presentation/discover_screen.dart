import 'package:flutter/material.dart';

import '../../catalog/data/tmdb_catalog_repository.dart';
import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/domain/media_item.dart';
import '../../catalog/domain/person.dart';
import '../../../shared/widgets/media_card.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    required this.catalogRepository,
    required this.library,
    required this.onSetStatus,
    required this.onOpenMedia,
    required this.onOpenPerson,
    this.onRecommend,
    this.onCreateDiscussion,
    super.key,
  });

  final CatalogRepository catalogRepository;
  final Map<String, LibraryStatus> library;
  final void Function(MediaItem item, LibraryStatus status) onSetStatus;
  final ValueChanged<MediaItem> onOpenMedia;
  final ValueChanged<Person> onOpenPerson;
  final ValueChanged<MediaItem>? onRecommend;
  final ValueChanged<MediaItem>? onCreateDiscussion;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _searchController = TextEditingController();
  late Future<List<MediaItem>> _mediaFuture;
  Future<Person?>? _personFuture;
  String? _searchQuery;
  _CatalogFeed _selectedFeed = _CatalogFeed.trending;

  @override
  void initState() {
    super.initState();
    _mediaFuture = widget.catalogRepository.getTrending();
  }

  @override
  void didUpdateWidget(covariant DiscoverScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalogRepository != widget.catalogRepository) {
      _loadMedia(_searchQuery);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadMedia(String? query) {
    setState(() {
      _searchQuery = query;
      _mediaFuture = query == null
          ? _loadSelectedFeed()
          : widget.catalogRepository.search(query);
      _personFuture =
          query == null ? null : widget.catalogRepository.searchPerson(query);
    });
  }

  Future<List<MediaItem>> _loadSelectedFeed() => switch (_selectedFeed) {
        _CatalogFeed.trending => widget.catalogRepository.getTrending(),
        _CatalogFeed.newReleases => widget.catalogRepository.getNewReleases(),
        _CatalogFeed.discover => widget.catalogRepository.getDiscoverPicks(),
      };

  void _selectFeed(_CatalogFeed feed) {
    setState(() {
      _selectedFeed = feed;
      _searchQuery = null;
      _personFuture = null;
      _searchController.clear();
      _mediaFuture = _loadSelectedFeed();
    });
  }

  void _openDetails(MediaItem item) {
    widget.onOpenMedia(item);
  }

  String get _sectionTitle => _searchQuery != null
      ? 'Search Results'
      : switch (_selectedFeed) {
          _CatalogFeed.trending => 'Trending This Week',
          _CatalogFeed.newReleases => 'New & On Air',
          _CatalogFeed.discover => 'Discover Picks',
        };

  String _errorMessage(Object error) => switch (error) {
        TmdbApiException(:final statusCode) when statusCode == 401 =>
          'TMDB rejected the access token. Check TMDB_READ_TOKEN in .env.',
        TmdbApiException(:final statusCode) when statusCode == 429 =>
          'TMDB rate limit reached. Please wait and try again.',
        TmdbApiException() =>
          'TMDB could not load titles. Please try again later.',
        _ => 'Could not load titles. Check your connection and TMDB setup.',
      };

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1050
        ? 4
        : width >= 650
            ? 3
            : 2;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.theaters,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'TRACKHUB CINEMA',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            letterSpacing: 2.2,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Text(
                  'Your next favorite\nstarts here.',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Discover movies and shows. Track, rate, and discuss.',
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(color: Colors.white60),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (query) => _loadMedia(
                    query.trim().isEmpty ? null : query.trim(),
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Search movies, shows, or actors',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
                const SizedBox(height: 30),
                if (_searchQuery == null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final feed in _CatalogFeed.values)
                        ChoiceChip(
                          label: Text(feed.label),
                          selected: _selectedFeed == feed,
                          onSelected: (_) => _selectFeed(feed),
                        ),
                    ],
                  ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _sectionTitle,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (_searchQuery != null)
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          _loadMedia(null);
                        },
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        if (_personFuture != null)
          SliverToBoxAdapter(
            child: FutureBuilder<Person?>(
              future: _personFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: _CatalogMessage(
                      message: 'Actor search is unavailable. '
                          'Movie and show results are still shown.',
                      actionLabel: 'Retry',
                      onAction: () => _loadMedia(_searchQuery),
                    ),
                  );
                }
                final person = snapshot.data;
                if (person == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                  child: _PersonResultCard(
                    person: person,
                    onTap: () => widget.onOpenPerson(person),
                  ),
                );
              },
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          sliver: FutureBuilder<List<MediaItem>>(
            future: _mediaFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                );
              }

              if (snapshot.hasError) {
                return SliverToBoxAdapter(
                  child: _CatalogMessage(
                    message: _errorMessage(snapshot.error!),
                    actionLabel: 'Retry',
                    onAction: () => _loadMedia(_searchQuery),
                  ),
                );
              }

              final items = snapshot.data ?? const <MediaItem>[];
              if (items.isEmpty) {
                return const SliverToBoxAdapter(
                  child: _CatalogMessage(
                    message: 'No titles found. Try another search.',
                  ),
                );
              }

              return SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: 370,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = items[index];
                    return MediaCard(
                      item: item,
                      status: widget.library[item.id],
                      onSetStatus: (status) => widget.onSetStatus(item, status),
                      onOpenDetails: () => _openDetails(item),
                      onRecommend: widget.onRecommend == null
                          ? null
                          : () => widget.onRecommend!(item),
                      onCreateDiscussion: widget.onCreateDiscussion == null
                          ? null
                          : () => widget.onCreateDiscussion!(item),
                    );
                  },
                  childCount: items.length,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PersonResultCard extends StatelessWidget {
  const _PersonResultCard({required this.person, required this.onTap});

  final Person person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: CircleAvatar(
            radius: 28,
            foregroundImage: person.profileUrl == null
                ? null
                : NetworkImage(person.profileUrl!),
            child: person.profileUrl == null
                ? const Icon(Icons.person_outline)
                : null,
          ),
          title: Text(person.name),
          subtitle: Text(
            [
              'Person',
              if (person.knownForDepartment?.isNotEmpty == true)
                'Known for ${person.knownForDepartment}',
            ].join(' · '),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
}

enum _CatalogFeed {
  trending('Trending'),
  newReleases('New & On Air'),
  discover('Discover');

  const _CatalogFeed(this.label);

  final String label;
}

class _CatalogMessage extends StatelessWidget {
  const _CatalogMessage({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        children: [
          const Icon(
            Icons.local_movies_outlined,
            size: 40,
            color: Colors.white54,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
