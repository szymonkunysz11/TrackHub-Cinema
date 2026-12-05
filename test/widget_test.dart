import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:trackhub_cinema/app.dart';
import 'package:trackhub_cinema/features/auth/domain/app_user.dart';
import 'package:trackhub_cinema/features/auth/domain/auth_repository.dart';
import 'package:trackhub_cinema/features/catalog/data/demo_catalog.dart';
import 'package:trackhub_cinema/features/catalog/domain/catalog_repository.dart';
import 'package:trackhub_cinema/features/catalog/domain/media_details.dart';
import 'package:trackhub_cinema/features/catalog/domain/media_item.dart';
import 'package:trackhub_cinema/features/catalog/domain/person.dart';
import 'package:trackhub_cinema/features/catalog/domain/released_season.dart';
import 'package:trackhub_cinema/features/social/domain/social_profile.dart';
import 'package:trackhub_cinema/features/social/domain/social_repository.dart';
import 'package:trackhub_cinema/features/social/domain/media_recommendation.dart';
import 'package:trackhub_cinema/features/social/domain/friend_recommendation.dart';
import 'package:trackhub_cinema/features/social/presentation/connections_screen.dart';
import 'package:trackhub_cinema/features/social/presentation/people_search_screen.dart';
import 'package:trackhub_cinema/features/social/presentation/recommendation_friend_picker.dart';
import 'package:trackhub_cinema/features/social/presentation/recommendation_dialog.dart';
import 'package:trackhub_cinema/features/notifications/domain/app_notification.dart';
import 'package:trackhub_cinema/features/notifications/domain/notification_repository.dart';
import 'package:trackhub_cinema/features/discussions/domain/discussion_repository.dart';
import 'package:trackhub_cinema/features/discussions/domain/discussion_thread.dart';
import 'package:trackhub_cinema/features/discussions/presentation/create_discussion_dialog.dart';
import 'package:trackhub_cinema/features/community/presentation/discussions_screen.dart';
import 'package:trackhub_cinema/features/community/domain/community_reaction.dart';
import 'package:trackhub_cinema/features/discussions/presentation/discussion_detail_screen.dart';
import 'package:trackhub_cinema/features/library/domain/community_review.dart';
import 'package:trackhub_cinema/features/library/domain/library_entry.dart';
import 'package:trackhub_cinema/features/library/domain/library_repository.dart';
import 'package:trackhub_cinema/features/library/domain/review_repository.dart';
import 'package:trackhub_cinema/features/library/domain/user_review.dart';
import 'package:trackhub_cinema/shared/widgets/media_card.dart';
import 'package:trackhub_cinema/features/shell/presentation/app_shell.dart';
import 'package:trackhub_cinema/features/library/presentation/series_progress_dialog.dart';
import 'package:trackhub_cinema/features/library/presentation/library_screen.dart';

