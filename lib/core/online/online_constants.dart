/// These numbers must match database.rules.json. Change both together.
const int minAnswerGapMs = 600; // minimum gap between a player's answers
const int answerGraceMs = 2000; // answers still accepted after the end
const int claimGraceMs = 4000; // point-card claims still accepted after the end
const int whistleAfterMs = 45000; // how long the opponent must be lost

/// Not in the rules: joining is refused when the host has been gone this long.
/// Long enough for a host who is in another app, sending the code.
const int hostGoneAfterMs = 120000;

/// A player's own taps are spaced this far apart (the rules need 600 ms).
const int tapLockMs = minAnswerGapMs + 100;