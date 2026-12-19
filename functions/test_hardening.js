// Free, repeatable checks. Run: node functions/test_hardening.js
const { findRepeatedEdge } = require('./lib/check_repetition');
const { sanitizeGenerated } = require('./lib/sanitize_generated');

let failed = 0;
function check(name, ok) {
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}`);
  if (!ok) failed++;
}
const qs = (texts) => texts.map((question) => ({ question }));

// --- repetition check -------------------------------------------------
const hey = qs(['Hey! Where is it?', 'Hey! What is X?', 'Hey! Who wrote it?',
                'Hey! When did it end?', 'Hey! Why is it so?', 'Hey! How does it work?']);
check('all start with "Hey!" is flagged', findRepeatedEdge(hey)?.edge === 'first');

const varied = qs(['Where does it happen?', 'Which gas is released?', 'Who named it?',
                   'How many steps are there?', 'Why is it needed?', 'When did it start?']);
check('varied openers pass', findRepeatedEdge(varied) === null);

const allWhat = qs(['What is A?', 'What is B?', 'What is C?', 'What is D?', 'What is E?', 'What is F?']);
check('all start with "What" passes (common word)', findRepeatedEdge(allWhat) === null);

const thanks = qs(['Where is it? Thanks', 'What is X? Thanks', 'Who is Y? Thanks',
                   'When was it? Thanks', 'Why is it so? Thanks', 'How does it work? Thanks']);
check('all end with "Thanks" is flagged', findRepeatedEdge(thanks)?.edge === 'last');

check('fewer than 5 questions are not judged', findRepeatedEdge(hey.slice(0, 4)) === null);

const some = qs(['Hey! Where is it?', 'Hey! What is X?', 'Hey! Who wrote it?', 'Hey! When did it end?',
                 'Why is it so?', 'How does it work?']);
check('4 of 6 (67%) is below the threshold and passes', findRepeatedEdge(some) === null);

// --- new length limits ------------------------------------------------
const notes = 'Photosynthesis happens in the chloroplasts of plant cells. ' +
  'Plants take in carbon dioxide and release oxygen.';
const evidence = 'Photosynthesis happens in the chloroplasts of plant cells';
const make = (question, firstOption) => ({
  type: 'mcq', question,
  options: [firstOption, 'Nucleus', 'Ribosomes', 'Vacuole'], correctIndex: 0, evidence,
});
const run = (raw) => sanitizeGenerated([raw], { notesText: notes, subject: 'science', setId: 's' });

const q120 = 'Where does photosynthesis happen?'.padEnd(120, '?');
const q121 = 'Where does photosynthesis happen?'.padEnd(121, '?');
check('question of exactly 120 chars is kept', run(make(q120, 'Chloroplasts')).kept.length === 1);
check('question of 121 chars is dropped', run(make(q121, 'Chloroplasts')).dropped.length === 1);
check('option of exactly 40 chars is kept', run(make('Where?', 'C'.repeat(40))).kept.length === 1);
check('option of 41 chars is dropped', run(make('Where?', 'C'.repeat(41))).dropped.length === 1);

console.log(failed === 0 ? '\nAll good.' : `\n${failed} check(s) FAILED.`);
process.exit(failed === 0 ? 0 : 1);