void main() {
  testWidgets('people search updates as the query is typed', (tester) async {
    final repository = _FakeSocialRepository()
      ..profiles['test-user'] = const SocialProfile(
        id: 'test-user',
        displayName: 'Test User',
        listVisibility: ListVisibility.followersOnly,
      )
      ..profiles['test2-user'] = const SocialProfile(
        id: 'test2-user',
        displayName: 'test2',
        listVisibility: ListVisibility.followersOnly,
      );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PeopleSearchScreen(
          userId: 'test-user',
          repository: repository,
          onOpenProfile: (_) {},
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'test2');
    await tester.pumpAndSettle();

    expect(find.text('test2').last, findsOneWidget);
  });

  testWidgets('connections screen lists followers and followed profiles',
      (tester) async {
    final repository = _FakeSocialRepository()
      ..profiles['follower'] = const SocialProfile(
        id: 'follower',
        displayName: 'Follower',
        listVisibility: ListVisibility.followersOnly,
      )
      ..profiles['followed'] = const SocialProfile(
        id: 'followed',
        displayName: 'Followed',
        listVisibility: ListVisibility.followersOnly,
      )
      ..relations['follower:current-user'] = const FollowRelation(
        followerId: 'follower',
        followedId: 'current-user',
        state: FollowState.accepted,
      )
      ..relations['current-user:followed'] = const FollowRelation(
        followerId: 'current-user',
        followedId: 'followed',
        state: FollowState.accepted,
      );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ConnectionsScreen(
          userId: 'current-user',
          repository: repository,
          onOpenProfile: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Follower'), findsOneWidget);
    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();
    expect(find.text('Followed'), findsOneWidget);
  });

  testWidgets('recommendation picker offers only mutual followers',
      (tester) async {
    final repository = _FakeSocialRepository()
      ..profiles['friend'] = const SocialProfile(
        id: 'friend',
        displayName: 'Mutual Friend',
        listVisibility: ListVisibility.followersOnly,
      )
      ..profiles['one-way'] = const SocialProfile(
        id: 'one-way',
        displayName: 'One Way',
        listVisibility: ListVisibility.followersOnly,
      )
      ..relations['current-user:friend'] = const FollowRelation(
        followerId: 'current-user',
        followedId: 'friend',
        state: FollowState.accepted,
      )
      ..relations['friend:current-user'] = const FollowRelation(
        followerId: 'friend',
        followedId: 'current-user',
        state: FollowState.accepted,
      )
      ..relations['current-user:one-way'] = const FollowRelation(
        followerId: 'current-user',
        followedId: 'one-way',
        state: FollowState.accepted,
      );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<SocialProfile>(
                context: context,
                builder: (_) => RecommendationFriendPicker(
                  repository: repository,
                  userId: 'current-user',
                ),
              ),
              child: const Text('Open picker'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();

    expect(find.text('Mutual Friend'), findsOneWidget);
    expect(find.text('One Way'), findsNothing);
  });

  testWidgets('recommendation dialog shows poster thumbnails', (tester) async {
    final catalog = _FakeCatalogRepository();
    final catalogItem = demoCatalog.first;
    final item = MediaItem(
      id: catalogItem.id,
      title: catalogItem.title,
      kind: catalogItem.kind,
      year: catalogItem.year,
      score: catalogItem.score,
      genres: catalogItem.genres,
      synopsis: catalogItem.synopsis,
      posterColor: catalogItem.posterColor,
      posterUrl: 'https://image.tmdb.org/t/p/w342/poster.jpg',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<MediaItem>(
                context: context,
                builder: (_) => RecommendationDialog(
                  recipientName: 'Friend',
                  catalogRepository: catalog,
                  library: {
                    item.id: LibraryEntry(
                      item: item,
                      status: LibraryStatus.completed,
                    ),
                  },
                  reviews: const {},
                ),
              ),
              child: const Text('Recommend'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Recommend'));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets(
      'My List shows friend recommendations and lets users dismiss '
      'or add them', (tester) async {
    final catalogItem = demoCatalog.first;
    final recommendation = FriendRecommendation(
      id: 'recommendation-1',
      senderId: 'friend',
      senderName: 'A Friend',
      media: MediaRecommendation(
        id: catalogItem.id,
        title: catalogItem.title,
        kind: 'movie',
        posterUrl: null,
        year: catalogItem.year,
        score: catalogItem.score,
      ),
    );
    LibraryStatus? selectedStatus;
    String? removedRecommendationId;
    final ownListItem = demoCatalog[1];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryScreen(
            entries: {
              ownListItem.id: LibraryEntry(
                item: ownListItem,
                status: LibraryStatus.planned,
              ),
            },
            catalogRepository: _FakeCatalogRepository(),
            reviews: const {},
            onSetStatus: (_, status) => selectedStatus = status,
            onRemove: (_) {},
            onWriteReview: (_) {},
            onOpenDetails: (_) {},
            recommendations: Stream.value([recommendation]),
            onRemoveRecommendation: (id) => removedRecommendationId = id,
            onEditProgress: (_, __, ___) async => null,
            onSaveProgress: (_, __) async => true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recommendations from friends'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Recommendations from friends'),
      300,
    );
    await tester.pumpAndSettle();
    expect(find.text('Recommendations from friends'), findsOneWidget);
    expect(find.textContaining('Recommended by A Friend'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(ownListItem.title)).dy,
      lessThan(tester.getTopLeft(find.text('Recommendations from friends')).dy),
    );

    await tester.tap(find.byTooltip('Add to My List'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watching').last);
    await tester.pumpAndSettle();
    expect(selectedStatus, LibraryStatus.watching);

    await tester.tap(find.byTooltip('Remove recommendation'));
    expect(removedRecommendationId, 'recommendation-1');
  });

  testWidgets('media cards expose the recommendation action', (tester) async {
    var recommended = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaCard(
            item: demoCatalog.first,
            status: null,
            onSetStatus: (_) {},
            onRecommend: () => recommended = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Recommend to a friend'));
    expect(recommended, isTrue);
  });

  testWidgets('media cards expose the start discussion action', (tester) async {
    var startedDiscussion = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaCard(
            item: demoCatalog.first,
            status: null,
            onSetStatus: (_) {},
            onCreateDiscussion: () => startedDiscussion = true,
          ),
        ),
      ),
    );

    expect(find.text('Discuss'), findsOneWidget);
    await tester.tap(find.text('Discuss'));
    expect(startedDiscussion, isTrue);
  });

  testWidgets('completed series cards hide episode progress', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 520,
            child: MediaCard(
              item: demoCatalog[1],
              status: LibraryStatus.completed,
              onSetStatus: (_) {},
              currentSeasonNumber: 4,
              currentEpisodeNumber: 20,
              releasedEpisodesBySeason: const {1: 8, 2: 10, 3: 12, 4: 20},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Season 4 · Episode 20 of 20'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('planned series cards hide episode progress', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 520,
            child: MediaCard(
              item: demoCatalog[1],
              status: LibraryStatus.planned,
              onSetStatus: (_) {},
              currentSeasonNumber: 4,
              currentEpisodeNumber: 20,
              releasedEpisodesBySeason: const {1: 8, 2: 10, 3: 12, 4: 20},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Season 4 · Episode 20 of 20'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('discussion dialog searches and links catalog titles',
      (tester) async {
    NewDiscussionDraft? draft;
    final catalog = _FakeCatalogRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                draft = await showDialog<NewDiscussionDraft>(
                  context: context,
                  builder: (_) => CreateDiscussionDialog(
                    libraryItems: const [],
                    catalogRepository: catalog,
                  ),
                );
              },
              child: const Text('Open discussion'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open discussion'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'My discussion');
    await tester.enterText(find.byType(TextField).at(1), 'Discussion body');
    await tester.enterText(
      find.byKey(const ValueKey('discussion-media-search')),
      'Dune',
    );
    await tester.tap(find.byTooltip('Search catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune: Part Two'));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(draft?.mediaItem?.id, 'dune-part-two');
  });

  testWidgets('followers-only lists require approval to expose',
      (tester) async {
    final user = const AppUser(
      id: 'current-user',
      email: 'current@example.com',
      displayName: 'Current User',
    );
    final authRepository = _FakeAuthRepository()..currentUser = user;
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository()
      ..profiles['private-user'] = const SocialProfile(
        id: 'private-user',
        displayName: 'Private Fan',
        listVisibility: ListVisibility.followersOnly,
      );
    addTearDown(socialRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
        notificationRepository: _FakeNotificationRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find People'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Private');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Private Fan'));
    await tester.pumpAndSettle();

    expect(find.text('Followers only'), findsOneWidget);
    expect(
      find.text(
        'This list is for approved followers. Follow this account and wait '
        'for approval to see it.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    expect(find.text('Requested'), findsOneWidget);
    expect(
      find.text(
        'This list is for approved followers. Your follow request is waiting '
        'for approval.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('profile owners can approve or decline follow requests',
      (tester) async {
    final authRepository = _FakeAuthRepository()
      ..currentUser = const AppUser(
        id: 'current-user',
        email: 'current@example.com',
        displayName: 'Current User',
      );
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository()
      ..relations['follower-one:current-user'] = const FollowRelation(
        followerId: 'follower-one',
        followedId: 'current-user',
        state: FollowState.pending,
      )
      ..relations['follower-two:current-user'] = const FollowRelation(
        followerId: 'follower-two',
        followedId: 'current-user',
        state: FollowState.pending,
      );
    addTearDown(socialRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
        notificationRepository: _FakeNotificationRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Follow requests'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Wants to follow your account'), findsNWidgets(2));
    final approveRequest = find.byTooltip('Approve follow request').first;
    await tester.ensureVisible(approveRequest);
    await tester.pumpAndSettle();
    await tester.tap(approveRequest);
    await tester.pumpAndSettle();
    expect(
      socialRepository.relations['follower-one:current-user']?.state,
      FollowState.accepted,
    );
    final declineRequest = find.byTooltip('Decline follow request');
    await tester.ensureVisible(declineRequest);
    await tester.pumpAndSettle();
    await tester.tap(declineRequest);
    await tester.pumpAndSettle();
    expect(
      socialRepository.relations,
      isNot(contains('follower-two:current-user')),
    );
  });

  testWidgets('public lists are visible before following', (tester) async {
    final authRepository = _FakeAuthRepository()
      ..currentUser = const AppUser(
        id: 'current-user',
        email: 'current@example.com',
        displayName: 'Current User',
      );
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository()
      ..entries[demoCatalog.first.id] = LibraryEntry(
        item: demoCatalog.first,
        status: LibraryStatus.completed,
      );
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository()
      ..profiles['public-user'] = const SocialProfile(
        id: 'public-user',
        displayName: 'Public Fan',
        listVisibility: ListVisibility.public,
      )
      ..relations['current-user:public-user'] = const FollowRelation(
        followerId: 'current-user',
        followedId: 'public-user',
        state: FollowState.accepted,
      )
      ..relations['public-user:current-user'] = const FollowRelation(
        followerId: 'public-user',
        followedId: 'current-user',
        state: FollowState.accepted,
      );
    addTearDown(socialRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
        notificationRepository: _FakeNotificationRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find People'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Public Fan');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Public Fan').last);
    await tester.pumpAndSettle();

    expect(find.text('Public list'), findsOneWidget);
    expect(find.text(demoCatalog.first.title), findsOneWidget);
    expect(find.text(LibraryStatus.completed.label), findsOneWidget);
    await tester.tap(find.text('Recommend a title'));
    await tester.pumpAndSettle();
    expect(find.text('Recommend a title to Public Fan'), findsOneWidget);
    await tester.tap(find.text('Dune: Part Two').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Recommendation'));
    await tester.pumpAndSettle();
    expect(socialRepository.sentRecommendations, hasLength(1));
    expect(
      socialRepository.sentRecommendations.single.item.id,
      demoCatalog.first.id,
    );
  });

  testWidgets('actor search opens a profile with clickable filmography',
      (tester) async {
    final authRepository = _FakeAuthRepository();
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository();
    addTearDown(socialRepository.dispose);
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Example Actor');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Example Actor'), findsNWidgets(2));

    await tester.tap(find.text('Example Actor').last);
    await tester.pumpAndSettle();
    expect(find.text('Biography'), findsOneWidget);
    expect(find.text('Example actor biography.'), findsOneWidget);
    expect(find.text('Movies & Shows'), findsOneWidget);
    expect(find.byType(MediaCard), findsOneWidget);

    final titleCard = find.byType(MediaCard).first;
    await tester.ensureVisible(titleCard);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: titleCard, matching: find.byType(InkWell)).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('New Discussion'), findsOneWidget);
  });

  test('legacy per-season progress migrates to one season/episode position',
      () {
    final entry = LibraryEntry.fromDocument({
      'mediaId': 'series-id',
      'title': 'Example Series',
      'type': 'tv',
      'status': 'watching',
      'seasonProgress': {'1': 8, '2': 10, '3': 12, '4': 19},
      'seasonEpisodeCounts': {'1': 8, '2': 10, '3': 12, '4': 20},
      'currentSeasonNumber': 4,
    });

    expect(entry.currentSeasonNumber, 4);
    expect(entry.currentEpisodeNumber, 20);
    expect(entry.releasedEpisodesBySeason[4], 20);
  });

  testWidgets('shows the discover screen', (tester) async {
    final authRepository = _FakeAuthRepository();
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );

    expect(find.text('Your next favorite\nstarts here.'), findsOneWidget);
    expect(find.text('Trending This Week'), findsOneWidget);
  });

  testWidgets('opening a discovered title shows its details and cast',
      (tester) async {
    final authRepository = _FakeAuthRepository();
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final item = demoCatalog.first;
    reviewRepository.communityReviews.add(
      CommunityReview(
        id: 'public-review-1',
        authorId: 'fan-1',
        authorName: 'Fan One',
        mediaId: item.id,
        score: 9,
        comment: 'A great community review.',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    final discussionRepository = _FakeDiscussionRepository()
      ..threads.add(
        DiscussionThread(
          id: 'dune-thread',
          title: 'Dune discussion',
          body: 'A conversation about the film.',
          authorId: 'fan-2',
          authorName: 'Fan Two',
          replies: 2,
          category: 'Movies',
          createdAt: DateTime(2026, 1, 2),
          lastActivity: DateTime(2026, 1, 2),
          mediaId: item.id,
          mediaTitle: item.title,
          mediaKind: 'movie',
          mediaPosterUrl: item.posterUrl,
          mediaYear: item.year,
          mediaScore: item.score,
        ),
      );
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: discussionRepository,
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune: Part Two').first);
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Movie Collection'), findsOneWidget);
    expect(find.text('Example Movie Collection'), findsOneWidget);
    await tester.ensureVisible(find.text('Collection Companion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collection Companion'));
    await tester.pumpAndSettle();
    expect(find.text('Collection Companion'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Top cast'), findsOneWidget);
    expect(find.text('Example Actor'), findsOneWidget);
    await tester.ensureVisible(find.text('Example Actor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Example Actor'));
    await tester.pumpAndSettle();
    expect(find.text('Biography'), findsOneWidget);
    expect(find.text('Example actor biography.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Community reviews'), findsOneWidget);
    await tester.ensureVisible(find.text('A great community review.'));
    await tester.pumpAndSettle();
    expect(find.text('Fan One'), findsOneWidget);
    expect(
      find.text('No discussions linked to this title yet.'),
      findsNothing,
    );
    expect(find.text('Dune discussion'), findsOneWidget);

    await tester.ensureVisible(find.text('Dune discussion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune discussion'));
    await tester.pumpAndSettle();
    expect(find.text('A conversation about the film.'), findsOneWidget);
    await tester.ensureVisible(find.text('View Dune: Part Two'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Dune: Part Two'));
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
  });

  testWidgets('community reviews sort, expand, and accept votes',
      (tester) async {
    const user = AppUser(
      id: 'test-user',
      email: 'fan@example.com',
      displayName: 'Movie Fan',
    );
    final authRepository = _FakeAuthRepository()..currentUser = user;
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final item = demoCatalog.first;
    for (var index = 0; index < 4; index++) {
      reviewRepository.communityReviews.add(
        CommunityReview(
          id: 'review-$index',
          authorId: 'fan-$index',
          authorName: 'Fan $index',
          mediaId: item.id,
          score: index + 6,
          comment: 'Review comment $index',
          createdAt: DateTime(2026, 1, index + 1),
        ),
      );
    }
    final reactionRepository = _FakeCommunityReactionRepository();

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: reactionRepository,
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune: Part Two').first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Top rated'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Top rated'));
    await tester.pumpAndSettle();
    expect(find.text('Review comment 3'), findsOneWidget);
    expect(find.text('Review comment 0'), findsNothing);

    final showAll = find.text('Show all 4 reviews');
    await tester.ensureVisible(showAll);
    await tester.tap(showAll);
    await tester.pumpAndSettle();
    for (var index = 0; index < 4; index++) {
      expect(find.text('Review comment $index'), findsOneWidget);
    }

    final likeButton = find.byTooltip('Like').first;
    await tester.ensureVisible(likeButton);
    await tester.tap(likeButton);
    await tester.pumpAndSettle();
    expect(
      reactionRepository
              .votes[reactionTargetKey(ReactionTarget.review, 'review-3')]
          ?['test-user'],
      CommunityVote.up,
    );
  });

  testWidgets('empty community sections show messages instead of loaders',
      (tester) async {
    final authRepository = _FakeAuthRepository();
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dune: Part Two').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Community reviews'));
    await tester.pumpAndSettle();

    expect(
      find.text('No reviews yet. Be the first to share your thoughts.'),
      findsOneWidget,
    );
    expect(
        find.text('No discussions linked to this title yet.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('discussion feeds show latest, trending, and matching titles',
      (tester) async {
    final now = DateTime.now();
    MediaItem? openedMedia;
    final threads = [
      DiscussionThread(
        id: 'old-popular',
        title: 'Popular thread',
        body: 'A busy older conversation.',
        authorId: 'fan-1',
        authorName: 'Fan One',
        replies: 20,
        category: 'Movies',
        createdAt: now.subtract(const Duration(days: 2)),
        lastActivity: now.subtract(const Duration(hours: 1)),
      ),
      DiscussionThread(
        id: 'new-linked',
        title: 'New linked thread',
        body: 'Talking about a title I watch.',
        authorId: 'fan-2',
        authorName: 'Fan Two',
        replies: 1,
        category: 'TV Shows',
        createdAt: now,
        lastActivity: now,
        mediaId: demoCatalog[1].id,
        mediaTitle: demoCatalog[1].title,
        mediaKind: 'tv',
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiscussionsScreen(
            threads: threads,
            entries: {
              demoCatalog[1].id: LibraryEntry(
                item: demoCatalog[1],
                status: LibraryStatus.watching,
              ),
            },
            repository: _FakeDiscussionRepository(),
            reactionRepository: _FakeCommunityReactionRepository(),
            currentUser: null,
            authorName: 'Movie fan',
            onCreateThread: () {},
            onOpenMedia: (item) => openedMedia = item,
          ),
        ),
      ),
    );

    expect(find.text('New linked thread'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Trending'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Popular thread')).dy,
      lessThan(tester.getTopLeft(find.text('New linked thread')).dy),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'My titles'));
    await tester.pumpAndSettle();
    expect(find.text('New linked thread'), findsOneWidget);
    expect(find.text('Popular thread'), findsNothing);
    await tester.ensureVisible(find.text('View ${demoCatalog[1].title}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View ${demoCatalog[1].title}'));
    expect(openedMedia?.id, demoCatalog[1].id);
  });

  testWidgets('discussion cards accept likes and dislikes', (tester) async {
    const user = AppUser(id: 'test-user', email: 'fan@example.com');
    final thread = DiscussionThread(
      id: 'thread-votes',
      title: 'A discussion with reactions',
      body: 'Vote on the discussion.',
      authorId: 'fan-2',
      authorName: 'Fan Two',
      replies: 0,
      category: 'Movies',
      createdAt: DateTime(2026, 1, 1),
      lastActivity: DateTime(2026, 1, 1),
      mediaId: demoCatalog.first.id,
      mediaTitle: demoCatalog.first.title,
      mediaKind: 'movie',
    );
    final reactions = _FakeCommunityReactionRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiscussionsScreen(
            threads: [thread],
            entries: const {},
            repository: _FakeDiscussionRepository(),
            reactionRepository: reactions,
            currentUser: user,
            authorName: 'Movie Fan',
            onCreateThread: () {},
            onOpenMedia: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Like').first);
    await tester.pumpAndSettle();
    final key = reactionTargetKey(ReactionTarget.thread, thread.id);
    expect(reactions.votes[key]?['test-user'], CommunityVote.up);

    await tester.tap(find.byTooltip('Dislike').first);
    await tester.pumpAndSettle();
    expect(reactions.votes[key]?['test-user'], CommunityVote.down);
  });

  testWidgets('authors can delete their own replies and discussions',
      (tester) async {
    final user = const AppUser(
      id: 'fan-1',
      email: 'fan@example.com',
      displayName: 'Fan One',
    );
    final repository = _FakeDiscussionRepository();
    final now = DateTime.now();
    final thread = DiscussionThread(
      id: 'thread-1',
      title: 'My thread',
      body: 'Discussion body',
      authorId: user.id,
      authorName: 'Fan One',
      replies: 1,
      category: 'Movies',
      createdAt: now,
      lastActivity: now,
    );
    repository.threads.add(thread);
    repository.replies[thread.id] = [
      DiscussionReply(
        id: 'reply-1',
        authorId: user.id,
        authorName: 'Fan One',
        body: 'My reply',
        createdAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: DiscussionDetailScreen(
          thread: thread,
          repository: repository,
          reactionRepository: _FakeCommunityReactionRepository(),
          currentUser: user,
          authorName: 'Fan One',
          onOpenMedia: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete reply'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repository.replies[thread.id], isEmpty);

    await tester.tap(find.byTooltip('Delete discussion'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repository.threads, isEmpty);
    expect(find.byType(DiscussionDetailScreen), findsNothing);
  });

  testWidgets('creates an account and updates the profile', (tester) async {
    final authRepository = _FakeAuthRepository();
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository();
    addTearDown(socialRepository.dispose);
    final notificationRepository = _FakeNotificationRepository();
    addTearDown(notificationRepository.dispose);
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
        notificationRepository: notificationRepository,
      ),
    );

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign In or Create Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New to TrackHub Cinema? Create an account'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Movie Fan');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'fan@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(authRepository.currentUser?.displayName, 'Movie Fan');
    expect(find.text('Movie Fan'), findsOneWidget);
    expect(find.text('fan@example.com'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    expect(
      socialRepository.profiles['test-user']?.listVisibility,
      ListVisibility.followersOnly,
    );
    await tester.tap(find.text('Followers only').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Public list').last);
    await tester.pumpAndSettle();
    expect(
      socialRepository.profiles['test-user']?.listVisibility,
      ListVisibility.public,
    );
    await tester.drag(find.text('Sign Out'), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Likes on your reviews'),
    );
    await tester.pumpAndSettle();
    expect(
        notificationRepository.preferences['test-user']?.reviewLikes, isFalse);
    await tester.drag(
      find.text('Push notification settings').first,
      const Offset(0, 900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In or Create Account'), findsOneWidget);
    expect(find.text('Stream has already been listened to.'), findsNothing);
  });

  testWidgets('notification center shows activity and marks it as read',
      (tester) async {
    final authRepository = _FakeAuthRepository()
      ..currentUser = const AppUser(
        id: 'test-user',
        email: 'fan@example.com',
        displayName: 'Movie Fan',
      );
    addTearDown(authRepository.dispose);
    final notificationRepository = _FakeNotificationRepository()
      ..notifications['test-user'] = [
        AppNotification(
          id: 'recommendation-1',
          type: NotificationType.recommendation,
          title: 'A friend recommended a title',
          body: 'Movie Fan recommended Dune: Part Two.',
          actorId: 'friend',
          actorName: 'Movie Fan',
          createdAt: DateTime(2026, 11, 17),
          isRead: false,
          mediaId: demoCatalog.first.id,
          mediaTitle: demoCatalog.first.title,
          mediaKind: 'movie',
          mediaPosterUrl: 'https://image.tmdb.org/t/p/w342/poster.jpg',
          mediaYear: 2024,
          mediaScore: 8.5,
        ),
      ];
    addTearDown(notificationRepository.dispose);
    final socialRepository = _FakeSocialRepository();
    addTearDown(socialRepository.dispose);
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: _FakeLibraryRepository(),
        reviewRepository: _FakeReviewRepository(),
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
        notificationRepository: notificationRepository,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.notifications_outlined));
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == 'NotificationsScreen',
      ),
      findsOneWidget,
    );
    expect(find.text(demoCatalog.first.title), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('TMDB 8.5/10'), findsOneWidget);
    expect(
      find.textContaining('Movie Fan recommended Dune: Part Two.'),
      findsOneWidget,
    );
    await tester.tap(find.text(demoCatalog.first.title));
    await tester.pumpAndSettle();
    expect(
      notificationRepository.notifications['test-user']!.single.isRead,
      isTrue,
    );
  });

  testWidgets('adds a discovered title to My List', (tester) async {
    final title = demoCatalog.first;
    final authRepository = _FakeAuthRepository()
      ..currentUser = const AppUser(
        id: 'test-user',
        email: 'fan@example.com',
        displayName: 'Movie Fan',
      );
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository();
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);
    final socialRepository = _FakeSocialRepository()
      ..recommendations['test-user'] = [
        FriendRecommendation(
          id: 'recommendation-1',
          senderId: 'friend',
          senderName: 'A Friend',
          media: MediaRecommendation(
            id: title.id,
            title: title.title,
            kind: 'movie',
            posterUrl: null,
            year: title.year,
            score: title.score,
          ),
        ),
      ];
    addTearDown(socialRepository.dispose);
    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: socialRepository,
      ),
    );
    await tester.pumpAndSettle();

    final firstCard = find.byType(MediaCard).first;
    final addButton = find.descendant(
      of: firstCard,
      matching: find.text('Add to List'),
    );
    await tester.ensureVisible(addButton);
    await tester.pumpAndSettle();
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plan to Watch').last);
    await tester.pumpAndSettle();

    expect(libraryRepository.entries, contains(demoCatalog.first.id));
    expect(socialRepository.recommendations['test-user'], isEmpty);

    await tester.tap(find.byIcon(Icons.bookmarks_outlined));
    await tester.pumpAndSettle();
    expect(find.text(demoCatalog.first.title), findsOneWidget);
  });

  testWidgets('episode position choices stop at released episodes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeriesProgressDialog(
            item: demoCatalog[1],
            catalogRepository: _FakeCatalogRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dropdowns = find.byType(DropdownButtonFormField<int>);
    expect(dropdowns, findsNWidgets(2));
    await tester.tap(dropdowns.last);
    await tester.pumpAndSettle();
    expect(find.text('8'), findsOneWidget);
    expect(find.text('9'), findsNothing);
  });

  testWidgets('rating scale shows the selected score description',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ReviewDialog(title: 'Example')),
      ),
    );

    await tester.tap(find.widgetWithText(ChoiceChip, '10'));
    await tester.pump();

    expect(find.text('10 / 10 · Perfect'), findsOneWidget);
    expect(find.text('Save Review'), findsOneWidget);
    expect(
      find.text(
        'Public review: everyone can see your rating and comment. '
        'Your email address is not included.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('completed title saves and shows a ten-point rating',
      (tester) async {
    final user = const AppUser(
      id: 'test-user',
      email: 'fan@example.com',
      displayName: 'Movie Fan',
    );
    final authRepository = _FakeAuthRepository()..currentUser = user;
    addTearDown(authRepository.dispose);
    final libraryRepository = _FakeLibraryRepository()
      ..entries[demoCatalog.first.id] = LibraryEntry(
        item: demoCatalog.first,
        status: LibraryStatus.completed,
      );
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmarks_outlined));
    await tester.pumpAndSettle();

    final completedFilter =
        find.widgetWithText(ChoiceChip, LibraryStatus.completed.label);
    await tester.tap(completedFilter);
    await tester.pumpAndSettle();
    final rateButton = find.descendant(
      of: find.byType(MediaCard).first,
      matching: find.text('Rate'),
    );
    await tester.ensureVisible(rateButton);
    await tester.pumpAndSettle();
    await tester.tap(rateButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '10'));
    await tester.pumpAndSettle();
    expect(find.text('10 / 10 · Perfect'), findsOneWidget);
    await tester.tap(find.text('Save Review'));
    await tester.pumpAndSettle();

    expect(find.byType(ReviewDialog), findsNothing);
    expect(reviewRepository.reviews[demoCatalog.first.id]?.score, 10);
    expect(find.text('Your rating: 10/10 · Perfect'), findsOneWidget);
  });

  testWidgets('watching series advances the season and episode position',
      (tester) async {
    final user = const AppUser(id: 'test-user', email: 'fan@example.com');
    final authRepository = _FakeAuthRepository()..currentUser = user;
    addTearDown(authRepository.dispose);
    final series = demoCatalog[1];
    final libraryRepository = _FakeLibraryRepository()
      ..entries[series.id] = LibraryEntry(
        item: series,
        status: LibraryStatus.watching,
      );
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmarks_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
      ChoiceChip,
      LibraryStatus.watching.label,
    ));
    await tester.pumpAndSettle();
    final addEpisode = find.byTooltip('Mark next episode watched');
    await tester.ensureVisible(addEpisode);
    await tester.pumpAndSettle();
    await tester.tap(addEpisode);
    await tester.pumpAndSettle();

    final entry = libraryRepository.entries[series.id]!;
    expect(entry.currentSeasonNumber, 1);
    expect(entry.currentEpisodeNumber, 1);
    expect(entry.releasedEpisodesBySeason[1], 8);
    expect(find.text('Season 1 · Episode 1 of 8'), findsOneWidget);

    for (var episode = 2; episode <= 8; episode++) {
      await tester.tap(addEpisode);
      await tester.pumpAndSettle();
    }
    expect(libraryRepository.entries[series.id]?.currentEpisodeNumber, 8);
    await tester.tap(addEpisode);
    await tester.pumpAndSettle();
    expect(libraryRepository.entries[series.id]?.currentSeasonNumber, 2);
    expect(libraryRepository.entries[series.id]?.currentEpisodeNumber, 1);
  });

  testWidgets(
      'My List opens title details and reflects manual progress immediately',
      (tester) async {
    final user = const AppUser(id: 'test-user', email: 'fan@example.com');
    final authRepository = _FakeAuthRepository()..currentUser = user;
    addTearDown(authRepository.dispose);
    final series = demoCatalog[1];
    final libraryRepository = _FakeLibraryRepository()
      ..entries[series.id] = LibraryEntry(
        item: series,
        status: LibraryStatus.watching,
        currentSeasonNumber: 1,
        currentEpisodeNumber: 2,
        releasedEpisodesBySeason: const {1: 8},
      );
    addTearDown(libraryRepository.dispose);
    final reviewRepository = _FakeReviewRepository();
    addTearDown(reviewRepository.dispose);

    await tester.pumpWidget(
      TrackHubCinemaApp(
        authRepository: authRepository,
        catalogRepository: _FakeCatalogRepository(),
        libraryRepository: libraryRepository,
        reviewRepository: reviewRepository,
        discussionRepository: _FakeDiscussionRepository(),
        communityReactionRepository: _FakeCommunityReactionRepository(),
        socialRepository: _FakeSocialRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bookmarks_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(
      ChoiceChip,
      LibraryStatus.watching.label,
    ));
    await tester.pumpAndSettle();

    final titleCard = find.byType(MediaCard).first;
    await tester.ensureVisible(titleCard);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: titleCard, matching: find.byType(InkWell)).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final edit = find.byTooltip('Edit season progress');
    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Season 4 · 20 aired').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('5').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Progress'));
    await tester.pumpAndSettle();

    expect(libraryRepository.entries[series.id]?.currentSeasonNumber, 4);
    expect(libraryRepository.entries[series.id]?.currentEpisodeNumber, 5);
    expect(find.text('Season 4 · Episode 5 of 20'), findsOneWidget);
    expect(libraryRepository.watchCalls, 1);
  });

  testWidgets('manual progress save retains selected season and episode',
      (tester) async {
    SeasonProgressUpdate? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                saved = await showDialog<SeasonProgressUpdate>(
                  context: context,
                  builder: (context) => SeriesProgressDialog(
                    item: demoCatalog[1],
                    catalogRepository: _FakeCatalogRepository(),
                    initialSeasonNumber: 4,
                    initialEpisodeNumber: 19,
                  ),
                );
              },
              child: const Text('Open progress'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open progress'));
    await tester.pumpAndSettle();
    expect(find.text('Season 4 · 20 aired'), findsOneWidget);
    await tester.tap(find.text('Save Progress'));
    await tester.pumpAndSettle();

    expect(saved?.seasonNumber, 4);
    expect(saved?.episodeNumber, 19);
    expect(saved?.releasedEpisodeCount, 20);
  });

  testWidgets('progress card displays the explicitly saved season',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 520,
            child: MediaCard(
              item: demoCatalog[1],
              status: LibraryStatus.watching,
              onSetStatus: (_) {},
              currentSeasonNumber: 4,
              currentEpisodeNumber: 20,
              releasedEpisodesBySeason: const {1: 8, 2: 10, 3: 12, 4: 20},
              onIncrementProgress: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Season 4 · Episode 20 of 20'), findsOneWidget);
  });

  testWidgets('episode plus is disabled at the last released episode',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 520,
            child: MediaCard(
              item: demoCatalog[1],
              status: LibraryStatus.watching,
              onSetStatus: (_) {},
              onRemove: () {},
              currentSeasonNumber: 1,
              currentEpisodeNumber: 2,
              releasedEpisodesBySeason: const {1: 2},
              onIncrementProgress: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Season 1 · Episode 2 of 2'), findsOneWidget);
    final addButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('All released episodes watched'),
        matching: find.byType(IconButton),
      ),
    );
    expect(addButton.onPressed, isNull);
  });

  testWidgets('movie card does not show TV episode progress controls',
      (tester) async {
    var incremented = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 520,
            child: MediaCard(
              item: demoCatalog.first,
              status: LibraryStatus.watching,
              onSetStatus: (_) {},
              onIncrementProgress: () => incremented = true,
            ),
          ),
        ),
      ),
    );

    expect(find.byTooltip('Mark next episode watched'), findsNothing);
    expect(find.textContaining('Episode'), findsNothing);
    expect(find.text('Watching'), findsWidgets);
    expect(incremented, isFalse);
  });
}

