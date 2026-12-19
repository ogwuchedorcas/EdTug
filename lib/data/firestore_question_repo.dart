import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/models/question.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../core/repositories/question_repo.dart';

/// A downloaded pack: its version, and its questions.
typedef _Pack = ({int version, List<Question> questions});

/// Reads content from Firestore, keeps a copy on the device, and falls back
/// to [fallback] (the bundled files) whenever Firestore can't be used.
class FirestoreQuestionRepository implements QuestionRepository {
  static const _serverTimeout = Duration(seconds: 6);
  static const _retryDelay = Duration(minutes: 1);

  final FirebaseFirestore _db;
  final QuestionRepository _fallback;

  List<Subject>? _subjects;
  List<Topic>? _topics;
  final Map<String, List<Question>> _questionCache = {};

  Future<void>? _indexLoading; // shared by callers that arrive together
  DateTime? _retryAfter; // after a failure, skip Firestore for a minute

  FirestoreQuestionRepository({
    required QuestionRepository fallback,
    FirebaseFirestore? firestore,
  })  : _fallback = fallback,
        _db = firestore ?? FirebaseFirestore.instance;

  // ---------------------------------------------------------------- index

  @override
  Future<List<Subject>> getSubjects() async {
    try {
      await _loadIndex();
      return _subjects!;
    } catch (e) {
      debugPrint('Using bundled subjects ($e)');
      return _fallback.getSubjects();
    }
  }

  @override
  Future<List<Topic>> getTopics(String subjectId) async {
    try {
      await _loadIndex();
      return _topics!.where((t) => t.subjectId == subjectId).toList();
    } catch (e) {
      debugPrint('Using bundled topics ($e)');
      return _fallback.getTopics(subjectId);
    }
  }

  Future<void> _loadIndex() async {
    if (_subjects != null && _topics != null) return;

    final retryAfter = _retryAfter;
    if (retryAfter != null && DateTime.now().isBefore(retryAfter)) {
      throw const QuestionDataException('Skipping Firestore after a failure');
    }

    try {
      await (_indexLoading ??= _fetchIndex());
    } catch (e) {
      _retryAfter = DateTime.now().add(_retryDelay);
      rethrow;
    } finally {
      _indexLoading = null;
    }
  }

  Future<void> _fetchIndex() async {
    final snap = await _readDoc(_db.collection('content').doc('index'));
    final data = snap.data();
    if (data == null) {
      throw const QuestionDataException('content/index is missing');
    }

    final subjects = (data['subjects'] as List)
        .map((e) => Subject.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    final topics = (data['topics'] as List)
        .map((e) => Topic.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    // Store only after BOTH lists parsed successfully.
    _subjects = subjects;
    _topics = topics;
  }

  /// Server first. If that fails (offline, slow), the copy saved on the phone.
  Future<DocumentSnapshot<Map<String, dynamic>>> _readDoc(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final snap = await ref
          .get(const GetOptions(source: Source.server))
          .timeout(_serverTimeout);
      debugPrint('Firestore ${ref.path}: from server');
      return snap;
    } catch (e) {
      debugPrint('Firestore ${ref.path}: server failed ($e), trying saved copy');
      final snap = await ref.get(const GetOptions(source: Source.cache));
      debugPrint('Firestore ${ref.path}: from saved copy');
      return snap;
    }
  }

  // ------------------------------------------------------------ questions

  @override
  Future<List<Question>> getQuestions(String topicId) async {
    final inMemory = _questionCache[topicId];
    if (inMemory != null) return inMemory;

    try {
      return _questionCache[topicId] = await _loadPack(topicId);
    } catch (e) {
      debugPrint('Using bundled questions for $topicId ($e)');
      return _fallback.getQuestions(topicId);
    }
  }

  Future<List<Question>> _loadPack(String topicId) async {
    await _loadIndex();

    final matches = _topics!.where((t) => t.id == topicId);
    if (matches.isEmpty) {
      throw QuestionDataException('Unknown topic "$topicId"');
    }
    final topic = matches.first;
    final ref = _db.collection('packs').doc(topicId);

    // 1. A saved copy at the current version needs no read at all.
    final saved = await _readSavedPack(ref, topicId);
    if (saved != null && saved.version == topic.contentVersion) {
      debugPrint('Pack $topicId: saved copy v${saved.version} is current');
      return saved.questions;
    }

    // 2. Otherwise download it (1 read).
    try {
      debugPrint('Pack $topicId: downloading v${topic.contentVersion}');
      final snap = await ref
          .get(const GetOptions(source: Source.server))
          .timeout(_serverTimeout);
      return _parsePack(snap, topicId).questions;
    } catch (e) {
      // 3. Offline: an older saved copy beats nothing.
      if (saved != null) {
        debugPrint('Pack $topicId: download failed ($e), using v${saved.version}');
        return saved.questions;
      }
      rethrow;
    }
  }

  /// The copy saved on the phone, or null if there isn't a usable one.
  Future<_Pack?> _readSavedPack(
    DocumentReference<Map<String, dynamic>> ref,
    String topicId,
  ) async {
    try {
      final snap = await ref.get(const GetOptions(source: Source.cache));
      return _parsePack(snap, topicId);
    } catch (_) {
      return null;
    }
  }

  _Pack _parsePack(DocumentSnapshot<Map<String, dynamic>> snap, String topicId) {
    final data = snap.data();
    if (data == null) throw QuestionDataException('Pack "$topicId" not found');

    final questions = <Question>[];
    final seenIds = <String>{};

    for (final item in (data['questions'] as List)) {
      final q = Question.fromJson(Map<String, dynamic>.from(item as Map));
      if (q.topic != topicId) {
        throw FormatException('Question "${q.id}" belongs to "${q.topic}"');
      }
      if (!seenIds.add(q.id)) {
        throw FormatException('Duplicate question id "${q.id}"');
      }
      questions.add(q);
    }
    if (questions.isEmpty) {
      throw QuestionDataException('Pack "$topicId" has no questions');
    }

    return (version: data['contentVersion'] as int, questions: questions);
  }
}