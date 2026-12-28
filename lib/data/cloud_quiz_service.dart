
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/models/question.dart';
import '../core/models/quiz_failure.dart';
import '../core/models/quiz_set.dart';
import '../core/services/quiz_service.dart';
import '../debug/emulator_setup.dart';
import 'quiz_server_client.dart';

/// Where the quiz server lives. Empty until it is live; then paste its address
/// here, for example 'https://my-project.vercel.app/api/generate-quiz'.
const _liveQuizServer = '';

Uri? get _quizServer {
  if (usingEmulators) return emulatorQuizServer;
  return _liveQuizServer.isEmpty ? null : Uri.parse(_liveQuizServer);
}

/// The real service: generating goes through the quiz server, and the
/// player's own sets are read and written in Firestore (the rules allow the
/// owner to do exactly that).
class CloudQuizService implements QuizService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final QuizServerClient _server;

  CloudQuizService()
    : _db = FirebaseFirestore.instance,
      _auth = FirebaseAuth.instance,
      _server = QuizServerClient(
        address: _quizServer,
        getPass: ({bool refresh = false}) async =>
            FirebaseAuth.instance.currentUser?.getIdToken(refresh),
      );

  /// Asked every time, never stored: the player can switch accounts.
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const QuizFailure(
        QuizFailureKind.notSignedIn,
        'Please sign in with Google to make quizzes from your notes.',
      );
    }
    return uid;
  }

  DocumentReference<Map<String, dynamic>> _setDoc(String uid, String setId) =>
      _db.collection('users').doc(uid).collection('sets').doc(setId);

  @override
  Future<List<QuizSet>> listSets() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return []; // nobody signed in yet: nothing to show

    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('sets')
        .orderBy('createdAt', descending: true)
        .get();

    final sets = <QuizSet>[];
    for (final doc in snap.docs) {
      final parsed = _parseSet(doc.id, doc.data());
      if (parsed != null) sets.add(parsed);
    }
    return sets;
  }

  /// Turns one Firestore document into a QuizSet. A document we can't
  /// understand is skipped, so one bad set doesn't hide all the others.
  QuizSet? _parseSet(String id, Map<String, dynamic> data) {
    try {
      final questions = (data['questions'] as List)
          .map((q) => Question.fromJson(Map<String, dynamic>.from(q as Map)))
          .toList();
      return QuizSet(
        id: id,
        name: data['name'] as String,
        subject: data['subject'] as String,
        questions: questions,
        createdAt:
            (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );
    } catch (e) {
      debugPrint('Skipping set $id: $e');
      return null;
    }
  }

  @override
  Future<GenerateResult> generate({
    required Uint8List fileBytes,
    required String subject,
    required String setName,
  }) async {
    _requireUid();
    return _server.generate(
      fileBytes: fileBytes,
      subject: subject,
      setName: setName,
    );
  }

  @override
  Future<void> deleteQuestion({
    required String setId,
    required String questionId,
  }) async {
    final ref = _setDoc(_requireUid(), setId);
    // A transaction: read, change, write as one step, so two quick deletes
    // can't overwrite each other.
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) return; // already gone
      final remaining = (data['questions'] as List)
          .where((q) => (q as Map)['id'] != questionId)
          .toList();
      tx.update(ref, {
        'questions': remaining,
        'questionCount': remaining.length,
      });
    });
  }

  @override
  Future<void> deleteSet(String setId) async {
    await _setDoc(_requireUid(), setId).delete();
  }
}
