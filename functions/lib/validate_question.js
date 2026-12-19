// The rules every question must pass. Returns a list of problems
// (an empty list means the question is valid). Pure: no globals, no I/O.

const isText = (v) => typeof v === 'string' && v.trim().length > 0;

function validateQuestion(q, topic) {
  if (!q || typeof q !== 'object') return ['is not an object'];

  const problems = [];
  if (!isText(q.id)) problems.push('has no id');
  if (q.subject !== topic.subject) {
    problems.push(`has subject "${q.subject}", expected "${topic.subject}"`);
  }
  if (q.topic !== topic.id) {
    problems.push(`has topic "${q.topic}", expected "${topic.id}"`);
  }
  if (!isText(q.question)) problems.push('has empty text');

  const type = q.type ?? 'mcq';
  if (type === 'mcq') {
    const opts = q.options;
    if (!Array.isArray(opts) || opts.length < 2 || !opts.every(isText)) {
      problems.push('needs at least 2 non-empty text options');
      return problems; // later checks would crash on bad options
    }
    if (new Set(opts).size !== opts.length) problems.push('has duplicate options');
    if (!Number.isInteger(q.correctIndex) || q.correctIndex < 0 || q.correctIndex >= opts.length) {
      problems.push('has a correctIndex outside its options');
    }
  } else if (type === 'typed') {
    const mode = q.inputMode ?? 'text';
    if (!['number', 'text'].includes(mode)) problems.push(`has unknown inputMode "${mode}"`);
    if (!Array.isArray(q.answers) || q.answers.length === 0 || !q.answers.every(isText)) {
      problems.push('needs a non-empty "answers" list');
    }
  } else {
    problems.push(`has unknown type "${type}"`);
  }
  return problems;
}

module.exports = { validateQuestion };