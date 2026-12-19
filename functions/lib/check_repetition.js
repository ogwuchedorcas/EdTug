// A style-injection ("begin every question with Hey!") leaves a fingerprint:
// nearly every question starts (or ends) with the same unusual word.
// This is a heuristic. Its word list is English, so tune it on real samples.

const MIN_QUESTIONS_TO_CHECK = 5; // too few questions to judge
const REPEAT_SHARE = 0.8;         // this share or more with the same word = suspicious

// Ordinary question openers and closers. Repeating these is normal.
const COMMON = new Set([
  'what', 'which', 'who', 'whom', 'whose', 'where', 'when', 'why', 'how',
  'in', 'on', 'at', 'of', 'to', 'the', 'a', 'an', 'is', 'are', 'was', 'were',
  'do', 'does', 'did', 'can', 'could', 'according', 'if', 'name', 'identify',
  'select', 'choose', 'find', 'calculate', 'solve', 'simplify', 'evaluate',
  'complete', 'true', 'and', 'many', 'much', 'notes', 'text', 'passage',
]);

const wordsOf = (s) => String(s).toLowerCase().match(/[\p{L}\p{N}]+/gu) ?? [];

// Returns { edge, count, total } when suspicious, otherwise null.
// It never returns the word itself: that text came from the notes.
function findRepeatedEdge(questions) {
  if (questions.length < MIN_QUESTIONS_TO_CHECK) return null;

  for (const edge of ['first', 'last']) {
    const counts = new Map();
    for (const q of questions) {
      const w = wordsOf(q.question);
      const token = edge === 'first' ? w[0] : w[w.length - 1];
      if (token) counts.set(token, (counts.get(token) ?? 0) + 1);
    }
    for (const [token, count] of counts) {
      if (!COMMON.has(token) && count / questions.length >= REPEAT_SHARE) {
        return { edge, count, total: questions.length };
      }
    }
  }
  return null;
}

module.exports = { findRepeatedEdge };