class _FakeCatalogRepository implements CatalogRepository {
  @override
  Future<List<MediaItem>> getTrending() async => demoCatalog.take(2).toList();

  @override
  Future<List<MediaItem>> getNewReleases() async =>
      demoCatalog.skip(2).toList();

  @override
  Future<List<MediaItem>> getDiscoverPicks() async =>
      demoCatalog.reversed.toList();

  @override
  Future<List<MediaItem>> search(String query) async => demoCatalog
      .where((item) =>
          query.toLowerCase().contains('example actor') ||
          item.title.toLowerCase().contains(query.toLowerCase()))
      .toList();

  @override
  Future<Person?> searchPerson(String query) async =>
      query.toLowerCase().contains('example actor')
          ? const Person(
              id: 123,
              name: 'Example Actor',
              knownForDepartment: 'Acting',
            )
          : null;

  @override
  Future<PersonDetails> getPersonDetails(Person person) async => PersonDetails(
        person: person,
        biography: 'Example actor biography.',
        birthday: DateTime(1980, 1, 2),
        placeOfBirth: 'Example City',
        filmography: [demoCatalog.first],
      );

  @override
  Future<MediaDetails> getDetails(MediaItem item) async => MediaDetails(
        overview: item.synopsis,
        genres: item.genres,
        cast: const [
          CastMember(
            personId: 123,
            name: 'Example Actor',
            character: 'Lead',
          ),
        ],
        collection: item.id == demoCatalog.first.id
            ? const MediaCollection(
                name: 'Example Movie Collection',
                items: [
                  MediaItem(
                    id: 'movie-companion',
                    title: 'Collection Companion',
                    kind: MediaKind.film,
                    year: 2023,
                    score: 8,
                    genres: [],
                    synopsis: 'A related movie.',
                    posterColor: Color(0xFF000000),
                  ),
                ],
              )
            : null,
        releaseDate: DateTime(2024, 1, 1),
        runtimeMinutes: 120,
        seasonCount: item.kind == MediaKind.series ? 2 : null,
      );

