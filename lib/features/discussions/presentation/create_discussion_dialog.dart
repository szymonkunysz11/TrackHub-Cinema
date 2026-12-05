import 'package:flutter/material.dart';

import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/domain/media_item.dart';

class NewDiscussionDraft {
  const NewDiscussionDraft({
    required this.title,
    required this.body,
    required this.category,
    this.mediaItem,
  });

  final String title;
  final String body;
  final String category;
  final MediaItem? mediaItem;
}

class CreateDiscussionDialog extends StatefulWidget {
  const CreateDiscussionDialog({
    required this.libraryItems,
    required this.catalogRepository,
    this.initialMedia,
    super.key,
  });

  final List<MediaItem> libraryItems;
  final CatalogRepository catalogRepository;
  final MediaItem? initialMedia;

  @override
  State<CreateDiscussionDialog> createState() => _CreateDiscussionDialogState();
}

class _CreateDiscussionDialogState extends State<CreateDiscussionDialog> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _mediaSearchController = TextEditingController();
  String _category = 'General';
  MediaItem? _selectedMedia;
  List<MediaItem> _searchResults = const [];
  bool _isSearching = false;
  bool _hasSearched = false;
  String? _searchError;
  int _searchRequestId = 0;

  @override
  void initState() {
    super.initState();
    _selectedMedia = widget.initialMedia;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _mediaSearchController.dispose();
    super.dispose();
  }

  Future<void> _searchMedia() async {
    final query = _mediaSearchController.text.trim();
    if (query.isEmpty) return;
    final requestId = ++_searchRequestId;

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    try {
      final results = await widget.catalogRepository.search(query);
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
        _hasSearched = true;
      });
    } catch (error, stackTrace) {
      if (!mounted || requestId != _searchRequestId) return;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'discussion title search',
          context: ErrorDescription('while searching the media catalog'),
        ),
      );
      setState(() {
        _isSearching = false;
        _hasSearched = true;
        _searchError = 'Could not search titles. Check your connection.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _mediaSearchController.text.trim();
    final suggestions = query.isEmpty
        ? widget.libraryItems
        : _hasSearched
            ? _searchResults
            : const <MediaItem>[];
    return AlertDialog(
      title: const Text('New Discussion'),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                autofocus: true,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Title'),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: _bodyController,
                minLines: 3,
                maxLines: 6,
                maxLength: 5000,
                decoration: const InputDecoration(
                  labelText: 'What would you like to discuss?',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'General', child: Text('General')),
                  DropdownMenuItem(value: 'Movies', child: Text('Movies')),
                  DropdownMenuItem(value: 'TV Shows', child: Text('TV Shows')),
                  DropdownMenuItem(
                    value: 'Recommendations',
                    child: Text('Recommendations'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Link a title (optional)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (_selectedMedia != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    _selectedMedia!.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _selectedMedia!.kind == MediaKind.film
                        ? 'Movie'
                        : 'TV Show',
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove linked title',
                    onPressed: () => setState(() => _selectedMedia = null),
                    icon: const Icon(Icons.close),
                  ),
                )
              else ...[
                TextField(
                  controller: _mediaSearchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {
                    _searchRequestId++;
                    _isSearching = false;
                    _searchError = null;
                    _searchResults = const [];
                    _hasSearched = false;
                  }),
                  key: const ValueKey('discussion-media-search'),
                  onSubmitted: (_) => _searchMedia(),
                  decoration: InputDecoration(
                    labelText: 'Search movies and shows',
                    suffixIcon: IconButton(
                      tooltip: 'Search catalog',
                      onPressed: _isSearching ? null : _searchMedia,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
                if (_searchError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _searchError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  )
                else if (_isSearching)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(),
                  )
                else if (suggestions.isNotEmpty) ...[
                  for (final item in suggestions.take(5))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item.kind == MediaKind.film ? 'Movie' : 'TV Show',
                      ),
                      onTap: () => setState(() => _selectedMedia = item),
                    ),
                ] else if (query.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Press enter or search to find a title.'),
                  ),
              ],
              const SizedBox(height: 8),
              Text(
                'Linked discussions appear in My titles for people who have '
                'that title in their list.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _titleController.text.trim().isEmpty ||
                  _bodyController.text.trim().isEmpty
              ? null
              : () => Navigator.pop(
                    context,
                    NewDiscussionDraft(
                      title: _titleController.text.trim(),
                      body: _bodyController.text.trim(),
                      category: _category,
                      mediaItem: _selectedMedia,
                    ),
                  ),
          child: const Text('Create'),
        ),
      ],
    );
  }
}
