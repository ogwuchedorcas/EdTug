// A stand-in for the real AI. It costs nothing. It builds simple questions
// from the notes' own sentences, so the whole pipeline can be tested.
const { MAX_OPTION_CHARS } = require('./build_prompt');

// As many whole words as fit in one answer button.
function shorten(words) {
  let text = '';
  for (const word of words) {
    if (`${text} ${word}`.trim().length > MAX_OPTION_CHARS) break;
    text = `${text} ${word}`.trim();
  }
  return text;
}

async function generateQuestions({ notesText, ask }) {
  const sentences = notesText
    .split(/(?<=[.!?])\s+/)
    .map((s) => s.trim())
    .filter((s) => s.split(/\s+/).length >= 8);

  return sentences.slice(0, ask).map((sentence) => {
    const words = sentence.split(/\s+/);
    return {
      type: 'mcq',
      question: `Complete the statement: "${words.slice(0, 5).join(' ')} ..."`,
      options: [shorten(words.slice(5)), 'It is not mentioned', 'None of the above', 'All of the above'],
      correctIndex: 0,
      evidence: sentence,
    };
  });
}

module.exports = { generateQuestions };
