import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/online/answer_encoder.dart';
import 'package:edtug/core/online/room_notes.dart';
import 'package:flutter_test/flutter_test.dart';

Question mcq({
  String id = 'set1_001',
  String text = 'What do plants need?',
  List<String> options = const ['Light', 'Sand', 'Salt', 'Ice'],
  int correct = 2,
}) => MultipleChoiceQuestion(
  id: id,
  subject: 'other',
  topic: 'set1',
  questionText: text,
  explanation: 'from the notes',
  options: options,
  correctIndex: correct,
);

Question typed({
  String id = 'set1_002',
  List<String> answers = const ['0.5', '1/2'],
}) => TypedQuestion(
  id: id,
  subject: 'other',
  topic: 'set1',
  questionText: 'How much is half?',
  inputMode: InputMode.number,
  answers: answers,
);

RoomNotes notes(List<Question> q) =>
    RoomNotes(name: 'Plants', subjectId: 'other', questions: q);

List<Question>? read(Object? raw, {int count = 2}) =>
    RoomNotes.questionsFromRoom(
      raw,
      count: count,
      subjectId: 'other',
      code: 'K7P2QX',
    );

void main() {
  final copy = {
    'set1_002': RoomNotes.questionToRoom(typed()),
    'set1_001': RoomNotes.questionToRoom(mcq()),
  };

  test('the friend gets the same questions and answers', () {
    final [q1, q2] = read(copy)!;
    expect((q1.id, q1.questionText), ('set1_001', 'What do plants need?'));
    expect(q1.isCorrect(const ChoiceAnswer(2)), isTrue);
    expect(q1.isCorrect(const ChoiceAnswer(0)), isFalse);
    expect((q1 as MultipleChoiceQuestion).options, [
      'Light',
      'Sand',
      'Salt',
      'Ice',
    ]);
    expect((q2 as TypedQuestion).inputMode, InputMode.number);
    expect(q2.isCorrect(const TypedAnswer('1/2')), isTrue);
    expect(q2.isCorrect(const TypedAnswer('2')), isFalse);
  });

  test('Firebase may return the lists as maps', () {
    final q = read({
      'a': {
        ...RoomNotes.questionToRoom(mcq()),
        'options': {'0': 'w', '1': 'x', '2': 'y', '3': 'z'},
      },
    }, count: 1)!.single;
    expect((q as MultipleChoiceQuestion).options, ['w', 'x', 'y', 'z']);
  });

  test('missing or damaged copies are refused, not half played', () {
    expect(read(null), isNull);
    expect(read(copy, count: 3), isNull);
    expect(
      read({
        ...copy,
        'set1_001': {'text': 'Only text', 'type': 'mcq'},
      }),
      isNull,
    );
    expect(read({...copy, 'set1_001': 'text'}), isNull);
  });

  test('the answer sheet matches what each phone sends', () {
    expect(RoomNotes.answerSheetFor(mcq()), {'choice': 2});
    final sheet = RoomNotes.answerSheetFor(typed())!['accepted'] as Map;
    for (final a in ['0.5', '1/2']) {
      expect(sheet[encodeTypedAnswer(a)], isTrue);
    }
  });

  test('an answer the server cannot store is dropped on both sides', () {
    final q = typed(answers: ['٥', '5']);
    expect((RoomNotes.answerSheetFor(q)!['accepted'] as Map).keys, ['5']);
    expect(RoomNotes.questionToRoom(q)['answers'], ['5']);
  });

  test('only questions the server can check are played', () {
    final bad = [
      typed(id: 'a', answers: ['٥']),
      mcq(id: 'b', options: ['yes', 'no'], correct: 0),
      mcq(id: 'c', text: 'x' * 121),
      mcq(id: 'd', options: ['x' * 41, 'b', 'c', 'd']),
      mcq(id: 'not/allowed'),
    ];
    expect(notes([...bad, mcq()]).playable!.questions.single.id, 'set1_001');
    expect(notes(bad).playable, isNull);
    final many = [for (var i = 0; i < 70; i++) mcq(id: 'q$i')];
    expect(notes(many).playable!.questions, hasLength(60));
  });
}
