import 'package:flutter/material.dart';

enum MediaKind { film, series }

enum LibraryStatus { watching, planned, completed }

extension LibraryStatusLabel on LibraryStatus {
  String get label => switch (this) {
        LibraryStatus.watching => 'Watching',
        LibraryStatus.planned => 'Plan to Watch',
        LibraryStatus.completed => 'Completed',
      };

  IconData get icon => switch (this) {
        LibraryStatus.watching => Icons.play_circle_outline,
        LibraryStatus.planned => Icons.bookmark_border,
        LibraryStatus.completed => Icons.check_circle_outline,
      };
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.title,
    required this.kind,
    required this.year,
    required this.score,
    required this.genres,
    required this.synopsis,
    required this.posterColor,
    this.posterUrl,
  });

  final String id;
  final String title;
  final MediaKind kind;
  final int? year;
  final double score;
  final List<String> genres;
  final String synopsis;
  final Color posterColor;
  final String? posterUrl;
}
