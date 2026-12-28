import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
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

/// Call once, right after Firebase.initializeApp and before any other
/// Firebase call.
Future<void> connectToEmulators() async {
  if (!usingEmulators) return;
  await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(_host, 8080);
  FirebaseFunctions.instance.useFunctionsEmulator(_host, 5001);
  // realtimeDatabase.setLoggingEnabled(true); // TEMPORARY, remove later
  realtimeDatabase.useDatabaseEmulator(_host, 9000);
  debugPrint('Using Firebase EMULATORS at $_host');
}

/// TEMPORARY. Waits for sign-in, checks we can get an ID token, then tries
/// one write. With our locked rules the write must be REFUSED.
Future<void> probeRealtimeDatabase() async {
  try {
    final user = await FirebaseAuth.instance
        .authStateChanges()
        .firstWhere((u) => u != null)
        .timeout(const Duration(seconds: 20));
    debugPrint('RTDB probe: signed in as ${user!.uid}');
    final token = await user.getIdToken();
    debugPrint('RTDB probe: ID token ok, length ${token?.length}');
  } catch (e) {
    debugPrint('RTDB probe: could not get an ID token: $e');
  }

  try {
    await realtimeDatabase
        .ref('probe')
        .set('hello')
        .timeout(const Duration(seconds: 30));
    debugPrint('RTDB probe: write ACCEPTED (rules are NOT applying!)');
  } on FirebaseException catch (e) {
    debugPrint('RTDB probe: refused, code "${e.code}"');
  } on TimeoutException {
    debugPrint('RTDB probe: no answer in 30 s');
  }
}

const _testEmail = 'tester@edtug.test';
const _testPassword = 'test-password-123';

/// Signs in as a throwaway email/password user, creating it the first time.
/// Needed because the function refuses anonymous players and real Google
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
