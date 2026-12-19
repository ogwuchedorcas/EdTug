// A stand-in for the real AI. It costs nothing. It builds simple questions
// from the notes' own sentences, so the whole pipeline can be tested.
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
      options: [words.slice(5).join(' '), 'It is not mentioned', 'None of the above', 'All of the above'],
      correctIndex: 0,
      evidence: sentence,
    };
  });
}

module.exports = { generateQuestions };