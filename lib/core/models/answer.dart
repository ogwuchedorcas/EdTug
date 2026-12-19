/// What a player submits for a question.
sealed class Answer {
  const Answer();
}

/// A tapped option in a multiple-choice question.
class ChoiceAnswer extends Answer {
  final int index;
  const ChoiceAnswer(this.index);
}

/// Text typed in for a typed question.
class TypedAnswer extends Answer {
  final String text;
  const TypedAnswer(this.text);
}
