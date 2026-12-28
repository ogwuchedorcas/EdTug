import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/core/repositories/question_repo.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/online_create_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/screens/topics_screen.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _math = Subject(
  id: 'math',
  name: 'Math',
  order: 1,
  iconKey: 'math',
  colorHex: '#FFA630',
);

/// Lists fail until a refresh while [online].
class _Repo extends QuestionRepository {
  bool online = false;
  bool subjectsWork = false;
  bool topicsWork = false;
  int refreshes = 0;

  @override
  Future<void> refresh() async {
    refreshes++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (online) subjectsWork = topicsWork = true;
  }

  @override
  Future<List<Subject>> getSubjects() async => subjectsWork
      ? const [_math]
      : throw const QuestionDataException('secret detail');

  @override
  Future<List<Topic>> getTopics(String subjectId) async => topicsWork
      ? const [
          Topic(
            id: 'math_add',
            subjectId: 'math',
            name: 'Adding',
            order: 1,
            questionCount: 5,
            contentVersion: 1,
          ),
        ]
      : throw const QuestionDataException('secret detail');

  @override
  Future<QuestionPack> getPack(String topicId) async =>
      const QuestionPack(version: 1, questions: <Question>[]);
}

void main() {
  late _Repo repo;
  setUp(() => repo = _Repo());

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questionRepositoryProvider.overrideWithValue(repo),
          setsProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    // Subjects first, then their topics.
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
  }

  Future<void> tapRetry(WidgetTester tester) async {
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Trying again...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 10));
  }

  final screens = <String, (Widget Function(), String, String)>{
    'subjects': (() => const SubjectsScreen(mode: null), 'subjects', 'Math'),
    'topics': (
      () => const TopicsScreen(subject: _math, mode: null),
      'topics',
      'Adding',
    ),
    'create room': (() => const OnlineCreateScreen(), 'subjects', 'Adding'),
  };

  for (final MapEntry(key: name, value: (build, what, loaded))
      in screens.entries) {
    testWidgets('$name: Retry works once we are online', (tester) async {
      await show(tester, build());
      expect(find.text('We couldn\'t load the $what'), findsOneWidget);
      expect(find.textContaining('secret detail'), findsNothing);
      repo.online = true;
      await tapRetry(tester);
      expect(find.text(loaded), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('$name: still offline, Retry can be used again', (tester) async {
      await show(tester, build());
      await tapRetry(tester);
      expect(find.text('We couldn\'t load the $what'), findsOneWidget);
      await tapRetry(tester);
      expect(repo.refreshes, 2);
    });
  }

  testWidgets('create room: failed topics also get Retry', (tester) async {
    repo.subjectsWork = true;
    await show(tester, const OnlineCreateScreen());
    expect(find.text('We couldn\'t load the topics'), findsOneWidget);
    repo.online = true;
    await tapRetry(tester);
    expect(find.text('Adding'), findsOneWidget);
  });

  testWidgets('create room: the error still has a back button', (tester) async {
    await show(tester, const OnlineCreateScreen());
    expect(find.byType(RoundBackButton), findsOneWidget);
  });
}
