import 'package:firebase_core/firebase_core.dart';

String firestoreWriteErrorMessage(
  Object error, {
  required String contentType,
}) {
  if (error is! FirebaseException) {
    return 'Could not save this $contentType. Please try again.';
  }

  return switch (error.code) {
    'permission-denied' =>
      'Firestore rejected this $contentType. Sign in again if needed, and '
          'publish the current firestore.rules to Firebase project sceneit-7d732.',
    'unauthenticated' =>
      'Your session expired. Sign in again to publish this $contentType.',
    'unavailable' =>
      'Firestore is unavailable. Check your connection and try again.',
    'failed-precondition' =>
      'Firestore could not save this $contentType because the database is '
          'not ready. Check the Firebase Console and try again.',
    _ => 'Firestore could not save this $contentType '
        '(error ${error.code}). Please try again.',
  };
}

String firestoreReadErrorMessage(
  Object error, {
  required String contentType,
}) {
  if (error is! FirebaseException) {
    return 'Could not load $contentType. Please check your connection and try '
        'again.';
  }
  if (error.code == 'failed-precondition' &&
      error.message?.trim().isNotEmpty == true) {
    return 'Firestore could not load $contentType (failed-precondition): '
        '${error.message}';
  }

  return switch (error.code) {
    'permission-denied' =>
      'Firestore denied access to $contentType. Confirm that the current '
          'firestore.rules are published to Firebase project sceneit-7d732.',
    'unauthenticated' =>
      'Your session expired. Sign in again to load $contentType.',
    'unavailable' =>
      'Firestore is unavailable. Check your connection and try again.',
    'failed-precondition' =>
      'Firestore could not load $contentType (failed-precondition). '
          'Check the Firebase Console for the underlying Firestore error.',
    _ => 'Firestore could not load $contentType '
        '(error ${error.code}). Please try again.',
  };
}
