// Turns the AI's raw output into trustworthy questions.
// Anything that fails a rule is dropped, with a reason.

const { validateQuestion } = require('./validate_question');

const { MAX_QUESTION_CHARS, MAX_OPTION_CHARS } = require('./build_prompt');
const MIN_EVIDENCE_CHARS = 10;

// Lowercase, strip punctuation and extra spaces, so "Cats, dogs." matches "cats dogs".
const normalize = (s) =>
  String(s).toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim();

// "12", "-3", "0.5", "1/2" are numbers; "twelve" is not.
const isNumberLike = (s) => /^-?(\d+(\.\d+)?|\d+\/\d+)$/.test(String(s).trim());

function sanitizeGenerated(rawQuestions, { notesText, subject, setId }) {
  const notes = normalize(notesText);
  const seenQuestions = new Set();
  const kept = [];
  const dropped = [];

  const list = Array.isArray(rawQuestions) ? rawQuestions : [];
  list.forEach((raw, i) => {
    const drop = (reason) => dropped.push({ index: i, reason, raw });
    if (!raw || typeof raw !== 'object') return drop('is not an object');

    // Build OUR version of the question. The id, subject and topic come
    // from the server, never from the AI.
    const type = raw.type ?? 'mcq';
    const q = {
      id: `${setId}_${String(kept.length + 1).padStart(3, '0')}`,
      subject,
      topic: setId,
      type,
      question: typeof raw.question === 'string' ? raw.question.trim() : raw.question,
    };
    if (type === 'mcq') {
      q.options = raw.options;
      q.correctIndex = raw.correctIndex;
      } else if (type === 'typed') {
      q.inputMode = raw.inputMode ?? 'text';
      q.answers = raw.answers;
      if (q.inputMode === 'number' && Array.isArray(q.answers)) {
        // Keep only the spellings that really are numbers ("15000"),
        // and throw away the rest ("₦15,000", "four").
        q.answers = q.answers.filter(isNumberLike);
      }
    }
    if (typeof raw.explanation === 'string' && raw.explanation.trim()) {
      q.explanation = raw.explanation.trim();
    }

    // 1. The same rules as the bundled content.
    const problems = validateQuestion(q, { subject, id: setId });
    if (problems.length > 0) return drop(problems[0]);

    // 2. Stricter rules, for AI output only.
    if (q.question.length > MAX_QUESTION_CHARS) return drop('question is too long');
    if (type === 'mcq') {
      if (q.options.length !== 4) return drop('needs exactly 4 options');
      if (q.options.some((o) => o.length > MAX_OPTION_CHARS)) return drop('an option is too long');
    }

    // 3. The evidence must be a real passage from the notes.
    if (typeof raw.evidence !== 'string' || normalize(raw.evidence).length < MIN_EVIDENCE_CHARS) {
      return drop('has no usable evidence');
    }
    if (!notes.includes(normalize(raw.evidence))) {
      return drop('evidence was not found in the notes');
    }
    q.evidence = raw.evidence.trim();

    // 4. No repeats.
    const key = normalize(q.question);
    if (seenQuestions.has(key)) return drop('duplicate question');
    seenQuestions.add(key);

    kept.push(q);
  });

  return { kept, dropped };
}

module.exports = { sanitizeGenerated };