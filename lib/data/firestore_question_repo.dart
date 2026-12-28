import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../core/models/question.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../core/repositories/question_repo.dart';

/// Reads one document: the copy saved on the phone, or the one on the server.
/// Null (or an error) when there isn't one.
typedef ReadDoc =
    Future<Map<String, dynamic>?> Function(String path, {required bool saved});

ReadDoc _firestoreReader() => (path, {required saved}) async {
  final snap = await FirebaseFirestore.instance
      .doc(path)
      .get(GetOptions(source: saved ? Source.cache : Source.server));
  return snap.data();
};

/// Reads content from Firestore, keeps a copy on the device, and falls back
/// to the bundled files whenever Firestore can't be used.
///
/// The saved list of topics is shown at once; the newest one is fetched in the
/// background and announced through [changes].
class FirestoreQuestionRepository extends QuestionRepository {
  FirestoreQuestionRepository({
    required QuestionRepository fallback,
    ReadDoc? read, // tests pass their own
    Duration serverTimeout = const Duration(seconds: 6),
  }) : _fallback = fallback,
       _read = read ?? _firestoreReader(),
       _serverTimeout = serverTimeout;

  static const _indexPath = 'content/index';
  static const _retryDelay = Duration(minutes: 1);

  final QuestionRepository _fallback;
  final ReadDoc _read;
  final Duration _serverTimeout;

  List<Subject>? _subjects;
  List<Topic>? _topics;
  bool _bundledShown = false; // the bundled list was handed out
  final Map<String, QuestionPack> _packs = {};

  // Shared by callers that arrive together.
  Future<void>? _loading;
  Future<void>? _fetching;

  // After a failure, don't make the player wait again for a minute.
  DateTime? _retryIndexAfter;
  final Map<String, DateTime> _retryPackAfter = {};

  final _changes = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changes.stream;

  void dispose() => _changes.close();

  // ---------------------------------------------------------------- index

  @override
  Future<List<Subject>> getSubjects() async {
    try {
      await _loadIndex();
      return _subjects!;
    } catch (e) {
      debugPrint('Using bundled subjects ($e)');
      _bundledShown = true;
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
      _bundledShown = true;
      return _fallback.getTopics(subjectId);
    }
  }

  @override
  Future<void> refresh() async {
    try {
      await _fetchIndex();
      _retryPackAfter.clear(); // we are online: try downloads again
    } catch (e) {
      debugPrint('Content refresh failed ($e)');
    }
  }

  Future<void> _loadIndex() async {
    if (_topics != null) return;
    if (_isBefore(_retryIndexAfter)) {
      throw const QuestionDataException('Skipping Firestore after a failure');
    }
    await (_loading ??= _loadFirstIndex().whenComplete(() => _loading = null));
  }

  /// Saved copy first, so slow internet never keeps the player waiting.
  Future<void> _loadFirstIndex() async {
    try {
      final saved = await _read(_indexPath, saved: true);
      if (_topics != null) return; // a refresh was faster, and is newer
      _useIndex(saved);
      debugPrint('Content list: saved copy, checking for a newer one');
      unawaited(refresh());
      return;
    } catch (_) {
      // Nothing usable saved yet: wait for the server.
    }
    try {
      await _fetchIndex();
    } catch (_) {
      _retryIndexAfter = DateTime.now().add(_retryDelay);
      rethrow;
    }
  }

  Future<void> _fetchIndex() => _fetching ??= () async {
    final data = await _read(_indexPath, saved: false).timeout(_serverTimeout);
    final alreadyShown = _topics != null || _bundledShown;
    _useIndex(data);
    debugPrint('Content list: from server');
    if (alreadyShown && !_changes.isClosed) _changes.add(null);
  }().whenComplete(() => _fetching = null);

  void _useIndex(Map<String, dynamic>? data) {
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

  bool _isBefore(DateTime? time) =>
      time != null && DateTime.now().isBefore(time);

  // ------------------------------------------------------------ questions

  @override
  Future<QuestionPack> getPack(String topicId) async {
    try {
      return await _loadPack(topicId);
    } catch (e) {
      debugPrint('Using bundled questions for $topicId ($e)');
      return _fallback.getPack(topicId);
    }
  }

  Future<QuestionPack> _loadPack(String topicId) async {
    await _loadIndex();

    final matches = _topics!.where((t) => t.id == topicId);
    if (matches.isEmpty) {
      throw QuestionDataException('Unknown topic "$topicId"');
    }
    final wanted = matches.first.contentVersion;

    // 1. A copy we already have needs no download, if it is new enough.
    //    (Newer than the list is fine: versions only go up.)
    final have = _packs[topicId] ?? await _readSavedPack(topicId);
    if (have != null &&
        (have.version >= wanted || _isBefore(_retryPackAfter[topicId]))) {
      return _packs[topicId] = have;
    }

    // 2. Otherwise download it (1 read).
    try {
      debugPrint('Pack $topicId: downloading v$wanted');
      final data = await _read(
        'packs/$topicId',
        saved: false,
      ).timeout(_serverTimeout);
      return _packs[topicId] = _parsePack(data, topicId);
    } catch (e) {
      // 3. Offline: an older copy beats nothing.
      if (have == null) rethrow;
      debugPrint('Pack $topicId: download failed ($e), using v${have.version}');
      _retryPackAfter[topicId] = DateTime.now().add(_retryDelay);
      return _packs[topicId] = have;
    }
  }

  /// The copy saved on the phone, or null if there isn't a usable one.
  Future<QuestionPack?> _readSavedPack(String topicId) async {
    try {
      return _parsePack(await _read('packs/$topicId', saved: true), topicId);
    } catch (_) {
      return null;
    }
  }

  QuestionPack _parsePack(Map<String, dynamic>? data, String topicId) {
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

    return QuestionPack(
      version: data['contentVersion'] as int,
      questions: questions,
    );
  }
}
