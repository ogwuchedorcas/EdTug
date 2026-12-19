// Turns a question into its sealed answer key for the Realtime Database.
// Pure: no database, no files. The Dart app must produce the SAME encoded text.

// Same cleaning as Question._normalize in the app: trim, lowercase, collapse spaces.
function normalize(s) {
  return s.trim().toLowerCase().replace(/\s+/g, ' ');
}

// Returns { encoded } or { problem }.
function encodeAnswer(raw) {
  const clean = normalize(String(raw));
  if (clean.length === 0) return { problem: 'has an empty answer' };
  let out = '';
  for (const ch of clean) {
    if (/[a-z0-9 _-]/.test(ch)) {
      out += ch;
    } else {
      const code = ch.codePointAt(0);
      if (code > 127) return { problem: `has an answer with an unsupported character "${ch}"` };
      out += '%' + code.toString(16).toUpperCase().padStart(2, '0');
    }
  }
  if (out.length > 60) return { problem: `has an answer longer than 60 characters once encoded` };
  return { encoded: out };
}

// Returns { key } or { problems: [...] }.
function buildKey(q) {
  if (q.type === 'typed') {
    if (!Array.isArray(q.answers) || q.answers.length === 0) {
      return { problems: ['typed question has no answers'] };
    }
    const accepted = {};
    const problems = [];
    for (const a of q.answers) {
      const r = encodeAnswer(a);
      if (r.problem) problems.push(r.problem);
      else accepted[r.encoded] = true;
    }
    if (problems.length > 0) return { problems };
    return { key: { accepted } };
  }
  if (!Number.isInteger(q.correctIndex) || q.correctIndex < 0 || q.correctIndex > 3) {
    return { problems: ['correctIndex must be a whole number from 0 to 3'] };
  }
  return { key: { choice: q.correctIndex } };
}

module.exports = { normalize, encodeAnswer, buildKey };