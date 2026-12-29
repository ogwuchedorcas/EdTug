// Rules for playing the host's own notes online ("private" rooms).
// Tests the real database.rules.json. Start the emulator first:
//   firebase emulators:start --only auth,database
// Then, from tools/rtdb_lab:  node notes_rules.js
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'database.rules.json'), 'utf8');
const NOW = { '.sv': 'timestamp' };
const CODE = 'K7P2QX';
let env, alice, bob, eve;
let passed = 0, failed = 0;

const meta = (changes = {}) => ({
  source: 'private', keySet: CODE, name: 'Plants 🌱 notes', subject: 'other', count: 2,
  duration: 30000, host: 'alice', createdAt: NOW, ...changes,
});
const seat = (uid, avatar) => ({ uid, name: uid, avatar });
const mcq = (changes = {}) => ({
  text: 'What do plants need?', type: 'mcq', options: ['Light', 'Sand', 'Salt', 'Ice'], correct: 0, ...changes,
});
const typed = (changes = {}) => ({
  text: 'How many legs?', type: 'typed', inputMode: 'number', answers: ['0.5', '1/2'], ...changes,
});
const copy = (questions, code = CODE) => {
  const update = {};
  for (const [id, q] of Object.entries(questions)) {
    update[`rooms/${code}/questions/${id}`] = q;
    update[`keys/${code}/${id}`] = q.type === 'typed'
      ? { accepted: { '0%2E5': true, '1%2F2': true } } : { choice: q.correct ?? 0 };
  }
  return update;
};
const without = (o, k) => { const c = { ...o }; delete c[k]; return c; };
const val = async (p) => {
  let v;
  await env.withSecurityRulesDisabled(async (ctx) => { v = (await ctx.database().ref(p).get()).val(); });
  return v;
};

// stage: 'empty' | 'seated' | 'copied' | 'joined' | 'playing' | 'over'
async function seed(stage) {
  await env.clearDatabase();
  if (stage === 'empty') return;
  await alice.ref(`rooms/${CODE}/meta`).set(meta());
  await alice.ref(`rooms/${CODE}/seats/p1`).set(seat('alice', 'fox'));
  if (stage === 'seated') return;
  await alice.ref().update(copy({ n_001: mcq(), n_002: typed() }));
  if (stage === 'copied') return;
  await bob.ref(`rooms/${CODE}/seats/p2`).set(seat('bob', 'owl'));
  if (stage === 'joined') return;
  for (const [db, uid] of [[alice, 'alice'], [bob, 'bob']]) {
    await db.ref(`rooms/${CODE}/presence/${uid}`).set(true);
    await db.ref(`decks/${CODE}/rnd1/${uid}`).update({ 1: 'n_001', 2: 'n_002' });
    await db.ref(`rooms/${CODE}/rounds/rnd1/ready/${uid}`).set(true);
  }
  await alice.ref(`rooms/${CODE}`).update({ 'rounds/rnd1/startAt': NOW, currentRound: 'rnd1' });
  if (stage === 'playing') return;
  await env.withSecurityRulesDisabled((ctx) =>
    ctx.database().ref(`rooms/${CODE}/rounds/rnd1/startAt`).set(Date.now() - 60000));
  await bob.ref(`rooms/${CODE}/presence/bob`).set(NOW);
}
async function test(name, stage, action) {
  try {
    await seed(stage);
    await action();
    passed++;
    console.log('  PASS', name);
  } catch (e) {
    failed++;
    console.log('  FAIL', name, '->', String(e.message).split('\n')[0]);
  }
}
const yes = (name, stage, act) => test(`yes  ${name}`, stage, () => assertSucceeds(act()));
const no = (name, stage, act) => test(`no   ${name}`, stage, () => assertFails(act()));
const wipe = (places) => Object.fromEntries(places.map((p) => [`${p}/${CODE}`, null]));
const ALL = ['rooms', 'decks', 'answers', 'keys'];

