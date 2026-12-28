import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/models/study_progress.dart';

/// The account's copy of [StudyProgress], at users/{uid}/progress/study.
class FirestoreProgressStore {
  FirestoreProgressStore([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid).collection('progress').doc('study');

  /// The saved progress for this uid, or null if there isn't any.
  Future<StudyProgress?> fetch(String uid) async {
    final data = (await _doc(uid).get()).data();
    return data == null ? null : StudyProgress.fromJson(data);
  }

  Future<void> upload(String uid, StudyProgress progress) =>
      _doc(uid).set(progress.toJson());
}