  @override
  Future<List<ReleasedSeason>> getReleasedSeasons(String mediaId) async => [
        const ReleasedSeason(
          number: 1,
          title: 'Season 1',
          releasedEpisodeCount: 8,
        ),
        const ReleasedSeason(
          number: 2,
          title: 'Season 2',
          releasedEpisodeCount: 10,
        ),
        const ReleasedSeason(
          number: 3,
          title: 'Season 3',
          releasedEpisodeCount: 12,
        ),
        const ReleasedSeason(
          number: 4,
          title: 'Season 4',
          releasedEpisodeCount: 20,
        ),
      ];
}

class _FakeSocialRepository implements SocialRepository {
  final Map<String, SocialProfile> profiles = {};
  final Map<String, FollowRelation> relations = {};
  final Map<String, List<FriendRecommendation>> recommendations = {};
  final Map<String, StreamController<SocialProfile?>> _profileUpdates = {};
  final Map<String, StreamController<FollowRelation?>> _relationUpdates = {};
  final Map<String, StreamController<List<FollowRelation>>> _incomingUpdates =
      {};

  @override
  Stream<SocialProfile?> watchProfile({
    required String userId,
    required String fallbackDisplayName,
  }) async* {
    profiles.putIfAbsent(
      userId,
      () => SocialProfile(
        id: userId,
        displayName: fallbackDisplayName,
        listVisibility: ListVisibility.followersOnly,
      ),
    );
    yield profiles[userId];
    yield* _profileUpdates
        .putIfAbsent(
          userId,
          () => StreamController<SocialProfile?>.broadcast(),
        )
        .stream;
  }

