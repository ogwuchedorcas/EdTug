import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:edtug/screens/review_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _question = Question.fromJson(const {
  'id': 's1_001',
  'subject': 'other',
  'topic': 's1',
  'type': 'mcq',
  'question': 'Who makes laws?',
  'options': ['Parliament', 'Police', 'Judges', 'Teachers'],
  'correctIndex': 0,
});

void main() {
  Future<void> openStudy(
    WidgetTester tester, {
    MatchMode? mode,
    bool empty = false,
    double width = 400,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          subjectsProvider.overrideWith((ref) async => const <Subject>[]),
          setsProvider.overrideWith(
            (ref) async => [
              QuizSet(
                id: 's1',
                name: 'A rather long name for my civics notes, chapter 3',
                subject: 'other',
                questions: [if (!empty) _question],
                createdAt: DateTime(2026),
              ),
            ],
          ),
        ],
        child: MaterialApp(home: SubjectsScreen(mode: mode)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
  }

  // The mascot animates for ever, so pumpAndSettle would never finish.
  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.tap(what);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('tapping a note plays it, without showing answers', (
    tester,
  ) async {
    await openStudy(tester);
    await tap(tester, find.textContaining('civics notes'));
    expect(find.byType(ModeScreen), findsOneWidget);
    expect(find.byType(ReviewScreen), findsNothing);
    expect(find.textContaining('Parliament'), findsNothing);
    final screen = tester.widget<ModeScreen>(find.byType(ModeScreen));
    expect(screen.questions, [_question]);
  });

  testWidgets('with the mode already chosen, it goes to match setup', (
    tester,
  ) async {
    await openStudy(tester, mode: MatchMode.values.first);
    await tap(tester, find.textContaining('civics notes'));
    expect(find.byType(MatchSetupScreen), findsOneWidget);
    expect(find.byType(ReviewScreen), findsNothing);
  });

  testWidgets('Review opens the questions with their answers', (tester) async {
    await openStudy(tester);
    await tap(tester, find.text('Review questions'));
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('Answer: Parliament'), findsOneWidget);
    expect(find.byType(ModeScreen), findsNothing);
  });

  testWidgets('a set with no questions opens Review, not an empty game', (
    tester,
  ) async {
    await openStudy(tester, empty: true);
    await tap(tester, find.textContaining('civics notes'));
    expect(find.byType(ReviewScreen), findsOneWidget);
  });

  testWidgets('a long name fits above Review on a small phone', (
    tester,
  ) async {
    await openStudy(tester, width: 320);
    expect(tester.takeException(), isNull);
    expect(find.text('Review questions'), findsOneWidget);
  });
}
