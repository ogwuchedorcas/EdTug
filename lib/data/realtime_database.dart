import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

/// Our Realtime Database lives in Belgium (europe-west1), so the app must be
/// given its address. Not a secret.
const _databaseUrl =
    'https://edtug-f46f0-default-rtdb.europe-west1.firebasedatabase.app';

/// The ONE door to the Realtime Database. Everything online uses this, so the
/// emulator setting and the address can never get out of step.
/// (Top-level finals are created on first use, after Firebase.initializeApp.)
final FirebaseDatabase realtimeDatabase = FirebaseDatabase.instanceFor(
  app: Firebase.app(),
  databaseURL: _databaseUrl,
);