async function main() {
  env = await initializeTestEnvironment({
    projectId: 'demo-edtug-notes', database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  [alice, bob, eve] = ['alice', 'bob', 'eve'].map((u) => env.authenticatedContext(u).database());
  const setMeta = (m) => () => alice.ref(`rooms/${CODE}/meta`).set(m);

  console.log('The room');
  await yes('a room for notes', 'empty', setMeta(meta()));
  for (const k of ['name', 'subject', 'count']) await no(`without its ${k}`, 'empty', setMeta(without(meta(), k)));
  await yes('a 60-letter name', 'empty', setMeta(meta({ name: 'a'.repeat(60) })));
  await no('a 61-letter name', 'empty', setMeta(meta({ name: 'a'.repeat(61) })));
  await yes('60 questions', 'empty', setMeta(meta({ count: 60 })));
  await no('61 questions', 'empty', setMeta(meta({ count: 61 })));
  await no('0 questions', 'empty', setMeta(meta({ count: 0 })));
  await no('an odd subject', 'empty', setMeta(meta({ subject: '../x' })));
  const builtin = { source: 'builtin', topic: 'math_add', version: '1', keySet: 'builtin_math_add_1', duration: 30000, host: 'alice', createdAt: NOW };
  await yes('a built-in room, as before', 'empty', setMeta(builtin));
  await no('a built-in room with a notes name', 'empty', setMeta({ ...builtin, name: 'x' }));

  console.log('Copying the questions');
  const put = (q, db = alice) => () => db.ref().update(copy({ n_001: q }));
  await yes('the host copies both kinds', 'seated', () => alice.ref().update(copy({ n_001: mcq(), n_002: typed() })));
  await no('somebody else copies them', 'seated', put(mcq(), bob));
  await no('multiple choice without its answer', 'seated', put(without(mcq(), 'correct')));
  await no('an answer that is not an option', 'seated', put(mcq({ correct: 4 })));
  await no('an answer between two options', 'seated', put(mcq({ correct: 1.5 })));
  await yes('the last option is the answer', 'seated', put(mcq({ correct: 3 })));
  await no('three options', 'seated', put(mcq({ options: ['a', 'b', 'c'] })));
  await no('multiple choice with typed answers', 'seated', put(mcq({ answers: ['x'] })));
  await no('typed without answers', 'seated', put(without(typed(), 'answers')));
  await no('typed with a chosen option', 'seated', put(typed({ correct: 0 })));
  await yes('typed with 10 answers', 'seated', put(typed({ answers: Array(10).fill('7') })));
  await no('typed with 11 answers', 'seated', put(typed({ answers: Array(11).fill('7') })));
  await no('evidence from the notes is not let in', 'seated', put(mcq({ evidence: 'a passage' })));
  await yes('a question of 120 letters', 'seated', put(mcq({ text: 'a'.repeat(120) })));
  await no('a question of 121 letters', 'seated', put(mcq({ text: 'a'.repeat(121) })));
  await no('changing a copied question', 'copied', put(mcq({ text: 'Changed?' })));
  await no('adding questions during the match', 'playing', () => alice.ref().update(copy({ n_009: mcq() })));

  console.log('Reading');
  await yes('the friend reads the questions', 'copied', () => bob.ref(`rooms/${CODE}/questions`).get());
  await no('without signing in', 'copied', () => env.unauthenticatedContext().database().ref(`rooms/${CODE}/questions`).get());
  await no('the answer sheet itself', 'copied', () => bob.ref(`keys/${CODE}`).get());

  console.log('Playing');
  const answer = (db, uid, turn, pick) => db.ref(`answers/${CODE}/rnd1/${uid}`).update({ lastAt: NOW, [`picks/${turn}`]: pick });
  const claim = (db, uid, turn) => db.ref(`rooms/${CODE}/points/rnd1/${uid}/${turn}`).set(true);
  await yes('a question from the room goes in a deck', 'joined', () => bob.ref(`decks/${CODE}/rnd1/bob/1`).set('n_001'));
  await no('a question that is not in the room', 'joined', () => bob.ref(`decks/${CODE}/rnd1/bob/1`).set('n_099'));
  await yes('right choice: point', 'playing', async () => { await answer(bob, 'bob', 1, 0); await claim(bob, 'bob', 1); });
  await no('wrong choice: no point', 'playing', async () => { await assertSucceeds(answer(bob, 'bob', 1, 2)); await claim(bob, 'bob', 1); });
  await yes('right number: point', 'playing', async () => { await answer(bob, 'bob', 2, '1%2F2'); await claim(bob, 'bob', 2); });
  await no('wrong number: no point', 'playing', async () => { await assertSucceeds(answer(bob, 'bob', 2, '3')); await claim(bob, 'bob', 2); });

  console.log('Cleaning up');
  await yes('the host closes the room: all of it goes', 'joined', () => alice.ref().update(wipe(ALL)));
  await test('and nothing is left', 'joined', async () => {
    await alice.ref().update(wipe(ALL));
    for (const p of ALL) if (await val(`${p}/${CODE}`)) throw new Error(`${p} left behind`);
  });
  await no('deleting only the answer sheet', 'copied', () => alice.ref(`keys/${CODE}`).remove());
  await no('a stranger deletes the room', 'copied', () => eve.ref().update(wipe(ALL)));
  await no('deleting it during the match', 'playing', () => alice.ref().update(wipe(ALL)));
  await yes('the last player deletes it after the match', 'over', () => alice.ref().update(wipe(ALL)));
  await test('no   built-in answer sheets can never be deleted', 'empty', async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.database().ref('keys/builtin_math_add_1/q1').set({ choice: 1 }));
    await alice.ref(`rooms/${CODE}/meta`).set(builtin);
    await alice.ref(`rooms/${CODE}/seats/p1`).set(seat('alice', 'fox'));
    await assertFails(alice.ref('keys/builtin_math_add_1').remove());
    await assertFails(alice.ref().update({ ...wipe(['rooms']), 'keys/builtin_math_add_1': null }));
    await assertSucceeds(alice.ref().update(wipe(['rooms', 'decks', 'answers'])));
  });

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
main().catch((e) => { console.error('FAILED:', e.message); process.exit(1); });
