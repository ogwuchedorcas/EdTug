import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/widgets/note_details_sheet.dart';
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

void main() {
  NoteDetails? chosen;

  Future<void> openSheet(
    WidgetTester tester,
    Future<List<Subject>> Function() subjects,
  ) async {
    chosen = null;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [subjectsProvider.overrideWith((ref) => subjects())],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await showNoteDetailsSheet(
                context,
                suggestedName: 'My notes',
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String subject) async {
    await tester.tap(find.text(subject));
    await tester.pump();
    await tester.tap(find.text('Generate questions'));
    await tester.pumpAndSettle();
  }

  testWidgets('Other comes last and can be chosen', (tester) async {
    await openSheet(tester, () async => const [_math]);
    expect(
      tester.getTopLeft(find.text('Other')).dx,
      greaterThan(tester.getTopLeft(find.text('Math')).dx),
    );
    await choose(tester, 'Other');
    expect(chosen, (subjectId: 'other', name: 'My notes'));
  });

  testWidgets('a listed subject still works', (tester) async {
    await openSheet(tester, () async => const [_math]);
    await choose(tester, 'Math');
    expect(chosen?.subjectId, 'math');
  });

  testWidgets('Other can be chosen when the list fails to load', (
    tester,
  ) async {
    await openSheet(tester, () async => throw StateError('offline'));
    expect(find.text('Could not load subjects.'), findsOneWidget);
    await choose(tester, 'Other');
    expect(chosen?.subjectId, 'other');
  });

  testWidgets('My Notes shows "Other", not the id', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          subjectsProvider.overrideWith((ref) async => const [_math]),
          setsProvider.overrideWith(
            (ref) async => [
              QuizSet(
                id: 's1',
                name: 'Civics',
                subject: 'other',
                questions: const [],
                createdAt: DateTime(2026),
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: SubjectsScreen(mode: null)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Civics'), findsOneWidget);
    expect(find.textContaining('Other ·'), findsOneWidget);
  });

  test('forNotes: listed, other, unknown, and list not loaded', () {
    expect(Subject.forNotes('math', const [_math]).name, 'Math');
    expect(Subject.forNotes('other', const [_math]).name, 'Other');
    expect(Subject.forNotes('other', null).name, 'Other');
    expect(Subject.forNotes('history', const [_math]).name, 'history');
  });
}
