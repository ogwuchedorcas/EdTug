/// Every way the quiz kitchen can say "no", in the app's own words.
/// Both the fake and the real (cloud) service throw this, so the
/// screens only ever learn one set of failures.
enum QuizFailureKind {
  notSignedIn, // anonymous or signed out: Google sign-in required
  badNotes, // too short, too long, unreadable, too big...
  quotaUsedUp, // this month's allowance is gone
  tooFewQuestions, // AI gave fewer than 5 good ones; allowance refunded
  unavailable, // not live yet, or the server's daily limit is reached
  offline, // the server could not be reached
  unknown, // timeout, anything unexpected
}

class QuizFailure implements Exception {
  final QuizFailureKind kind;

  /// Friendly text the screen can show as-is.
  final String message;

  const QuizFailure(this.kind, this.message);

  @override
  String toString() => 'QuizFailure($kind): $message';
}
