# TrackHub Cinema

A responsive Flutter app for discovering movies and TV shows, managing a personal watchlist, and discussing what you watch. The project is intended for Android, iOS, and Windows Desktop. Firebase email/password authentication and searchable community profiles are connected. Discover uses TMDB for catalog data, and each signed-in user's list and TV episode position are stored in Firestore with configurable public or followers-only visibility.

## Run the app

Install the Flutter SDK, add `flutter\bin` to your `PATH`, and run these commands from the project directory:

```powershell
flutter doctor
flutter create --platforms=android,ios,windows --org com.trackhubcinema .
flutter pub get
flutter run -d windows
```

Choose an available Android or iOS device from `flutter devices` to run the mobile app. Building for iOS requires macOS and Xcode. Windows Desktop requires Visual Studio with the **Desktop development with C++** workload. The `flutter create` command generates the platform folders and project files.

## What's included

- A dark, cinematic theme with purple accents and a layout that adapts to mobile and desktop screen sizes.
- Discover, My List, Discussions, Profile, and Notifications navigation.
- TMDB-powered trending, currently playing/on-air, discover picks, and movie/TV search, with metadata and posters.
- TMDB-backed title detail pages with overview, release/runtime metadata, genres, top cast, public community reviews, and title-linked discussions. Reviews and discussions can be sorted, expanded, and upvoted or downvoted by signed-in users.
- Watching / Plan to Watch / Completed lists saved per user in Firestore.
- Title cards in My List open the same full details page as Discover and Discussions.
- TV progress stored as one current season/episode position, with a one-episode advance button, a progress bar, and manual position editing. Season and aired-episode limits come from TMDB; legacy per-season progress is converted when read and removed the next time progress is saved. Movies use list statuses without TV episode controls.
- Distinct status badges on Discover cards make titles already in your list easy to spot.
- Public ratings and comments saved under each author's account; ratings use a 1–10 scale with a descriptive label (for example, 10/10 is “Perfect”). My List shows each signed-in user's own rating.
- Firestore-backed public discussions with newest-first and reply-ranked Trending feeds, title-linked threads for titles in your list, live replies, and author-only deletion of posts and replies.
- Firebase email/password sign-in and registration with Firestore profile creation, plus sign-out.
- Searchable profiles with follow requests that always require approval; users independently choose public or approved-followers-only visibility for their movie lists.
- Recommendations can be sent only between mutual, approved followers, and titles already on the recipient's list are rejected. Received recommendations appear on My List, can be dismissed, and are removed automatically when added to a list status.
- An in-app notifications feed for recommendations, discussion replies, review likes, and follow activity, with independent push preferences for each notification category.
- Firebase Cloud Messaging push delivery on iOS and Android through Firestore-triggered Cloud Functions. Windows retains the in-app notification feed; native Windows push delivery is not provided by Firebase Messaging.
- Feature-oriented folders and domain models, ready for repositories, sync, and additional modules.

## Firebase setup