  @override
  Future<void> setListVisibility({
    required String userId,
    required String displayName,
    required ListVisibility visibility,
  }) async {
    final profile = SocialProfile(
      id: userId,
      displayName: displayName,
      listVisibility: visibility,
    );
    profiles[userId] = profile;
    _profileUpdates[userId]?.add(profile);
  }

  @override
  Stream<List<SocialProfile>> searchProfiles(String query) => Stream.value(
        profiles.values
            .where((profile) => profile.displayName
                .toLowerCase()
                .startsWith(query.toLowerCase()))
            .toList(),
      );

  @override
  Stream<List<SocialProfile>> watchFollowers(String userId) => Stream.value(
        relations.values
            .where(
              (relation) =>
                  relation.followedId == userId &&
                  relation.state == FollowState.accepted,
            )
            .map((relation) => profiles[relation.followerId])
            .whereType<SocialProfile>()
            .toList(),
      );

  @override
  Stream<List<SocialProfile>> watchFollowing(String userId) => Stream.value(
        relations.values
            .where(
              (relation) =>
                  relation.followerId == userId &&
                  relation.state == FollowState.accepted,
            )
            .map((relation) => profiles[relation.followedId])
            .whereType<SocialProfile>()
            .toList(),
      );

  @override
  Stream<List<SocialProfile>> watchFriends(String userId) => Stream.value(
        relations.values
            .where(
              (relation) =>
                  relation.followerId == userId &&
                  relation.state == FollowState.accepted &&
                  relations['${relation.followedId}:$userId']?.state ==
                      FollowState.accepted,
            )
            .map((relation) => profiles[relation.followedId])
            .whereType<SocialProfile>()
            .toList(),
      );

