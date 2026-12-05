import 'media_item.dart';

class MediaDetails {
  const MediaDetails({
    required this.overview,
    required this.genres,
    required this.cast,
    this.collection,
    this.releaseDate,
    this.runtimeMinutes,
    this.seasonCount,
    this.status,
  });

  final String overview;
  final List<String> genres;
  final List<CastMember> cast;
  final MediaCollection? collection;
  final DateTime? releaseDate;
  final int? runtimeMinutes;
  final int? seasonCount;
  final String? status;
}

class MediaCollection {
  const MediaCollection({
    required this.name,
    required this.items,
  });

  final String name;
  final List<MediaItem> items;
}

class CastMember {
  const CastMember({
    required this.name,
    required this.character,
    this.personId,
    this.profileUrl,
  });

  final String name;
  final String character;
  final int? personId;
  final String? profileUrl;
}
