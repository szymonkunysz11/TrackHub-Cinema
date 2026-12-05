class SocialProfile {
  const SocialProfile({
    required this.id,
    required this.displayName,
    required this.listVisibility,
  });

  final String id;
  final String displayName;
  final ListVisibility listVisibility;

  bool get listIsPublic => listVisibility == ListVisibility.public;
}

enum ListVisibility {
  public,
  followersOnly;

  String get label => switch (this) {
        ListVisibility.public => 'Public list',
        ListVisibility.followersOnly => 'Followers only',
      };

  String get firestoreValue => switch (this) {
        ListVisibility.public => 'public',
        ListVisibility.followersOnly => 'followers',
      };

  static ListVisibility fromValue(Object? value) =>
      value == 'public' ? ListVisibility.public : ListVisibility.followersOnly;
}

enum FollowState { none, pending, accepted }

class FollowRelation {
  const FollowRelation({
    required this.followerId,
    required this.followedId,
    required this.state,
  });

  final String followerId;
  final String followedId;
  final FollowState state;
}
