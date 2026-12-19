import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/models/question.dart';
import '../core/models/quiz_failure.dart';
import '../core/models/quiz_set.dart';
import '../core/services/quiz_service.dart';

/// The real service: generating goes through the Cloud Function, and the
/// player's own sets are read and written in Firestore (the rules allow the
/// owner to do exactly that).
class CloudQuizService implements QuizService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;

  CloudQuizService({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
  }) : _db = db ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _functions = functions ?? FirebaseFunctions.instance;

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
        createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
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
    try {
      final callable = _functions.httpsCallable(
        'generateQuiz',
        // The function may run 120 s; the package's default wait is only 60 s.
        options: HttpsCallableOptions(timeout: const Duration(seconds: 130)),
      );
      final response = await callable.call({
        'fileBase64': base64Encode(fileBytes),
        'subject': subject,
        'setName': setName,
      });
      final data = Map<String, dynamic>.from(response.data as Map);
      return GenerateResult(
        setId: data['setId'] as String,
        questionCount: (data['questionCount'] as num).toInt(),
        dropped: (data['dropped'] as num).toInt(),
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('generateQuiz failed: ${e.code} ${e.message}');
      throw _failureFor(e);
    } catch (e) {
      debugPrint('generateQuiz failed: $e');
      throw const QuizFailure(
        QuizFailureKind.unknown,
        'Something went wrong. Please try again.',
      );
    }
  }

  /// Translates the function's error codes into our own vocabulary.
  QuizFailure _failureFor(FirebaseFunctionsException e) {
    switch (e.code) {
      case 'unauthenticated':
      case 'permission-denied':
        return const QuizFailure(
          QuizFailureKind.notSignedIn,
          'Please sign in with Google to make quizzes from your notes.',
        );
      case 'resource-exhausted':
        return const QuizFailure(
          QuizFailureKind.quotaUsedUp,
          'You have used this month’s free quizzes.',
        );
      case 'failed-precondition':
        return const QuizFailure(
          QuizFailureKind.tooFewQuestions,
          'We could not make enough good questions from these notes. '
          'Nothing was used up.',
        );
      case 'invalid-argument':
        // The server's message says what is wrong ("too short", "scan"...).
        return QuizFailure(
          QuizFailureKind.badNotes,
          e.message ?? 'We could not use these notes. Please try another.',
        );
      default: // internal, unavailable, deadline-exceeded...
        return const QuizFailure(
          QuizFailureKind.unknown,
          'Something went wrong. Please try again.',
        );
    }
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