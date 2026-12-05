import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'features/catalog/data/tmdb_catalog_repository.dart';
import 'features/catalog/domain/catalog_repository.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/library/data/firebase_library_repository.dart';
import 'features/library/domain/library_repository.dart';
import 'features/library/data/firebase_review_repository.dart';
import 'features/library/domain/review_repository.dart';
import 'features/discussions/data/firebase_discussion_repository.dart';
import 'features/discussions/domain/discussion_repository.dart';
import 'features/community/data/firebase_community_reaction_repository.dart';
import 'features/community/domain/community_reaction.dart';
import 'features/social/data/firebase_social_repository.dart';
import 'features/social/domain/social_repository.dart';
import 'features/notifications/data/firebase_notification_repository.dart';
import 'features/notifications/domain/notification_repository.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/presentation/app_shell.dart';

class TrackHubCinemaApp extends StatelessWidget {
  const TrackHubCinemaApp({
    this.authRepository,
    this.catalogRepository,
    this.libraryRepository,
    this.reviewRepository,
    this.discussionRepository,
    this.communityReactionRepository,
    this.socialRepository,
    this.notificationRepository,
    super.key,
  });

  final AuthRepository? authRepository;
  final CatalogRepository? catalogRepository;
  final LibraryRepository? libraryRepository;
  final ReviewRepository? reviewRepository;
  final DiscussionRepository? discussionRepository;
  final CommunityReactionRepository? communityReactionRepository;
  final SocialRepository? socialRepository;
  final NotificationRepository? notificationRepository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TrackHub Cinema',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: AppShell(
        authRepository: authRepository ?? FirebaseAuthRepository(),
        catalogRepository: catalogRepository ??
            TmdbCatalogRepository(
              accessToken: dotenv.env['TMDB_READ_TOKEN'] ?? '',
            ),
        libraryRepository:
            libraryRepository ?? FirebaseLibraryRepository(),
        reviewRepository:
            reviewRepository ?? FirebaseReviewRepository(),
        discussionRepository:
            discussionRepository ?? FirebaseDiscussionRepository(),
        communityReactionRepository: communityReactionRepository ??
            FirebaseCommunityReactionRepository(),
        socialRepository: socialRepository ?? FirebaseSocialRepository(),
        notificationRepository:
            notificationRepository ?? FirebaseNotificationRepository(),
      ),
    );
  }
}
