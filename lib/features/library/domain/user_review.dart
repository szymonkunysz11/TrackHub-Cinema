class UserReview {
  const UserReview({required this.score, required this.comment});

  final int score;
  final String comment;

  static String labelFor(int score) => switch (score) {
        1 => 'Awful',
        2 => 'Very bad',
        3 => 'Bad',
        4 => 'Poor',
        5 => 'Mediocre',
        6 => 'Fair',
        7 => 'Good',
        8 => 'Very good',
        9 => 'Excellent',
        10 => 'Perfect',
        _ => 'Choose a score',
      };
}
