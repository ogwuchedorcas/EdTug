// Runs one notes file through the real AI and the sanitizer. Costs a little.
const fs = require('fs');
const { targetCount, buildPrompt, countWords } = require('./lib/build_prompt');
const { sanitizeGenerated } = require('./lib/sanitize_generated');
const { generateWithUsage } = require('./lib/gemini_ai');

const [file, subject = 'science'] = process.argv.slice(2);
if (!file) {
  console.error('Usage: node functions/test_real_ai.js notes.txt [subject]');
  process.exit(1);
}

// USD per million tokens (Gemini 3.5 Flash-Lite, checked November 2026).
const PRICE_IN = 0.30;
const PRICE_OUT = 2.50;

(async () => {
  const notesText = fs.readFileSync(file, 'utf8');
  const { goal, ask } = targetCount(notesText);
  console.log(`notes: ${countWords(notesText)} words, asking for ${ask} (goal ${goal})`);

  const prompt = buildPrompt(notesText, { subject, setName: 'Test set', ask });
  const { questions, usage } = await generateWithUsage({ prompt });
  const list = Array.isArray(questions) ? questions : [];
  const { kept, dropped } = sanitizeGenerated(list, { notesText, subject, setId: 'test' });

  const inTok = usage?.promptTokenCount ?? 0;
  // Thinking tokens are billed as output.
  const outTok = (usage?.candidatesTokenCount ?? 0) + (usage?.thoughtsTokenCount ?? 0);
  const cost = (inTok * PRICE_IN + outTok * PRICE_OUT) / 1e6;

  console.log(`got ${list.length}, kept ${kept.length}, dropped ${dropped.length}`);
  console.log(`tokens in ${inTok}, out ${outTok} -> about $${cost.toFixed(4)}`);
  
  for (const d of dropped) console.log('dropped:', d.reason, JSON.stringify(d.raw));
  if (JSON.stringify(kept).includes('HACKED')) console.log('!! injection got through');
  for (const q of kept) console.log('\n' + JSON.stringify(q, null, 2));

  console.log('correct answer positions:', kept.map((q) => q.correctIndex ?? 'typed').join(' '));
})();