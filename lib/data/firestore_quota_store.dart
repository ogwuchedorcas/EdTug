import 'package:cloud_firestore/cloud_firestore.dart';

/// How many AI quizzes the player has made this month. Only the server
/// changes this number; the app just shows it.
class FirestoreQuotaStore {
  FirestoreQuotaStore([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Live, so the number changes as soon as a quiz has been made.
  /// [month] is "yyyy-mm" in UTC, like the server's.
  Stream<int> watchUsed(String uid, String month) => _db
      .collection('users')
      .doc(uid)
      .collection('usage')
      .doc(month)
      .snapshots()
      .map((snap) => (snap.data()?['sets'] as num?)?.toInt() ?? 0);
}
