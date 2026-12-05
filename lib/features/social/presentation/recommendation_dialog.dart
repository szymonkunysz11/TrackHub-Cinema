import 'package:flutter/material.dart';

import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/domain/media_item.dart';
import '../../library/domain/library_entry.dart';
import '../../library/domain/user_review.dart';

class RecommendationDialog extends StatefulWidget {
  const RecommendationDialog({
    required this.recipientName,
    required this.catalogRepository,
    required this.library,
    required this.reviews,
    super.key,
  });

  final String recipientName;
  final CatalogRepository catalogRepository;
  final Map<String, LibraryEntry> library;
  final Map<String, UserReview> reviews;

  @override
  State<RecommendationDialog> createState() => _RecommendationDialogState();
}

class _RecommendationDialogState extends State<RecommendationDialog> {
  final _searchController = TextEditingController();
  List<MediaItem>? _searchResults;
  MediaItem? _selected;
  bool _isSearching = false;
  String? _searchError;

  List<LibraryEntry> get _suggestions {
    final rated = widget.library.values
        .where((entry) => widget.reviews.containsKey(entry.item.id))
        .toList()
      ..sort(
        (left, right) => widget.reviews[right.item.id]!.score
            .compareTo(widget.reviews[left.item.id]!.score),
      );
    if (rated.isNotEmpty) return rated;
    return widget.library.values.toList()
      ..sort((left, right) => left.item.title
          .toLowerCase()
          .compareTo(right.item.title.toLowerCase()));
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _isSearching = true;
      _searchError = null;
      _selected = null;
    });
    try {
      final results = await widget.catalogRepository.search(query);
      if (mounted) setState(() => _searchResults = results);
    } catch (error) {
      if (mounted) {
        setState(() {
          _searchResults = const [];
          _searchError = 'Search failed. Check your connection and try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Recommend a title to ${widget.recipientName}'),
        content: SizedBox(
          width: 520,
          height: 480,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        labelText: 'Search movies and shows',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Search titles',
                    onPressed: _isSearching ? null : _search,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_isSearching) const LinearProgressIndicator(),
              if (_searchError != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_searchError!),
                ),
              Expanded(
                child: _results.isEmpty
                    ? Center(
                        child: Text(
                          _searchResults == null && _suggestions.isEmpty
                              ? 'Your list is empty. Search for any title to recommend.'
                              : _searchResults != null
                                  ? 'No matching titles found.'
                                  : 'Your highest-rated titles appear here. '
                                      'Search to recommend any movie or show.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          final review = widget.reviews[item.id];
                          return ListTile(
                            selected: _selected?.id == item.id,
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: SizedBox(
                                width: 44,
                                height: 64,
                                child: item.posterUrl == null
                                    ? const ColoredBox(
                                        color: Color(0xFF393342),
                                        child: Icon(
                                          Icons.local_movies_outlined,
                                        ),
                                      )
                                    : Image.network(
                                        item.posterUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const ColoredBox(
                                          color: Color(0xFF393342),
                                          child: Icon(
                                            Icons.local_movies_outlined,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            title: Text(item.title),
                            subtitle: Text(
                              [
                                if (item.year != null) '${item.year}',
                                if (review != null)
                                  'Your rating: ${review.score}/10',
                                if (review == null) item.kind.name,
                              ].join(' · '),
                            ),
                            onTap: () => setState(() => _selected = item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _selected == null
                ? null
                : () => Navigator.of(context).pop(_selected),
            child: const Text('Send Recommendation'),
          ),
        ],
      );

  List<MediaItem> get _results =>
      _searchResults ??
      _suggestions.map((entry) => entry.item).toList(growable: false);
}