  @override
  Stream<List<FriendRecommendation>> watchRecommendations(String userId) =>
      Stream.value(recommendations[userId] ?? const []);

  @override
  Stream<FollowRelation?> watchRelation({
    required String followerId,
    required String followedId,
  }) async* {
    final key = '$followerId:$followedId';
    yield relations[key];
    yield* _relationUpdates
        .putIfAbsent(
          key,
          () => StreamController<FollowRelation?>.broadcast(),
        )
        .stream;
  }

  @override
  Stream<List<FollowRelation>> watchIncomingRequests(String userId) async* {
    yield relations.values
        .where(
          (relation) =>
              relation.followedId == userId &&
              relation.state == FollowState.pending,
        )
        .toList();
    yield* _incomingUpdates
        .putIfAbsent(
          userId,
          () => StreamController<List<FollowRelation>>.broadcast(),
        )
        .stream;
  }

  @override
  Future<void> follow({
    required String followerId,
    required String followedId,
  }) async {
    final relation = FollowRelation(
      followerId: followerId,
      followedId: followedId,
      state: FollowState.pending,
    );
    _emitRelation(relation);
  }

  @override
  Future<void> respondToFollowRequest({
    required String followerId,
    required String followedId,
    required bool accept,
  }) async {
    final key = '$followerId:$followedId';
    if (!accept) {
      relations.remove(key);
      _relationUpdates[key]?.add(null);
    } else {
      _emitRelation(
        FollowRelation(
          followerId: followerId,
          followedId: followedId,
          state: FollowState.accepted,
        ),
      );
    }
    _emitIncoming(followedId);
  }

