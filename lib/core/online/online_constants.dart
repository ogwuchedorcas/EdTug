/// These numbers must match database.rules.json. Change both together.
const int minAnswerGapMs = 600; // minimum gap between a player's answers
const int answerGraceMs = 2000; // answers still accepted after the end
const int claimGraceMs = 4000; // point-card claims still accepted after the end
const int whistleAfterMs = 45000; // how long the opponent must be lost

/// A player's own taps are spaced this far apart (the rules need 600 ms).
const int tapLockMs = minAnswerGapMs + 100;