const { encodeAnswer, buildKey } = require('./keys');

const cases = [
  ['17', '17'],
  ['0.5', '0%2E5'],
  ['1/2', '1%2F2'],
  ['3,5', '3%2C5'],
  ['50%', '50%25'],
  ['-3', '-3'],
  ['  Cat ', 'cat'],
  ['A   B', 'a b'],
];
const refused = ['', '   ', 'é', 'a'.repeat(61)];

let bad = 0;
for (const [input, want] of cases) {
  const got = encodeAnswer(input).encoded;
  if (got !== want) { console.log('FAIL', JSON.stringify(input), 'gave', got, 'wanted', want); bad++; }
}
for (const input of refused) {
  if (!encodeAnswer(input).problem) { console.log('FAIL should be refused:', JSON.stringify(input)); bad++; }
}
const mcq = buildKey({ id: 'x', options: ['a', 'b', 'c', 'd'], correctIndex: 2 });
if (JSON.stringify(mcq.key) !== '{"choice":2}') { console.log('FAIL mcq key'); bad++; }
const typed = buildKey({ id: 'y', type: 'typed', inputMode: 'number', answers: ['17', '17.0'] });
if (JSON.stringify(typed.key) !== '{"accepted":{"17":true,"17%2E0":true}}') { console.log('FAIL typed key'); bad++; }

console.log(bad === 0 ? 'keys.js: all good' : `${bad} problem(s)`);
process.exit(bad === 0 ? 0 : 1);