  @override
  Future<void> unfollow({
    required String followerId,
    required String followedId,
  }) async {
    final key = '$followerId:$followedId';
    relations.remove(key);
    _relationUpdates[key]?.add(null);
    _emitIncoming(followedId);
  }

  @override
  Stream<bool> watchAreFriends({
    required String firstUserId,
    required String secondUserId,
  }) async* {
    final outgoing = '$firstUserId:$secondUserId';
    final incoming = '$secondUserId:$firstUserId';
    final isFriend = relations[outgoing]?.state == FollowState.accepted &&
        relations[incoming]?.state == FollowState.accepted;
    yield isFriend;
  }

  final List<({String senderId, String recipientId, MediaRecommendation item})>
      sentRecommendations = [];

  @override
  Future<void> sendRecommendation({
    required String senderId,
    required String senderName,
    required String recipientId,
    required MediaRecommendation recommendation,
  }) async {
    final outgoing = relations['$senderId:$recipientId'];
    final incoming = relations['$recipientId:$senderId'];
    if (outgoing?.state != FollowState.accepted ||
        incoming?.state != FollowState.accepted) {
      throw StateError('Recommendations require mutual follows.');
    }
    sentRecommendations.add((
      senderId: senderId,
      recipientId: recipientId,
      item: recommendation,
    ));
  }

  @override
  Future<void> removeRecommendation({
    required String recipientId,
    required String recommendationId,
  }) async {
    recommendations[recipientId]?.removeWhere(
      (recommendation) => recommendation.id == recommendationId,
    );
  }

  @override
  Future<void> removeRecommendationsForMedia({
    required String recipientId,
    required String mediaId,
  }) async {
    recommendations[recipientId]?.removeWhere(
      (recommendation) => recommendation.media.id == mediaId,
    );
  }

  void _emitRelation(FollowRelation relation) {
    final key = '${relation.followerId}:${relation.followedId}';
    relations[key] = relation;
    _relationUpdates[key]?.add(relation);
    _emitIncoming(relation.followedId);
  }

  void _emitIncoming(String userId) {
    _incomingUpdates[userId]?.add(
      relations.values
          .where(
            (relation) =>
                relation.followedId == userId &&
                relation.state == FollowState.pending,
          )
          .toList(),
    );
  }

  Future<void> dispose() async {
    for (final controller in _profileUpdates.values) {
      await controller.close();
    }
    for (final controller in _relationUpdates.values) {
      await controller.close();
    }
    for (final controller in _incomingUpdates.values) {
      await controller.close();
    }
  }
}

class _FakeNotificationRepository implements NotificationRepository {
  final Map<String, List<AppNotification>> notifications = {};
  final Map<String, NotificationPreferences> preferences = {};
  final Map<String, StreamController<List<AppNotification>>>
      _notificationUpdates = {};
  final Map<String, StreamController<NotificationPreferences>>
      _preferenceUpdates = {};
  final Map<String, String> pushTokens = {};

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) async* {
    yield List.unmodifiable(notifications[userId] ?? const []);
    yield* _notificationUpdates
        .putIfAbsent(
          userId,
          () => StreamController<List<AppNotification>>.broadcast(),
        )
        .stream;
  }

  @override
  Stream<NotificationPreferences> watchPreferences(String userId) async* {
    yield preferences[userId] ?? const NotificationPreferences();
    yield* _preferenceUpdates
        .putIfAbsent(
          userId,
          () => StreamController<NotificationPreferences>.broadcast(),
        )
        .stream;
  }

  @override
  Future<void> setPreference(
    String userId,
    NotificationType type,
    bool enabled,
  ) async {
    final current = preferences[userId] ?? const NotificationPreferences();
    final updated = switch (type.preferenceKey) {
      'recommendations' => current.copyWith(recommendations: enabled),
      'replies' => current.copyWith(replies: enabled),
      'reviewLikes' => current.copyWith(reviewLikes: enabled),
      'follows' => current.copyWith(follows: enabled),
      _ => current,
    };
    preferences[userId] = updated;
    _preferenceUpdates[userId]?.add(updated);
  }

  @override
  Future<void> markAsRead(String userId, String notificationId) async {
    final items = notifications[userId] ?? const <AppNotification>[];
    notifications[userId] = [
      for (final item in items)
        if (item.id == notificationId)
          AppNotification(
            id: item.id,
            type: item.type,
            title: item.title,
            body: item.body,
            actorId: item.actorId,
            actorName: item.actorName,
            createdAt: item.createdAt,
            isRead: true,
            mediaId: item.mediaId,
            mediaTitle: item.mediaTitle,
            mediaKind: item.mediaKind,
            targetId: item.targetId,
          )
        else
          item,
    ];
    _notificationUpdates[userId]?.add(notifications[userId]!);
  }

  @override
  Future<void> savePushToken(String userId, String token) async {
    pushTokens[userId] = token;
  }

  @override
  Future<void> removePushToken(String userId, String token) async {
    pushTokens.remove(userId);
  }

  Future<void> dispose() async {
    for (final controller in _notificationUpdates.values) {
      await controller.close();
    }
    for (final controller in _preferenceUpdates.values) {
      await controller.close();
    }
  }
}

class _FakeLibraryRepository implements LibraryRepository {
  final _updates = StreamController<Map<String, LibraryEntry>>.broadcast();
  final Map<String, LibraryEntry> entries = {};
  int watchCalls = 0;

  @override
  Stream<Map<String, LibraryEntry>> watchLibrary(String userId) async* {
    watchCalls++;
    yield Map.of(entries);
    yield* _updates.stream;
  }

  @override
  Future<void> setStatus({
    required String userId,
    required MediaItem item,
    required LibraryStatus status,
  }) async {
    entries[item.id] = LibraryEntry(
      item: item,
      status: status,
      currentSeasonNumber: entries[item.id]?.currentSeasonNumber,
      currentEpisodeNumber: entries[item.id]?.currentEpisodeNumber,
      releasedEpisodesBySeason:
          entries[item.id]?.releasedEpisodesBySeason ?? const {},
    );
    _updates.add(Map.of(entries));
  }

