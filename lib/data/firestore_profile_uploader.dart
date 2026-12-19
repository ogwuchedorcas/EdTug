import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/models/player_profile.dart';

class FirestoreProfileUploader {
  FirestoreProfileUploader([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Future<void> upload(String uid, PlayerProfile profile) async {
    final ref = _db.collection('users').doc(uid);
    final existing = await ref.get();

    final data = <String, Object>{...profile.toMap()};
    if (!existing.exists) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }
    await ref.set(data, SetOptions(merge: true));
  }

  /// The saved profile for this uid, or null if there isn't one.
  Future<PlayerProfile?> fetch(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    final data = snap.data();
    if (data == null) return null;
    return PlayerProfile.fromMap(data);
  }
}
