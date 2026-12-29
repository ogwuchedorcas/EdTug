import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:edtug/screens/online_create_screen.dart';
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
const _adding = Topic(
  id: 'math_add',
  subjectId: 'math',
  name: 'Adding',
  order: 1,
  questionCount: 16,
  contentVersion: 1,
);

QuizSet _set(String name, int questions) => QuizSet(
  id: name,
  name: name,
  subject: 'other',
  createdAt: DateTime(2026),
  questions: [
    for (var i = 0; i < questions; i++)
      MultipleChoiceQuestion(
        id: '${name}_$i',
        subject: 'other',
        topic: name,
        questionText: 'Q$i?',
        options: const ['a', 'b', 'c', 'd'],
        correctIndex: 0,
      ),
  ],
);

void main() {
  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    List<QuizSet> sets = const [],
  }) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          subjectsProvider.overrideWith((ref) async => const [_math]),
          topicsProvider.overrideWith((ref, id) async => const [_adding]),
          setsProvider.overrideWith((ref) async => sets),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    // Subjects, topics and notes load one after another.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  // The mascot animates for ever, so pumpAndSettle would never finish.
  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('no notes: no My Notes choice, topics as before', (tester) async {
    await open(tester, const OnlineCreateScreen(), sets: [_set('Empty', 0)]);
    expect(find.text('My Notes'), findsNothing);
    expect(find.text('Adding'), findsOneWidget);
    expect(find.text('16 questions available'), findsOneWidget);
    expect(find.textContaining('come up again'), findsNothing);
  });

  testWidgets('choose My Notes, change to another set, go back to a topic', (
    tester,
  ) async {
    await open(
      tester,
      const OnlineCreateScreen(),
      sets: [_set('Plants', 6), _set('Civics', 30)],
    );
    await tap(tester, find.text('My Notes'));
    expect(find.text('Plants'), findsOneWidget);
    expect(find.text('Adding'), findsNothing);
    expect(find.textContaining('from your notes'), findsOneWidget);
    expect(find.textContaining('With 6 questions'), findsOneWidget);

    await tap(tester, find.text('Change'));
    await tap(tester, find.text('Civics'));
    expect(find.text('30 questions available'), findsOneWidget);
    expect(find.textContaining('come up again'), findsNothing);

    await tap(tester, find.text('Math'));
    expect(find.text('Adding'), findsOneWidget);
    expect(find.textContaining('from this topic'), findsOneWidget);
  });

  testWidgets('from a note: Online opens with that note chosen', (
    tester,
  ) async {
    final set = _set('A rather long name for my civics notes, chapter 3', 6);
    await open(
      tester,
      ModeScreen(
        subject: Subject.other,
        topic: Topic(
          id: set.id,
          subjectId: 'other',
          name: set.name,
          order: 0,
          questionCount: 6,
          contentVersion: 1,
        ),
        questions: set.questions,
      ),
      sets: [set],
    );
    await tap(tester, find.text('Online'));
    expect(find.byType(OnlineCreateScreen), findsOneWidget);
    expect(find.text(set.name), findsOneWidget);
    expect(find.text('6 questions available'), findsOneWidget);
  });

  testWidgets('from a topic: Online still opens with that topic', (
    tester,
  ) async {
    await open(tester, const ModeScreen(subject: _math, topic: _adding));
    await tap(tester, find.text('Online'));
    expect(find.text('16 questions available'), findsOneWidget);
  });
}