  @override
  Future<void> setEpisodePosition({
    required String userId,
    required String mediaId,
    required int seasonNumber,
    required int episodeNumber,
    required int releasedEpisodeCount,
    required Map<int, int> releasedEpisodesBySeason,
  }) async {
    final entry = entries[mediaId];
    if (entry == null) return;
    entries[mediaId] = LibraryEntry(
      item: entry.item,
      status: entry.status,
      currentSeasonNumber: seasonNumber,
      currentEpisodeNumber: episodeNumber,
      releasedEpisodesBySeason: releasedEpisodesBySeason,
    );
    _updates.add(Map.of(entries));
  }

  @override
  Future<void> remove({
    required String userId,
    required String mediaId,
  }) async {
    entries.remove(mediaId);
    _updates.add(Map.of(entries));
  }

  Future<void> dispose() => _updates.close();
}

class _FakeReviewRepository implements ReviewRepository {
  final _updates = StreamController<Map<String, UserReview>>.broadcast();
  final List<CommunityReview> communityReviews = [];
  final Map<String, UserReview> reviews = {};

  @override
  Stream<Map<String, UserReview>> watchUserReviews(String userId) async* {
    yield Map.of(reviews);
    yield* _updates.stream;
  }

  @override
  Stream<List<CommunityReview>> watchMediaReviews(String mediaId) =>
      Stream.value(
        communityReviews.where((review) => review.mediaId == mediaId).toList(),
      );

  @override
  Future<void> saveReview({
    required String userId,
    required String authorName,
    required MediaItem item,
    required UserReview review,
  }) async {
    reviews[item.id] = review;
    communityReviews.removeWhere(
      (communityReview) =>
          communityReview.authorId == userId &&
          communityReview.id.startsWith('${item.id}-'),
    );
    communityReviews.add(
      CommunityReview(
        id: '${item.id}-$userId',
        authorId: userId,
        authorName: authorName,
        mediaId: item.id,
        score: review.score,
        comment: review.comment,
        createdAt: DateTime.now(),
      ),
    );
    _updates.add(Map.of(reviews));
  }

  Future<void> dispose() => _updates.close();
}

class _FakeDiscussionRepository implements DiscussionRepository {
  final List<DiscussionThread> threads = [];
  final Map<String, List<DiscussionReply>> replies = {};

  @override
  Stream<List<DiscussionThread>> watchThreads() =>
      Stream.value(List.of(threads));

  @override
  Stream<List<DiscussionThread>> watchMediaThreads(String mediaId) =>
      Stream.value(
        threads.where((thread) => thread.mediaId == mediaId).toList()
          ..sort((left, right) => right.createdAt.compareTo(left.createdAt)),
      );

  @override
  Stream<List<DiscussionReply>> watchReplies(String threadId) =>
      Stream.value(List.of(replies[threadId] ?? const []));

  @override
  Future<void> createThread({
    required String authorId,
    required String authorName,
    required String title,
    required String body,
    required String category,
    String? mediaId,
    String? mediaTitle,
    String? mediaKind,
    String? mediaPosterUrl,
    int? mediaYear,
    double? mediaScore,
  }) async {
    final now = DateTime.now();
    threads.insert(
      0,
      DiscussionThread(
        id: 'thread-${threads.length}',
        title: title,
        body: body,
        authorId: authorId,
        authorName: authorName,
        replies: 0,
        category: category,
        createdAt: now,
        lastActivity: now,
        mediaId: mediaId,
        mediaTitle: mediaTitle,
        mediaKind: mediaKind,
        mediaPosterUrl: mediaPosterUrl,
        mediaYear: mediaYear,
        mediaScore: mediaScore,
      ),
    );
  }

  @override
  Future<void> addReply({
    required String threadId,
    required String authorId,
    required String authorName,
    required String body,
  }) async {
    final now = DateTime.now();
    final threadIndex = threads.indexWhere((thread) => thread.id == threadId);
    if (threadIndex == -1) return;
    replies.putIfAbsent(threadId, () => []).add(
          DiscussionReply(
            id: 'reply-${replies[threadId]!.length}',
            authorId: authorId,
            authorName: authorName,
            body: body,
            createdAt: now,
          ),
        );
    final thread = threads[threadIndex];
    threads[threadIndex] = DiscussionThread(
      id: thread.id,
      title: thread.title,
      body: thread.body,
      authorId: thread.authorId,
      authorName: thread.authorName,
      replies: thread.replies + 1,
      category: thread.category,
      createdAt: thread.createdAt,
      lastActivity: now,
      mediaId: thread.mediaId,
      mediaTitle: thread.mediaTitle,
      mediaKind: thread.mediaKind,
      mediaPosterUrl: thread.mediaPosterUrl,
      mediaYear: thread.mediaYear,
      mediaScore: thread.mediaScore,
    );
  }

  @override
  Future<void> deleteThread(String threadId) async {
    threads.removeWhere((thread) => thread.id == threadId);
    replies.remove(threadId);
  }

  @override
  Future<void> deleteReply({
    required String threadId,
    required String replyId,
  }) async {
    replies[threadId]?.removeWhere((reply) => reply.id == replyId);
  }
}

class _FakeCommunityReactionRepository implements CommunityReactionRepository {
  final Map<String, Map<String, CommunityVote>> votes = {};
  final Map<String, String> mediaIds = {};

  @override
  Stream<Map<String, ReactionSummary>> watchMediaReactions({
    required String mediaId,
    String? userId,
  }) =>
      Stream.value({
        for (final entry in votes.entries)
          if (mediaIds[entry.key] == mediaId)
            entry.key: _summary(entry.value, userId),
      });

  @override
  Stream<ReactionSummary> watchTargetReactions({
    required ReactionTarget target,
    required String targetId,
    String? userId,
  }) =>
      Stream.value(
        _summary(
          votes[reactionTargetKey(target, targetId)] ?? const {},
          userId,
        ),
      );

  @override
  Future<void> toggleVote({
    required ReactionTarget target,
    required String targetId,
    required String mediaId,
    required String userId,
    required CommunityVote vote,
  }) async {
    final key = reactionTargetKey(target, targetId);
    final targetVotes = votes.putIfAbsent(key, () => {});
    if (targetVotes[userId] == vote) {
      targetVotes.remove(userId);
    } else {
      targetVotes[userId] = vote;
    }
    mediaIds[key] = mediaId;
  }

  ReactionSummary _summary(
    Map<String, CommunityVote> targetVotes,
    String? userId,
  ) =>
      ReactionSummary(
        upvotes:
            targetVotes.values.where((vote) => vote == CommunityVote.up).length,
        downvotes: targetVotes.values
            .where((vote) => vote == CommunityVote.down)
            .length,
        currentUserVote: userId == null ? null : targetVotes[userId],
      );
}

class _FakeAuthRepository implements AuthRepository {
  final _authChanges = StreamController<AppUser?>.broadcast();

  @override
  AppUser? currentUser;

  @override
  Stream<AppUser?> get authStateChanges => _authChanges.stream;

  @override
  Future<void> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    currentUser = AppUser(
      id: 'test-user',
      email: email,
      displayName: displayName,
    );
    _authChanges.add(currentUser);
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    currentUser = AppUser(id: 'test-user', email: email);
    _authChanges.add(currentUser);
  }

  @override
  Future<void> signOut() async {
    currentUser = null;
    _authChanges.add(null);
  }

  Future<void> dispose() => _authChanges.close();
}
