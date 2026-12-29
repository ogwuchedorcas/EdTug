// Rules for "Tug again": a second round in the same room, and the "left" note.
// Tests the real database.rules.json. Start the emulator first:
//   firebase emulators:start --only auth,database
// Then, from tools/rtdb_lab:  node replay_rules.js
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'database.rules.json'), 'utf8');
const NOW = { '.sv': 'timestamp' };
const CODE = 'K7P2QX';
const NEXT = 'again2'; // what the app calls the second round
let env, db;
let passed = 0, failed = 0;

const room = (p = '') => `rooms/${CODE}${p}`;
const deck = (u, rid) => db[u].ref(`decks/${CODE}/${rid}/${u}`).update({ 1: 'q1', 2: 'q2' });
const ready = (u, rid) => db[u].ref(room(`/rounds/${rid}/ready/${u}`)).set(true);
const start = (u, rid) => db[u].ref(room()).update({ [`rounds/${rid}/startAt`]: NOW, currentRound: rid });
const answer = (u, rid, turn, pick) => db[u].ref(`answers/${CODE}/${rid}/${u}`).update({ lastAt: NOW, [`picks/${turn}`]: pick });
const claim = (u, rid, turn) => db[u].ref(room(`/points/${rid}/${u}/${turn}`)).set(true);
const admin = (act) => env.withSecurityRulesDisabled((ctx) => act(ctx.database()));

// stage: 'lobby' | 'playing' | 'over' (round 1 has run its 30 seconds)
async function seed(stage) {
  await env.clearDatabase();
  await admin((d) => d.ref('keys/builtin_t_1').set({ q1: { choice: 1 }, q2: { choice: 2 } }));
  await db.alice.ref(room('/meta')).set({ source: 'builtin', topic: 't', version: '1', keySet: 'builtin_t_1', duration: 30000, host: 'alice', createdAt: NOW });
  await db.alice.ref(room('/seats/p1')).set({ uid: 'alice', name: 'Alice', avatar: 'fox' });
  await db.bob.ref(room('/seats/p2')).set({ uid: 'bob', name: 'Bob', avatar: 'owl' });
  for (const u of ['alice', 'bob']) {
    await db[u].ref(room(`/presence/${u}`)).set(true);
    await deck(u, 'rnd1');
    await ready(u, 'rnd1');
  }
  if (stage === 'lobby') return;
  await start('alice', 'rnd1');
  if (stage === 'over') await admin((d) => d.ref(room('/rounds/rnd1/startAt')).set(Date.now() - 35000));
}
const both = async () => { for (const u of ['alice', 'bob']) { await deck(u, NEXT); await ready(u, NEXT); } };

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
const yes = (name, stage, before, act) => test(`yes  ${name}`, stage, async () => { await before?.(); await assertSucceeds(act()); });
const no = (name, stage, before, act) => test(`no   ${name}`, stage, async () => { await before?.(); await assertFails(act()); });

async function main() {
  env = await initializeTestEnvironment({
    projectId: 'demo-edtug-replay', database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  db = Object.fromEntries(['alice', 'bob', 'eve'].map((u) => [u, env.authenticatedContext(u).database()]));

  console.log('Asking to tug again');
  for (const u of ['alice', 'bob']) {
    await yes(`${u} asks first`, 'over', null, async () => { await deck(u, NEXT); await ready(u, NEXT); });
  }
  await no('a stranger asks', 'over', null, () => deck('eve', NEXT));
  await no('asking for somebody else', 'over', () => deck('bob', NEXT), () => db.alice.ref(room(`/rounds/${NEXT}/ready/bob`)).set(true));

  console.log('Starting');
  await yes('both asked', 'over', both, () => start('alice', NEXT));
  await no('only the host asked', 'over', async () => { await deck('alice', NEXT); await ready('alice', NEXT); }, () => start('alice', NEXT));
  await no('only the guest asked', 'over', async () => { await deck('bob', NEXT); await ready('bob', NEXT); }, () => start('alice', NEXT));
  await no('the guest sends the start', 'over', both, () => start('bob', NEXT));
  await no('while round 1 is still running', 'playing', both, () => start('alice', NEXT));
  await yes('right after a whistle', 'playing', async () => {
    await admin((d) => d.ref(room('/rounds/rnd1/endedAt')).set(Date.now()));
    await both();
  }, () => start('alice', NEXT));

  console.log('Round 2');
  const second = async () => { await both(); await start('alice', NEXT); };
  await yes('a right answer earns a point', 'over', second, async () => { await answer('bob', NEXT, 1, 1); await claim('bob', NEXT, 1); });
  await no('a wrong answer does not', 'over', async () => { await second(); await answer('bob', NEXT, 1, 3); }, () => claim('bob', NEXT, 1));
  await no('points for round 1 any more', 'over', second, () => claim('bob', 'rnd1', 1));
  await test('yes  a third round follows', 'over', async () => {
    await second();
    await admin((d) => d.ref(room(`/rounds/${NEXT}/startAt`)).set(Date.now() - 35000));
    for (const u of ['alice', 'bob']) { await deck(u, 'again3'); await ready(u, 'again3'); }
    await assertSucceeds(start('alice', 'again3'));
  });

  console.log('Leaving');
  const left = (by, who) => () => db[by].ref(room(`/left/${who}`)).set(true);
  await yes('the guest says "I left"', 'over', null, left('bob', 'bob'));
  await yes('the host says "I left"', 'over', null, left('alice', 'alice'));
  await no('saying it for the other player', 'over', null, left('alice', 'bob'));
  await no('a stranger says it', 'over', null, left('eve', 'eve'));
  await no('before the first round', 'lobby', null, left('bob', 'bob'));
  await no('anything but true', 'over', null, () => db.bob.ref(room('/left/bob')).set('hello'));
  await yes('the last one out still deletes the room', 'over', async () => {
    await left('bob', 'bob')();
    await db.bob.ref(room('/presence/bob')).set(NOW);
  }, () => db.alice.ref().update({ [`rooms/${CODE}`]: null, [`decks/${CODE}`]: null, [`answers/${CODE}`]: null }));

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
main().catch((e) => { console.error('FAILED:', e.message); process.exit(1); });
