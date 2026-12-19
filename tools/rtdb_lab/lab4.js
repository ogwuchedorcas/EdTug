// Batch 4a: one key drawer, typed answers, back-to-back writes, room notices.
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, 'lab4.rules.json'), 'utf8');

let testEnv;
let alice, bob;
let passed = 0;
let failed = 0;

async function seed() {
  await testEnv.clearDatabase();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.database();
    // r1: a room on a built-in topic. r2: a room playing the host's private set.
    await db.ref('rooms/r1').set({
      meta: { source: 'builtin', topic: 'math', version: '3', keySet: 'builtin_math_3' },
      seats: { p1: { uid: 'alice' }, p2: { uid: 'bob' } },
    });
    await db.ref('rooms/r2').set({
      meta: { source: 'private', keySet: 'r2' },
      seats: { p1: { uid: 'alice' }, p2: { uid: 'bob' } },
    });
    await db.ref('keys/builtin_math_3').set({
      q7: { choice: 2 },
      t1: { accepted: { '0%2E5': true, '1%2F2': true } },
    });
    await db.ref('keys/r2').set({ x1: { choice: 1 } });
    // Alice's decks for round 1: turn 1 -> q7, turn 2 -> t1 (and x1 in r2).
    await db.ref('decks/r1/1/alice').set({ 1: 'q7', 2: 't1' });
    await db.ref('decks/r2/1/alice').set({ 1: 'x1' });
  });
}

async function test(name, action) {
  await seed();
  try {
    await action();
    console.log('  PASS', name);
    passed++;
  } catch (e) {
    console.log('  FAIL', name, '->', String(e.message).split('\n')[0]);
    failed++;
  }
}

// Alice picks, then claims the point card for that turn.
const pick = (room, turn, value) =>
  alice.ref(`answers/${room}/1/alice/${turn}`).set(value);
const claim = (room, turn) =>
  alice.ref(`points/${room}/1/alice/${turn}`).set(true);

async function main() {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-lab',
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  alice = testEnv.authenticatedContext('alice').database();
  bob = testEnv.authenticatedContext('bob').database();

  console.log('5. Grading with one key drawer and typed answers');
  await test('built-in multiple choice: correct pick earns a point card', async () => {
    await assertSucceeds(pick('r1', 1, 2));
    await assertSucceeds(claim('r1', 1));
  });
  await test('built-in multiple choice: wrong pick earns nothing', async () => {
    await assertSucceeds(pick('r1', 1, 1));
    await assertFails(claim('r1', 1));
  });
  await test('typed: first accepted spelling earns a point card', async () => {
    await assertSucceeds(pick('r1', 2, '0%2E5'));
    await assertSucceeds(claim('r1', 2));
  });
  await test('typed: second accepted spelling earns a point card', async () => {
    await assertSucceeds(pick('r1', 2, '1%2F2'));
    await assertSucceeds(claim('r1', 2));
  });
  await test('typed: wrong answer earns nothing', async () => {
    await assertSucceeds(pick('r1', 2, '0%2E7'));
    await assertFails(claim('r1', 2));
  });
  await test('typed: a raw dot in a pick is refused', () =>
    assertFails(pick('r1', 2, '0.5')));
  await test('typed: a slash in a pick is refused', () =>
    assertFails(pick('r1', 2, 'a/b')));
  await test('private set room: correct pick earns a point card', async () => {
    await assertSucceeds(pick('r2', 1, 1));
    await assertSucceeds(claim('r2', 1));
  });

  console.log('\n6. Back-to-back writes');
  await test('pick and claim sent without waiting both succeed', async () => {
    const p = pick('r1', 1, 2);
    const c = claim('r1', 1);
    await assertSucceeds(Promise.all([p, c]));
  });
  await test('pick and claim in ONE update are refused', () =>
    assertFails(
      alice.ref().update({
        'answers/r1/1/alice/1': 2,
        'points/r1/1/alice/1': true,
      }),
    ));

  console.log('\n7. Room notices and key-writing rights');
  const builtin = { source: 'builtin', topic: 'math', version: '3' };
  await test('built-in room with the right keySet is accepted', () =>
    assertSucceeds(
      alice.ref('rooms/r3/meta').set({ ...builtin, keySet: 'builtin_math_3' }),
    ));
  await test('built-in room pointing at another keySet is refused', () =>
    assertFails(alice.ref('rooms/r3/meta').set({ ...builtin, keySet: 'r3' })));
  await test('private room using its own code as keySet is accepted', () =>
    assertSucceeds(
      alice.ref('rooms/r4/meta').set({ source: 'private', keySet: 'r4' }),
    ));
  await test("private room pointing at someone else's keySet is refused", () =>
    assertFails(
      alice.ref('rooms/r4/meta').set({ source: 'private', keySet: 'r2' }),
    ));
  await test('the host can write a key for their own room', () =>
    assertSucceeds(alice.ref('keys/r2/x2').set({ choice: 0 })));
  await test('a stranger cannot write a key into that room', () =>
    assertFails(bob.ref('keys/r2/x3').set({ choice: 0 })));
  await test('nobody can write into a built-in compartment', () =>
    assertFails(alice.ref('keys/builtin_math_3/q9').set({ choice: 0 })));

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});