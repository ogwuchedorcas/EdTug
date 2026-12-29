import 'package:flutter/widgets.dart';

import '../core/models/match_mode.dart';
import '../core/models/question.dart';
import '../core/models/quiz_set.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import 'match_setup_screen.dart';
import 'mode_screen.dart';

/// The first screen of playing a player's own notes. It dresses the set up as
/// a Topic, which the game screens already understand.
/// [subjects] is the subject list, or null while it isn't loaded.
/// [mode] null = the player chooses it on the Mode screen.
/// [questions] defaults to everything in the set.
Widget notesQuizScreen(
  QuizSet set, {
  required List<Subject>? subjects,
  required MatchMode? mode,
  List<Question>? questions,
}) {
  final playing = questions ?? set.questions;
  final subject = Subject.forNotes(set.subject, subjects);
  final topic = Topic(
    id: set.id,
    subjectId: set.subject,
    name: set.name,
    order: 0,
    questionCount: playing.length,
    contentVersion: 1,
  );
  return mode == null
      ? ModeScreen(subject: subject, topic: topic, questions: playing)
      : MatchSetupScreen(
          subject: subject,
          topic: topic,
          mode: mode,
          questions: playing,
        );
}