After installing Flutter, Android Studio/Android SDK, and **Visual Studio** with the **Desktop development with C++** workload (this workload is not part of Visual Studio Code), create the platform projects using the command in [Run the app](#run-the-app). Then install Node.js and the Firebase/FlutterFire command-line tools:

```powershell
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
```

In the Firebase Console, create or select the **TrackHub Cinema** project. Then connect the local app (replace the example project ID with the actual Firebase project ID shown in Project settings):

```powershell
flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID --platforms=android,ios,windows
flutter pub add firebase_core firebase_auth cloud_firestore firebase_messaging
```

The FlutterFire CLI registers the platform apps and generates `lib/firebase_options.dart`. Initialize Firebase before `runApp` in `lib/main.dart`:

```dart
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const TrackHubCinemaApp());
}
```

The generated options file contains Firebase project/app identifiers and the Firebase API key. Firebase API keys identify the project; they are not access-control secrets. Do not paste a key into Dart by hand. Authorization comes from Firebase Authentication and Security Rules. **Never** add a service-account JSON/private key to a Flutter app or commit it to source control.

In Firebase Console, enable **Authentication → Sign-in method → Email/Password**. The Firestore database has been created; its **Rules** tab should remain closed to client access until rules are tested and published. Production mode defaults to denying access. The starter rules in `firestore.rules` implement this initial layout:

- `/users/{uid}`: private to the matching signed-in user. Library entries contain the TMDB ID, list status, basic display metadata, and an optional current season/episode position; their read access follows the privacy rules described below.
- `/profiles/{uid}`: a minimal, publicly readable profile containing only the display name and list-visibility setting; `/users/{uid}/followers/{followerUid}` stores pending or approved follow relations. Every new follow starts pending. Collection-group reads expose only follow relations where the signed-in user is the follower. Library reads are allowed to anyone for public lists and only to the owner or approved followers for followers-only lists.
- The Profile tab shows accepted followers and followed accounts in separate lists. Follow requests remain pending until the profile owner approves them.
- `/users/{uid}/notifications`, `/notificationSettings/preferences`, and `/fcmTokens`: notification records are written only by trusted Cloud Functions; users may mark their own notifications as read, update their own push preferences, and manage their own device tokens.
- `/recommendations/{recommendationId}`: readable only by the sender and recipient; creation requires reciprocal approved follows and a title not already in the recipient's library. Only the recipient can delete a recommendation.
- `/reviews/{reviewId}` and `/threads/{threadId}`: public read; signed-in authors can create reviews and threads, and thread reply counters are updated only alongside a valid reply.
- `/reactions/{reactionId}`: public read of vote totals and signed-in users' one upvote or downvote per review or discussion; users can change or remove their own vote.
- `/threads/{threadId}/replies/{replyId}`: public read; signed-in users can create replies.

The rules restrict field names, types, lengths, ratings, ownership, and server timestamps. They deliberately do not allow editing/deleting another user's content. There is no moderator/admin override yet. Rules do not hide selected fields within a public document: **never include email addresses or other private profile data in public profile/review/thread/reply documents**.

Before deploying, test the rules in the Firebase Console Rules simulator or with the Local Emulator Suite. Test at least: public lists can be read without following; followers-only lists are denied until the request is approved; only mutual approved followers can create recommendations; notification settings and read status are owner-only; anonymous writes fail; another user cannot edit/delete content; invalid fields, ratings, or oversized text fail. Do not switch to `allow read, write: if true`.

If Profile, Find People, notification settings, or Connections show a permission error, the Firebase project may still have an older rules version than this app expects. The app cannot update Firestore rules itself. After testing the rules and confirming the Firebase Console project is the intended one, deploy the checked-in rules from the project directory:

```powershell
firebase login
firebase projects:list
firebase deploy --only firestore:rules,firestore:indexes --project=sceneit-7d732
```

The configured Firebase project is `sceneit-7d732` (TrackHub Cinema). Rules and query indexes are stored in `firestore.rules` and `firestore.indexes.json`, referenced by `firebase.json`. The `followers` collection-group query needs a single-field index on `followerId` with collection-group scope in addition to the composite indexes. New indexes can take a few minutes to finish building after deployment. After publishing, check Firestore → Rules and Firestore → Indexes, then sign out and back in and verify profile search, notification settings, and both connection lists.

### Push notifications

The in-app feed works on Android, iOS, and Windows. Follow requests, accepted requests, recommendations, discussion replies, and review likes are added by the Cloud Functions triggers in `functions/`; publishing Firestore Rules alone does not create these notifications. Native push registration/delivery is currently implemented for Android and iOS. Deploy the triggers after deploying the rules:

```powershell
npm install --prefix functions
firebase deploy --only functions --project=sceneit-7d732
```

Cloud Functions deployment requires the Firebase project to use the **Blaze** plan and the Cloud Functions, Cloud Build, and Artifact Registry APIs. It may incur Google Cloud charges for function invocations, Firestore access, and stored build artifacts. Confirm the plan and billing settings in Firebase Console before deploying; the commands do not change the billing plan. If `firebase functions:list` reports that `cloudfunctions.googleapis.com` is disabled, enable the Cloud Functions API in Google Cloud Console, confirm billing is enabled, then deploy.

For Android, use a device or emulator with Google Play services and accept the app's notification permission prompt. For iOS, a developer must enable **Push Notifications** and **Background Modes → Remote notifications** for the Runner target in Xcode and upload an APNs authentication key to Firebase Console → Project settings → Cloud Messaging. iOS setup and builds require macOS and Xcode. Windows users can read notifications inside the app; Firebase Messaging does not provide native Windows push support.

The Profile page contains separate controls for movie recommendations, discussion replies, review likes, and follow activity. Turning off a category disables its push delivery but keeps the event in the in-app Notifications feed.

The checked-in rules allow the library metadata fields and current season/episode position used by the app. If you have already deployed older rules, publish the updated `firestore.rules` before testing episode-progress writes; otherwise Firestore will reject the new episode field. For Windows, Firebase Auth, Firestore, and the in-app notification feed are supported; native push is mobile-only. Building or running the iOS app still requires macOS and Xcode.

## Catalog API status

TMDB is integrated for weekly trending, currently playing movies and on-air shows, popularity-based discovery, movie/show and person search, metadata, genres, ratings, posters, released TV season/episode metadata, and cast member profiles with filmographies. Firebase remains responsible for authentication and user data; the catalog is fetched from TMDB rather than copied into Firestore.

Reviews are stored in the public `/reviews` collection: anyone can read the rating, comment, and author display name. My List displays the signed-in user's own ratings. Title details also show community reviews and title-linked discussions, with newest/top-rated review sorting, expandable lists, and vote controls. Vote records are stored in `/reactions` and are public; they contain a Firebase user ID but no email or other private profile data. The review form explicitly tells users that their review is public. Do not put emails or private profile data in review documents.

Create a root `.env` file using `.env.example` as a template and set `TMDB_READ_TOKEN` to the TMDB API Read Access Token from your TMDB account's API settings. Keep the real `.env` file untracked, and restart the app after changing it. The app loads it as a Flutter asset.

**Important:** keeping `.env` out of Git prevents accidental source-control exposure, but it does not keep the token secret in a distributed app. Flutter assets are bundled into the APK/EXE and can be extracted. This direct-token setup is suitable only as a student/demo compromise; use a trusted backend or Cloud Function proxy and suitable usage controls before public distribution. Check TMDB's current API terms and attribution requirements before publishing.

## Future development

1. Add moderation/reporting tools and rate limits for reviews, discussions, follow requests, and recommendations.
2. Keep user data separate from catalog metadata and store provider IDs rather than copying the catalog into Firestore.
3. Use pagination and caching for catalog results, posters, and search results; limit trending requests. Avoid fetching the entire catalog at startup.
4. Review Firestore and Cloud Functions usage, budget alerts, and data-retention policies before public distribution.
5. Proxy TMDB access through a trusted backend before public release; a bundled app token is extractable.

## If you don't have the SDK or API access yet

- If `flutter` is not recognized, install the Flutter stable SDK following the official Flutter documentation, add its `bin` folder to `PATH`, and restart your terminal or VS Code.
- If `flutter doctor` reports missing platform tools, install Android Studio/Android SDK for Android, Xcode on macOS for iOS, or Visual Studio with the C++ workload for Windows. Visual Studio Code is an editor and does not install the Windows C++ build workload.
- If Discover reports a missing/invalid token, verify that the root `.env` contains `TMDB_READ_TOKEN=...` with your TMDB API Read Access Token and fully restart the app. Do not share or commit that file.
- Once you have backend access, configure separate development and production Firebase projects. Never ship Firebase service-account credentials in a mobile or desktop app.
