const { sanitizeGenerated } = require('./lib/sanitize_generated');

const notes = 'Photosynthesis happens in the chloroplasts of plant cells. ' +
  'Plants take in carbon dioxide and release oxygen.';

const raw = [
  { type: 'mcq', question: 'Where does photosynthesis happen?',
    options: ['Chloroplasts', 'Nucleus', 'Ribosomes', 'Vacuole'], correctIndex: 0,
    evidence: 'Photosynthesis happens in the chloroplasts of plant cells' },      // good
  { type: 'mcq', question: 'What do plants release?',
    options: ['Oxygen', 'Helium', 'Neon'], correctIndex: 0,
    evidence: 'Plants take in carbon dioxide and release oxygen' },               // 3 options
  { type: 'mcq', question: 'What is the powerhouse of the cell?',
    options: ['Mitochondria', 'Nucleus', 'Ribosome', 'Vacuole'], correctIndex: 0,
    evidence: 'The mitochondria is the powerhouse of the cell' },                 // invented evidence
  { type: 'typed', inputMode: 'number', question: 'How many gases are named here?',
    answers: ['two'], evidence: 'Plants take in carbon dioxide and release oxygen' }, // not a number
  { type: 'mcq', question: 'Where does photosynthesis happen?',
    options: ['Chloroplasts', 'Nucleus', 'Ribosomes', 'Vacuole'], correctIndex: 0,
    evidence: 'Photosynthesis happens in the chloroplasts of plant cells' },      // duplicate
];

const { kept, dropped } = sanitizeGenerated(raw, {
  notesText: notes, subject: 'science', setId: 'user_demo',
});
console.log('kept:', kept.length);
console.log('dropped:', dropped);