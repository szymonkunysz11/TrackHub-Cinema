import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trackhub_cinema/shared/firestore_error_message.dart';

void main() {
  test('explains how to resolve Firestore write permission errors', () {
    final message = firestoreWriteErrorMessage(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      ),
      contentType: 'rating',
    );

    expect(message, contains('Firestore rejected this rating'));
    expect(message, contains('firestore.rules'));
    expect(message, contains('sceneit-7d732'));
  });

  test('distinguishes expired sign-in from write permission errors', () {
    final message = firestoreWriteErrorMessage(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unauthenticated',
      ),
      contentType: 'discussion',
    );

    expect(message, contains('session expired'));
    expect(message, isNot(contains('firestore.rules')));
  });

  test('explains Firestore read permission errors', () {
    final message = firestoreReadErrorMessage(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      ),
      contentType: 'discussions',
    );

    expect(message, contains('Firestore denied access to discussions'));
    expect(message, contains('sceneit-7d732'));
  });

  test('preserves Firestore failed-precondition details for diagnosis', () {
    final message = firestoreReadErrorMessage(
      FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
        message: 'The query requires a specific index.',
      ),
      contentType: 'connections',
    );

    expect(message, contains('failed-precondition'));
    expect(message, contains('The query requires a specific index.'));
  });
}
