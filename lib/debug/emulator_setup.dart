import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:edtug/data/realtime_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// DEBUG ONLY. Set to true to run against the Firebase emulators on your PC.
const _wantEmulators = false;

/// True only in a debug build AND when switched on above, so a release build
/// can never point at a PC.
bool get usingEmulators => kDebugMode && _wantEmulators;

/// Inside the Android emulator (the virtual phone), your PC is 10.0.2.2.
const _host = '10.0.2.2';

/// The quiz server on your PC (`npm run local` in functions/).
final emulatorQuizServer = Uri.parse(
  'http://$_host:3001/api/generate-quiz',
);

/// Call once, right after Firebase.initializeApp and before any other
/// Firebase call.
Future<void> connectToEmulators() async {
  if (!usingEmulators) return;
  await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_host, 8080);
  // realtimeDatabase.setLoggingEnabled(true); // TEMPORARY, remove later
  realtimeDatabase.useDatabaseEmulator(_host, 9000);
  debugPrint('Using Firebase EMULATORS at $_host');
}

const _testEmail = 'tester@edtug.test';
const _testPassword = 'test-password-123';

/// Signs in as a throwaway email/password user, creating it the first time.
/// Needed because the quiz server refuses anonymous players and real Google
/// sign-in doesn't exist in the Auth emulator.
Future<void> signInAsTestUser() async {
  // Safety: never create this weak-password account in the REAL project.
  if (!usingEmulators) {
    throw StateError('Test sign-in only works against the emulators.');
  }
  final auth = FirebaseAuth.instance;
  try {
    await auth.signInWithEmailAndPassword(
      email: _testEmail,
      password: _testPassword,
    );
  } on FirebaseAuthException catch (e) {
    // First run: the user doesn't exist yet, so create it.
    if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
      await auth.createUserWithEmailAndPassword(
        email: _testEmail,
        password: _testPassword,
      );
    } else {
      rethrow;
    }
  }
}
