// A "no" the player may see. `code` is for the app, `message` is friendly text.
// The app turns these codes into its own failures (quiz_server_client.dart).
const STATUS = {
  'bad-request': 400,       // the app sent something odd
  unauthenticated: 401,     // no sign-in pass, or an expired one
  'google-required': 403,   // a guest: must sign in with Google
  'bad-notes': 400,         // too short, too long, a scan, unreadable...
  'too-few-questions': 422, // the AI gave too few good ones
  'quota-used-up': 429,     // this player's free quizzes are used up
  unavailable: 503,         // daily limit reached, or the AI balance is empty
  'timed-out': 504,         // the AI took too long
  internal: 500,
};

class QuizError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
    this.status = STATUS[code] ?? 500;
  }
}

module.exports = { QuizError };
