class MediaRecommendation {
  const MediaRecommendation({
    required this.id,
    required this.title,
    required this.kind,
    required this.posterUrl,
    required this.year,
    required this.score,
  });

  final String id;
  final String title;
  final String kind;
  final String? posterUrl;
  final int? year;
  final double score;
}
