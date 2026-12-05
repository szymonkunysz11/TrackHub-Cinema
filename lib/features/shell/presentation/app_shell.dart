import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../auth/domain/app_user.dart';
import '../../auth/domain/auth_repository.dart';
import '../../catalog/domain/catalog_repository.dart';
import '../../catalog/domain/media_item.dart';
import '../../discussions/domain/discussion_repository.dart';
import '../../discussions/domain/discussion_thread.dart';
import '../../discussions/presentation/discussion_detail_screen.dart';
import '../../discussions/presentation/create_discussion_dialog.dart';
import '../../catalog/presentation/media_details_screen.dart';
import '../../catalog/presentation/person_details_screen.dart';
import '../../community/domain/community_reaction.dart';
import '../../community/presentation/discussions_screen.dart';
import '../../library/domain/user_review.dart';
import '../../library/domain/library_entry.dart';
import '../../library/domain/library_repository.dart';
import '../../library/domain/review_repository.dart';
import '../../catalog/domain/person.dart';
import '../../library/presentation/series_progress_dialog.dart';
import '../../auth/presentation/auth_screen.dart';
import '../../discover/presentation/discover_screen.dart';
import '../../library/presentation/library_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../../shared/firestore_error_message.dart';
import '../../social/domain/social_profile.dart';
import '../../social/domain/social_repository.dart';
import '../../social/domain/friend_recommendation.dart';
import '../../social/presentation/people_search_screen.dart';
import '../../social/presentation/social_profile_screen.dart';
import '../../social/presentation/connections_screen.dart';
import '../../social/domain/media_recommendation.dart';
import '../../social/presentation/recommendation_dialog.dart';
import '../../social/presentation/recommendation_friend_picker.dart';
import '../../notifications/domain/app_notification.dart';
import '../../notifications/domain/notification_repository.dart';
import '../../notifications/presentation/notifications_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    required this.authRepository,
    required this.catalogRepository,
    required this.libraryRepository,
    required this.reviewRepository,
    required this.discussionRepository,
    required this.communityReactionRepository,
    required this.socialRepository,
    required this.notificationRepository,
    super.key,
  });

  final AuthRepository authRepository;
  final CatalogRepository catalogRepository;
  final LibraryRepository libraryRepository;
  final ReviewRepository reviewRepository;
  final DiscussionRepository discussionRepository;
  final CommunityReactionRepository communityReactionRepository;
  final SocialRepository socialRepository;
  final NotificationRepository notificationRepository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late final LibraryRepository _libraryRepository = widget.libraryRepository;
  late final Stream<AppUser?> _authStream =
      widget.authRepository.authStateChanges;
  late final Stream<List<DiscussionThread>> _threadsStream =
      widget.discussionRepository.watchThreads();
  String? _cachedLibraryUserId;
  Stream<Map<String, LibraryEntry>>? _libraryStream;
  String? _cachedReviewUserId;
  Stream<Map<String, UserReview>>? _reviewStream;
  String? _cachedSocialUserId;
  Stream<SocialProfile?>? _socialProfileStream;
  String? _cachedRecommendationsUserId;
  Stream<List<FriendRecommendation>>? _recommendationsStream;
  bool _isSavingListVisibility = false;
  String? _pushUserId;
  String? _pushToken;
  StreamSubscription<AppUser?>? _pushAuthSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _pushOpenSubscription;
  StreamSubscription<RemoteMessage>? _pushMessageSubscription;
  Stream<SocialProfile?> get _emptySocialProfileStream => Stream.value(null);
  Stream<Map<String, LibraryEntry>> get _emptyLibraryStream =>
      Stream.value(const <String, LibraryEntry>{});
  Stream<Map<String, UserReview>> get _emptyReviewStream =>
      Stream.value(const <String, UserReview>{});

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isEmpty ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    _pushOpenSubscription = FirebaseMessaging.onMessageOpenedApp
        .listen((_) => _openNotifications());
    _pushMessageSubscription = FirebaseMessaging.onMessage.listen(
      _showForegroundPush,
      onError: (Object error, StackTrace stackTrace) {
        _reportError(error, stackTrace, 'receiving a foreground push');
      },
    );
    unawaited(_configureForegroundPush());
    _pushAuthSubscription = widget.authRepository.authStateChanges.listen(
      (user) => unawaited(_syncPushToken(user)),
      onError: (Object error, StackTrace stackTrace) {
        _reportError(error, stackTrace, 'observing authentication for push');
      },
    );
    unawaited(_handleInitialPush());
  }

  @override
  void dispose() {
    unawaited(_pushAuthSubscription?.cancel());
    unawaited(_tokenRefreshSubscription?.cancel());
    unawaited(_pushOpenSubscription?.cancel());
    unawaited(_pushMessageSubscription?.cancel());
    super.dispose();
  }

  Stream<Map<String, LibraryEntry>> _watchLibrary(String userId) {
    if (_cachedLibraryUserId != userId) {
      _cachedLibraryUserId = userId;
      _libraryStream = _libraryRepository.watchLibrary(userId);
    }
    return _libraryStream!;
  }

  Stream<Map<String, UserReview>> _watchUserReviews(String userId) {
    if (_cachedReviewUserId != userId) {
      _cachedReviewUserId = userId;
      _reviewStream = widget.reviewRepository.watchUserReviews(userId);
    }
    return _reviewStream!;
  }

  Stream<SocialProfile?> _watchSocialProfile(AppUser user) {
    if (_cachedSocialUserId != user.id) {
      _cachedSocialUserId = user.id;
      _socialProfileStream = widget.socialRepository.watchProfile(
        userId: user.id,
        fallbackDisplayName: _authorName(user),
      );
    }
    return _socialProfileStream!;
  }

  Stream<List<FriendRecommendation>> _watchRecommendations(AppUser user) {
    if (_cachedRecommendationsUserId != user.id) {
      _cachedRecommendationsUserId = user.id;
      _recommendationsStream =
          widget.socialRepository.watchRecommendations(user.id);
    }
    return _recommendationsStream!;
  }

  Future<void> _setListVisibility(
    AppUser user,
    ListVisibility visibility,
  ) async {
    setState(() => _isSavingListVisibility = true);
    try {
      await widget.socialRepository.setListVisibility(
        userId: user.id,
        displayName: _authorName(user),
        visibility: visibility,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'updating list visibility');
      _showMessage(
        firestoreWriteErrorMessage(error, contentType: 'list visibility'),
      );
    } finally {
      if (mounted) setState(() => _isSavingListVisibility = false);
    }
  }

  Future<void> _openPeople(
    AppUser? user,
    Map<String, LibraryEntry> entries,
    Map<String, UserReview> reviews,
  ) async {
    if (user == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PeopleSearchScreen(
          userId: user.id,
          repository: widget.socialRepository,
          onOpenProfile: (profile) =>
              _openSocialProfile(user, profile, entries, reviews),
        ),
      ),
    );
  }

  void _openSocialProfile(
    AppUser user,
    SocialProfile profile,
    Map<String, LibraryEntry> entries,
    Map<String, UserReview> reviews,
  ) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SocialProfileScreen(
            profile: profile,
            currentUserId: user.id,
            socialRepository: widget.socialRepository,
            libraryRepository: widget.libraryRepository,
            onRecommend: (profile) =>
                _recommendTitle(user, profile, entries, reviews),
          ),
        ),
      ),
    );
  }

  void _openConnections(
    AppUser user,
    Map<String, LibraryEntry> entries,
    Map<String, UserReview> reviews,
    int initialTab,
  ) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConnectionsScreen(
            userId: user.id,
            repository: widget.socialRepository,
            initialTab: initialTab,
            onOpenProfile: (profile) =>
                _openSocialProfile(user, profile, entries, reviews),
          ),
        ),
      ),
    );
  }

  Future<void> _recommendTitle(
    AppUser user,
    SocialProfile recipient,
    Map<String, LibraryEntry> entries,
    Map<String, UserReview> reviews,
  ) async {
    final item = await showDialog<MediaItem>(
      context: context,
      builder: (_) => RecommendationDialog(
        recipientName: recipient.displayName,
        catalogRepository: widget.catalogRepository,
        library: entries,
        reviews: reviews,
      ),
    );
    if (item == null) return;
    await _sendRecommendation(user, recipient, item);
  }

  Future<void> _recommendMediaToFriend(
    AppUser? user,
    MediaItem item,
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to recommend titles.');
      return;
    }
    final friend = await showDialog<SocialProfile>(
      context: context,
      builder: (_) => RecommendationFriendPicker(
        repository: widget.socialRepository,
        userId: user.id,
      ),
    );
    if (friend == null || !mounted) return;
    await _sendRecommendation(user, friend, item);
  }

  Future<void> _sendRecommendation(
    AppUser user,
    SocialProfile recipient,
    MediaItem item,
  ) async {
    try {
      await widget.socialRepository.sendRecommendation(
        senderId: user.id,
        senderName: _authorName(user),
        recipientId: recipient.id,
        recommendation: MediaRecommendation(
          id: item.id,
          title: item.title,
          kind: item.kind == MediaKind.film ? 'movie' : 'tv',
          posterUrl: item.posterUrl,
          year: item.year,
          score: item.score,
        ),
      );
      if (mounted) {
        _showMessage('Recommendation sent to ${recipient.displayName}.');
      }
    } on StateError catch (error, stackTrace) {
      _reportError(error, stackTrace, 'validating a recommendation');
      if (mounted) _showMessage(error.message.toString());
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'sending a recommendation');
      _showMessage('Could not send this recommendation. Please try again.');
    }
  }

  Future<void> _syncPushToken(AppUser? user) async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    if (_pushUserId != null && _pushUserId != user?.id && _pushToken != null) {
      try {
        await widget.notificationRepository.removePushToken(
          _pushUserId!,
          _pushToken!,
        );
      } catch (error, stackTrace) {
        _reportError(error, stackTrace, 'removing a previous push token');
      }
    }
    await _tokenRefreshSubscription?.cancel();
    _pushToken = null;
    _pushUserId = user?.id;
    if (user == null) return;

    try {
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;
      // FCM registration tokens are required by the Admin SDK's send APIs.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (widget.authRepository.currentUser?.id != user.id) return;
      if (token != null) {
        await widget.notificationRepository.savePushToken(user.id, token);
        _pushToken = token;
      }
      // ignore: deprecated_member_use
      _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
        (newToken) {
          unawaited(_saveRefreshedToken(user.id, newToken));
        },
        onError: (Object error, StackTrace stackTrace) {
          _reportError(error, stackTrace, 'refreshing the push token');
        },
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'registering for push notifications');
    }
  }

  Future<void> _configureForegroundPush() async {
    try {
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'configuring foreground push display');
    }
  }

  void _showForegroundPush(RemoteMessage message) {
    final title = message.notification?.title ??
        message.data['title'] as String? ??
        'TrackHub Cinema';
    final body = message.notification?.body ?? message.data['body'] as String?;
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(body == null || body.isEmpty ? title : '$title · $body'),
        action: SnackBarAction(
          label: 'View',
          onPressed: _openNotifications,
        ),
      ),
    );
  }

  Future<void> _saveRefreshedToken(String userId, String token) async {
    if (widget.authRepository.currentUser?.id != userId) return;
    try {
      await widget.notificationRepository.savePushToken(userId, token);
      _pushToken = token;
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'saving a refreshed push token');
    }
  }

  Future<void> _handleInitialPush() async {
    try {
      final message = await FirebaseMessaging.instance.getInitialMessage();
      if (message != null) _openNotifications();
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'handling an opened push notification');
    }
  }

  void _openNotifications() {
    if (mounted) setState(() => _selectedIndex = 3);
  }

  void _onOpenNotification(
    AppUser user,
    AppNotification notification,
    Map<String, LibraryStatus> library,
    Map<String, UserReview> reviews,
  ) {
    if (notification.type != NotificationType.recommendation ||
        notification.mediaId == null ||
        notification.mediaTitle == null) {
      return;
    }
    final item = MediaItem(
      id: notification.mediaId!,
      title: notification.mediaTitle!,
      kind: notification.mediaKind == 'tv' ? MediaKind.series : MediaKind.film,
      year: notification.mediaYear,
      score: notification.mediaScore ?? 0,
      genres: const [],
      synopsis: '',
      posterColor: const Color(0xFF393342),
      posterUrl: notification.mediaPosterUrl,
    );
    unawaited(
      _openMediaDetails(
        user: user,
        item: item,
        library: library,
        reviews: reviews,
      ),
    );
  }

  Future<void> _setStatus(
    AppUser? user,
    MediaItem item,
    LibraryStatus status,
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to save titles to your list.');
      return;
    }

    try {
      await _libraryRepository.setStatus(
        userId: user.id,
        item: item,
        status: status,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'saving a title to the library');
      _showMessage(_libraryWriteErrorMessage(error));
      return;
    }

    try {
      await widget.socialRepository.removeRecommendationsForMedia(
        recipientId: user.id,
        mediaId: item.id,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'removing a saved recommendation');
      _showMessage(
        'The title was added to My List, but its recommendation could not be '
        'removed. Please remove it manually and try again.',
      );
    }
  }

  Future<void> _removeRecommendation(
    AppUser user,
    String recommendationId,
  ) async {
    try {
      await widget.socialRepository.removeRecommendation(
        recipientId: user.id,
        recommendationId: recommendationId,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'removing a friend recommendation');
      _showMessage('Could not remove this recommendation. Please try again.');
    }
  }

  Future<void> _removeFromLibrary(AppUser? user, MediaItem item) async {
    if (user == null) {
      _showMessage('Sign in from Profile to manage your list.');
      return;
    }

    try {
      await _libraryRepository.remove(userId: user.id, mediaId: item.id);
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'removing a title from the library');
      _showMessage('Could not remove this title. Please try again.');
    }
  }

  Future<SeasonProgressUpdate?> _editSeasonProgress(
    AppUser? user,
    MediaItem item,
    int? currentSeasonNumber,
    int? currentEpisodeNumber,
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to track episode progress.');
      return null;
    }

    return showDialog<SeasonProgressUpdate>(
      context: context,
      builder: (context) => SeriesProgressDialog(
        item: item,
        catalogRepository: widget.catalogRepository,
        initialSeasonNumber: currentSeasonNumber,
        initialEpisodeNumber: currentEpisodeNumber,
      ),
    );
  }

  Future<bool> _saveEpisodeProgress(
    AppUser? user,
    MediaItem item,
    SeasonProgressUpdate update,
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to track episode progress.');
      return false;
    }
    try {
      await _libraryRepository.setEpisodePosition(
        userId: user.id,
        mediaId: item.id,
        seasonNumber: update.seasonNumber,
        episodeNumber: update.episodeNumber,
        releasedEpisodeCount: update.releasedEpisodeCount,
        releasedEpisodesBySeason: update.releasedEpisodesBySeason,
      );
      return true;
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'saving episode progress');
      _showMessage(_episodeProgressErrorMessage(error));
      return false;
    }
  }

  String _episodeProgressErrorMessage(Object error) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Firestore denied this progress update. Confirm that you are '
          'signed into the account that owns this list and that the current '
          'firestore.rules are published to the Firebase project selected by '
          'this app.';
    }
    if (error is FirebaseException && error.code == 'unauthenticated') {
      return 'Your session expired. Sign in again to update episode progress.';
    }
    if (error is StateError) {
      return 'This title is no longer in your list. Refresh My List and try again.';
    }
    return 'Could not update episode progress. Check your connection and try again.';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _libraryWriteErrorMessage(Object error) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Firestore denied this write. Publish the latest firestore.rules '
          'to Firebase project sceneit-7d732, then try again.';
    }
    if (error is FirebaseException && error.code == 'unauthenticated') {
      return 'Your session expired. Sign in again to update your list.';
    }
    return 'Could not update your list. Please try again.';
  }

  void _reportError(Object error, StackTrace stackTrace, String action) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'TrackHub Cinema library',
        context: ErrorDescription('while $action'),
      ),
    );
  }

  Future<void> _writeReview(
    AppUser? user,
    MediaItem item,
    UserReview? initialReview,
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to rate a title.');
      return;
    }

    final review = await showDialog<UserReview>(
      context: context,
      builder: (context) => ReviewDialog(
        title: item.title,
        initialReview: initialReview,
      ),
    );
    if (review == null || !mounted) return;
    try {
      await widget.reviewRepository.saveReview(
        userId: user.id,
        authorName: _authorName(user),
        item: item,
        review: review,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'saving a review');
      _showMessage(
        firestoreWriteErrorMessage(error, contentType: 'rating'),
      );
    }
  }

  Future<void> _openMediaDetails({
    required AppUser? user,
    required MediaItem item,
    required Map<String, LibraryStatus> library,
    required Map<String, UserReview> reviews,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MediaDetailsScreen(
            item: item,
            catalogRepository: widget.catalogRepository,
            status: library[item.id],
            initialReview: reviews[item.id],
            currentUser: user,
            authorName: user == null ? 'Movie fan' : _authorName(user),
            reviewRepository: widget.reviewRepository,
            discussionRepository: widget.discussionRepository,
            reactionRepository: widget.communityReactionRepository,
            onSetStatus: (status) => _setStatus(user, item, status),
            onWriteReview: () => _writeReview(user, item, reviews[item.id]),
            onOpenDiscussion: (thread) => _openDiscussionDetails(
              user: user,
              thread: thread,
              library: library,
              reviews: reviews,
            ),
            onCreateDiscussion: () => _createThread(
              user,
              const <String, LibraryEntry>{},
              initialMedia: item,
            ),
            onOpenMedia: (collectionItem) => _openMediaDetails(
              user: user,
              item: collectionItem,
              library: library,
              reviews: reviews,
            ),
            onOpenPerson: (person) => _openPersonDetails(
              user: user,
              person: person,
              library: library,
              reviews: reviews,
            ),
          ),
        ),
      );

  Future<void> _openPersonDetails({
    required AppUser? user,
    required Person person,
    required Map<String, LibraryStatus> library,
    required Map<String, UserReview> reviews,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PersonDetailsScreen(
            person: person,
            catalogRepository: widget.catalogRepository,
            library: library,
            onSetStatus: (item, status) => _setStatus(user, item, status),
            onOpenMedia: (item) => _openMediaDetails(
              user: user,
              item: item,
              library: library,
              reviews: reviews,
            ),
          ),
        ),
      );

  Future<void> _openDiscussionDetails({
    required AppUser? user,
    required DiscussionThread thread,
    required Map<String, LibraryStatus> library,
    required Map<String, UserReview> reviews,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DiscussionDetailScreen(
            thread: thread,
            repository: widget.discussionRepository,
            reactionRepository: widget.communityReactionRepository,
            currentUser: user,
            authorName: user == null ? 'Movie fan' : _authorName(user),
            onOpenMedia: (item) => _openMediaDetails(
              user: user,
              item: item,
              library: library,
              reviews: reviews,
            ),
          ),
        ),
      );

  Future<void> _createThread(
    AppUser? user,
    Map<String, LibraryEntry> entries,
    {MediaItem? initialMedia}
  ) async {
    if (user == null) {
      _showMessage('Sign in from Profile to start a discussion.');
      return;
    }

    final draft = await showDialog<NewDiscussionDraft>(
      context: context,
      builder: (context) => CreateDiscussionDialog(
        libraryItems: [
          for (final entry in entries.values
              .where((entry) => entry.status == LibraryStatus.completed))
            entry.item,
          for (final entry in entries.values
              .where((entry) => entry.status != LibraryStatus.completed))
            entry.item,
        ],
        catalogRepository: widget.catalogRepository,
        initialMedia: initialMedia,
      ),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.discussionRepository.createThread(
        authorId: user.id,
        authorName: _authorName(user),
        title: draft.title,
        body: draft.body,
        category: draft.category,
        mediaId: draft.mediaItem?.id,
        mediaTitle: draft.mediaItem?.title,
        mediaKind: draft.mediaItem == null
            ? null
            : draft.mediaItem!.kind == MediaKind.film
                ? 'movie'
                : 'tv',
        mediaPosterUrl: draft.mediaItem?.posterUrl,
        mediaYear: draft.mediaItem?.year,
        mediaScore: draft.mediaItem?.score,
      );
    } catch (error, stackTrace) {
      _reportError(error, stackTrace, 'creating a discussion');
      _showMessage(
        firestoreWriteErrorMessage(error, contentType: 'discussion'),
      );
    }
  }

  String _authorName(AppUser user) {
    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) return displayName;
    final emailName = user.email.trim().split('@').first.trim();
    if (emailName.isNotEmpty) return emailName;
    return 'Movie fan';
  }

  Future<void> _openAuth() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AuthScreen(authRepository: widget.authRepository),
      ),
    );
  }

  Future<void> _signOut() async {
    try {
      await widget.authRepository.signOut();
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not sign out: ${error.message}')),
        );
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'TrackHub Cinema authentication',
          context: ErrorDescription('while signing out'),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not sign out. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _authStream,
      initialData: widget.authRepository.currentUser,
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        return StreamBuilder<SocialProfile?>(
          stream: user == null
              ? _emptySocialProfileStream
              : _watchSocialProfile(user),
          builder: (context, socialProfileSnapshot) =>
              StreamBuilder<Map<String, UserReview>>(
            stream:
                user == null ? _emptyReviewStream : _watchUserReviews(user.id),
            builder: (context, reviewSnapshot) {
              final reviews =
                  reviewSnapshot.data ?? const <String, UserReview>{};
              return StreamBuilder<Map<String, LibraryEntry>>(
                stream:
                    user == null ? _emptyLibraryStream : _watchLibrary(user.id),
                builder: (context, librarySnapshot) {
                  final entries =
                      librarySnapshot.data ?? const <String, LibraryEntry>{};
                  final library = {
                    for (final entry in entries.values)
                      entry.item.id: entry.status,
                  };
                  final pages = <Widget>[
                    DiscoverScreen(
                      catalogRepository: widget.catalogRepository,
                      library: library,
                      onSetStatus: (item, status) =>
                          _setStatus(user, item, status),
                      onOpenMedia: (item) => _openMediaDetails(
                        user: user,
                        item: item,
                        library: library,
                        reviews: reviews,
                      ),
                      onOpenPerson: (person) => _openPersonDetails(
                        user: user,
                        person: person,
                        library: library,
                        reviews: reviews,
                      ),
                      onRecommend: user == null
                          ? null
                          : (item) => _recommendMediaToFriend(user, item),
                      onCreateDiscussion: (item) => _createThread(
                        user,
                        entries,
                        initialMedia: item,
                      ),
                    ),
                    LibraryScreen(
                      entries: entries,
                      catalogRepository: widget.catalogRepository,
                      reviews: reviews,
                      onSetStatus: (item, status) =>
                          _setStatus(user, item, status),
                      onRemove: (item) => _removeFromLibrary(user, item),
                      onWriteReview: (item) =>
                          _writeReview(user, item, reviews[item.id]),
                      onOpenDetails: (item) => _openMediaDetails(
                        user: user,
                        item: item,
                        library: library,
                        reviews: reviews,
                      ),
                      onRecommend: user == null
                          ? null
                          : (item) => _recommendMediaToFriend(user, item),
                      onCreateDiscussion: (item) => _createThread(
                        user,
                        entries,
                        initialMedia: item,
                      ),
                      recommendations:
                          user == null ? null : _watchRecommendations(user),
                      onRemoveRecommendation: user == null
                          ? null
                          : (id) => unawaited(
                                _removeRecommendation(user, id),
                              ),
                      onEditProgress:
                          (item, currentSeasonNumber, currentEpisodeNumber) =>
                              _editSeasonProgress(
                        user,
                        item,
                        currentSeasonNumber,
                        currentEpisodeNumber,
                      ),
                      onSaveProgress: (item, update) =>
                          _saveEpisodeProgress(user, item, update),
                      isLoading: user != null &&
                          librarySnapshot.connectionState ==
                              ConnectionState.waiting,
                      errorMessage: librarySnapshot.hasError
                          ? 'Could not load your list. Check your connection and Firestore rules.'
                          : null,
                    ),
                    StreamBuilder<List<DiscussionThread>>(
                      stream: _threadsStream,
                      builder: (context, threadSnapshot) => DiscussionsScreen(
                        threads: threadSnapshot.data ?? const [],
                        entries: entries,
                        repository: widget.discussionRepository,
                        reactionRepository: widget.communityReactionRepository,
                        currentUser: user,
                        authorName:
                            user == null ? 'Movie fan' : _authorName(user),
                        onCreateThread: () => _createThread(user, entries),
                        onOpenMedia: (item) => _openMediaDetails(
                          user: user,
                          item: item,
                          library: library,
                          reviews: reviews,
                        ),
                        isLoading: threadSnapshot.connectionState ==
                                ConnectionState.waiting &&
                            !threadSnapshot.hasData,
                        errorMessage: threadSnapshot.hasError
                            ? firestoreReadErrorMessage(
                                threadSnapshot.error!,
                                contentType: 'discussions',
                              )
                            : null,
                      ),
                    ),
                    _selectedIndex == 3
                        ? user == null
                            ? const Scaffold(
                                body: Center(
                                  child: Text(
                                    'Sign in to view your notifications.',
                                  ),
                                ),
                              )
                            : NotificationsScreen(
                                userId: user.id,
                                repository: widget.notificationRepository,
                                onOpenNotification: (notification) =>
                                    _onOpenNotification(
                                  user,
                                  notification,
                                  library,
                                  reviews,
                                ),
                              )
                        : const SizedBox.shrink(),
                    _selectedIndex == 4
                        ? user == null
                            ? ProfileScreen(
                                user: null,
                                onOpenAuth: _openAuth,
                                onSignOut: _signOut,
                                socialRepository: widget.socialRepository,
                                notificationRepository:
                                    widget.notificationRepository,
                                profile: null,
                                onOpenPeople: () {},
                                onOpenConnections: (_) {},
                                onSetListVisibility: (_) {},
                                onOpenNotifications: () {},
                                isSavingListVisibility: false,
                              )
                            : ProfileScreen(
                                user: user,
                                onOpenAuth: _openAuth,
                                onSignOut: _signOut,
                                socialRepository: widget.socialRepository,
                                notificationRepository:
                                    widget.notificationRepository,
                                profile: socialProfileSnapshot.data,
                                profileError: socialProfileSnapshot.hasError
                                    ? firestoreReadErrorMessage(
                                        socialProfileSnapshot.error!,
                                        contentType: 'your profile',
                                      )
                                    : null,
                                onOpenPeople: () =>
                                    _openPeople(user, entries, reviews),
                                onOpenConnections: (tab) => _openConnections(
                                  user,
                                  entries,
                                  reviews,
                                  tab,
                                ),
                                onSetListVisibility: (value) =>
                                    _setListVisibility(user, value),
                                onOpenNotifications: () =>
                                    setState(() => _selectedIndex = 3),
                                isSavingListVisibility: _isSavingListVisibility,
                              )
                        : const SizedBox.shrink(),
                  ];
                  const destinations = [
                    _Destination('Discover', Icons.local_movies_outlined,
                        Icons.local_movies),
                    _Destination(
                        'My List', Icons.bookmarks_outlined, Icons.bookmarks),
                    _Destination(
                        'Discussions', Icons.forum_outlined, Icons.forum),
                    _Destination(
                      'Notifications',
                      Icons.notifications_outlined,
                      Icons.notifications,
                    ),
                    _Destination('Profile', Icons.person_outline, Icons.person),
                  ];
                  final isWide = MediaQuery.sizeOf(context).width >= 760;

                  return Scaffold(
                    body: SafeArea(
                      child: Row(
                        children: [
                          if (isWide)
                            NavigationRail(
                              extended:
                                  MediaQuery.sizeOf(context).width >= 1100,
                              selectedIndex: _selectedIndex,
                              onDestinationSelected: (index) =>
                                  setState(() => _selectedIndex = index),
                              leading: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 24, 12, 32),
                                child: Icon(Icons.theaters,
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    size: 32),
                              ),
                              destinations: [
                                for (final destination in destinations)
                                  NavigationRailDestination(
                                    icon: Icon(destination.icon),
                                    selectedIcon:
                                        Icon(destination.selectedIcon),
                                    label: Text(destination.label),
                                  ),
                              ],
                            ),
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 1200),
                                child: IndexedStack(
                                    index: _selectedIndex, children: pages),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    bottomNavigationBar: isWide
                        ? null
                        : NavigationBar(
                            selectedIndex: _selectedIndex,
                            onDestinationSelected: (index) =>
                                setState(() => _selectedIndex = index),
                            destinations: [
                              for (final destination in destinations)
                                NavigationDestination(
                                  icon: Icon(destination.icon),
                                  selectedIcon: Icon(destination.selectedIcon),
                                  label: destination.label,
                                ),
                            ],
                          ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class ReviewDialog extends StatefulWidget {
  const ReviewDialog({required this.title, this.initialReview, super.key});

  final String title;
  final UserReview? initialReview;

  @override
  State<ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<ReviewDialog> {
  late int _score = widget.initialReview?.score ?? 0;
  late final _comment = TextEditingController(
    text: widget.initialReview?.comment ?? '',
  );

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Your Review · ${widget.title}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _score == 0
                ? 'Choose a score from 1 to 10'
                : '$_score / 10 · ${UserReview.labelFor(_score)}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: const Color(0xFFFFC857),
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var score = 1; score <= 10; score++)
                ChoiceChip(
                  label: Text('$score'),
                  selected: score == _score,
                  onSelected: (_) => setState(() => _score = score),
                ),
            ],
          ),
          TextField(
            controller: _comment,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Comment',
              hintText: 'What did you think of this title?',
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .secondaryContainer
                  .withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Public review: everyone can see your rating and comment. '
              'Your email address is not included.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _score == 0
              ? null
              : () => Navigator.pop(
                    context,
                    UserReview(score: _score, comment: _comment.text.trim()),
                  ),
          child: const Text('Save Review'),
        ),
      ],
    );
  }
}
