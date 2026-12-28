import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/models/question.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../core/repositories/question_repo.dart';

class LocalQuestionRepository extends QuestionRepository {
  static const _basePath = 'assets/content';
  static const _indexPath = '$_basePath/index.json';

  List<Subject>? _subjects;
  List<Topic>? _topics;
  final Map<String, QuestionPack> _packs = {};

  /// Reads index.json once. Later calls return immediately.
  Future<void> _loadIndex() async {
    if (_subjects != null && _topics != null) return;

    final data = await _readJson(_indexPath);

    try {
      final subjects =
          (data['subjects'] as List)
              .map((e) => Subject.fromJson(e as Map<String, dynamic>))
              .toList()
            ..sort((a, b) => a.order.compareTo(b.order));

      final topics =
          (data['topics'] as List)
              .map((e) => Topic.fromJson(e as Map<String, dynamic>))
              .toList()
            ..sort((a, b) => a.order.compareTo(b.order));

      // Store only after BOTH lists parsed successfully.
      _subjects = subjects;
      _topics = topics;
    } on FormatException catch (e) {
      throw QuestionDataException('Problem in "$_indexPath": ${e.message}');
    } on TypeError catch (e) {
      throw QuestionDataException('Malformed index "$_indexPath": $e');
    }
  }

  /// Reads json asset file and decodes it, turning any failure into a
  /// QuestionDataException that names the file.
  Future<Map<String, dynamic>> _readJson(String path) async {
    try {
      final raw = await rootBundle.loadString(path);
      return jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException catch (e) {
      throw QuestionDataException('Invalid JSON in "$path": ${e.message}');
    } catch (e) {
      throw QuestionDataException('Could not read "$path": $e');
    }
  }

  @override
  Future<List<Subject>> getSubjects() async {
    await _loadIndex();
    return _subjects!;
  }

  @override
  Future<List<Topic>> getTopics(String subjectId) async {
    await _loadIndex();
    return _topics!.where((t) => t.subjectId == subjectId).toList();
  }

  @override
  Future<QuestionPack> getPack(String topicId) async {
    final cached = _packs[topicId];
    if (cached != null) return cached;

    await _loadIndex();
    final matches = _topics!.where((t) => t.id == topicId);
    if (matches.isEmpty) {
      throw QuestionDataException('Unknown topic "$topicId"');
    }
    final topic = matches.first;
    final path = _pathFor(topic);

    final data = await _readJson(path);

    final questions = <Question>[];
    final seenIds = <String>{};

    try {
      for (final item in (data['questions'] as List)) {
        final q = Question.fromJson(item as Map<String, dynamic>);

        if (q.topic != topicId) {
          throw FormatException(
            'Question "${q.id}" belongs to "${q.topic}", not "$topicId"',
          );
        }
        if (!seenIds.add(q.id)) {
          throw FormatException('Duplicate question id "${q.id}"');
        }
        questions.add(q);
      }
    } on FormatException catch (e) {
      throw QuestionDataException('Problem in "$path": ${e.message}');
    } on TypeError catch (e) {
      throw QuestionDataException('Malformed question in "$path": $e');
    }

    if (questions.length != topic.questionCount) {
      debugPrint(
        'Warning: topic "$topicId" says ${topic.questionCount} questions '
        'but the file has ${questions.length}.',
      );
    }

    return _packs[topicId] = QuestionPack(
      version: topic.contentVersion,
      questions: questions,
    );
  }

  /// math_add_subtract -> assets/content/math/add_subtract.json
  String _pathFor(Topic topic) {
    final prefix = '${topic.subjectId}_';
    final fileName = topic.id.startsWith(prefix)
        ? topic.id.substring(prefix.length)
        : topic.id;
    return '$_basePath/${topic.subjectId}/$fileName.json';
  }
}
