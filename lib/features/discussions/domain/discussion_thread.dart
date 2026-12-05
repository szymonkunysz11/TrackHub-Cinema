import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../catalog/domain/media_item.dart';

class DiscussionThread {
  const DiscussionThread({
    required this.id,
    required this.title,
    required this.body,
    required this.authorId,
    required this.authorName,
    required this.replies,
    required this.category,
    required this.createdAt,
    required this.lastActivity,
    this.mediaId,
    this.mediaTitle,
    this.mediaKind,
    this.mediaPosterUrl,
    this.mediaYear,
    this.mediaScore,
  });

  final String id;
  final String title;
  final String body;
  final String authorId;
  final String authorName;
  final int replies;
  final String category;
  final DateTime createdAt;
  final DateTime lastActivity;
  final String? mediaId;
  final String? mediaTitle;
  final String? mediaKind;
  final String? mediaPosterUrl;
  final int? mediaYear;
  final double? mediaScore;

  factory DiscussionThread.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) {
    final createdAt = _dateTime(data['createdAt']) ?? DateTime.now();
    return DiscussionThread(
      id: id,
      title: data['title'] as String? ?? 'Untitled discussion',
      body: data['body'] as String? ?? '',
      authorId: data['authorId'] as String? ?? '',
      authorName: data['authorName'] as String? ?? 'Movie fan',
      replies: (data['replyCount'] as num?)?.toInt() ?? 0,
      category: data['category'] as String? ?? 'General',
      createdAt: createdAt,
      lastActivity: _dateTime(data['lastActivity']) ?? createdAt,
      mediaId: data['mediaId'] as String?,
      mediaTitle: data['mediaTitle'] as String?,
      mediaKind: data['mediaKind'] as String?,
      mediaPosterUrl: data['mediaPosterUrl'] as String?,
      mediaYear: (data['mediaYear'] as num?)?.toInt(),
      mediaScore: (data['mediaScore'] as num?)?.toDouble(),
    );
  }

  MediaItem? get linkedMediaItem {
    final id = mediaId;
    final title = mediaTitle;
    if (id == null || id.isEmpty || title == null || title.isEmpty) {
      return null;
    }

    final kind = switch (mediaKind) {
      'movie' => MediaKind.film,
      'tv' => MediaKind.series,
      _ when id.startsWith('movie-') => MediaKind.film,
      _ when id.startsWith('tv-') => MediaKind.series,
      _ => null,
    };
    if (kind == null) return null;

    return MediaItem(
      id: id,
      title: title,
      kind: kind,
      year: mediaYear,
      score: mediaScore ?? 0,
      genres: const [],
      synopsis: '',
      posterColor: const Color(0xFF393342),
      posterUrl: mediaPosterUrl?.isNotEmpty == true ? mediaPosterUrl : null,
    );
  }
}

class DiscussionReply {
  const DiscussionReply({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String body;
  final DateTime createdAt;

  factory DiscussionReply.fromDocument(
    String id,
    Map<String, dynamic> data,
  ) =>
      DiscussionReply(
        id: id,
        authorId: data['authorId'] as String? ?? '',
        authorName: data['authorName'] as String? ?? 'Movie fan',
        body: data['body'] as String? ?? '',
        createdAt: _dateTime(data['createdAt']) ?? DateTime.now(),
      );
}

DateTime? _dateTime(Object? value) {
  if (value is DateTime) return value;
  if (value is Timestamp) return value.toDate();
  return null;
}
