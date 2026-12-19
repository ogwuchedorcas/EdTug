// Batch 2: grading through a chained lookup, private picks, minimum gap.
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, 'lab2.rules.json'), 'utf8');
const SERVER_TIME = { '.sv': 'timestamp' };
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let testEnv;
let alice, bob;
let passed = 0;
let failed = 0;

// Turn 1 of Alice's deck is question q7 (key 2); turn 2 is q8 (key 0).
async function seed() {
  await testEnv.clearDatabase();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.database();
    await db.ref('keys/r1').set({ q7: 2, q8: 0 });
    await db.ref('decks/r1/alice').set({ 1: 'q7', 2: 'q8' });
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

async function main() {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-lab',
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  alice = testEnv.authenticatedContext('alice').database();
  bob = testEnv.authenticatedContext('bob').database();

  console.log('3. Grading through a chained lookup');
  await test('a correct pick earns a point card', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(2));
    await assertSucceeds(alice.ref('points/r1/alice/1').set(true));
  });
  await test('a wrong pick is accepted but earns no point card', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(1));
    await assertFails(alice.ref('points/r1/alice/1').set(true));
  });
  await test('a point card with NO pick is refused', () =>
    assertFails(alice.ref('points/r1/alice/1').set(true)));
  await test('a second pick for the same turn is refused', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(1));
    await assertFails(alice.ref('picks/r1/alice/1').set(2));
  });
  await test('Bob cannot write a point card for Alice', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(2));
    await assertFails(bob.ref('points/r1/alice/1').set(true));
  });
  await test('Alice can read her own pick', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(2));
    await assertSucceeds(alice.ref('picks/r1/alice/1').get());
  });
  await test("Bob cannot read Alice's pick", async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(2));
    await assertFails(bob.ref('picks/r1/alice/1').get());
  });
  await test('point cards are public', async () => {
    await assertSucceeds(alice.ref('picks/r1/alice/1').set(2));
    await assertSucceeds(alice.ref('points/r1/alice/1').set(true));
    await assertSucceeds(bob.ref('points/r1').get());
  });

  console.log('\n4. Minimum gap between answers');
  const answer = (turn, option) =>
    alice.ref('play/r1/alice').update({ lastAt: SERVER_TIME, [`answers/${turn}`]: option });

  await test('a first answer (pick + lastAt together) succeeds', () =>
    assertSucceeds(answer(1, 2)));
  await test('a second answer right away is refused', async () => {
    await assertSucceeds(answer(1, 2));
    await assertFails(answer(2, 1));
  });
  await test('a second answer after the gap succeeds', async () => {
    await assertSucceeds(answer(1, 2));
    await wait(1200);
    await assertSucceeds(answer(2, 1));
  });
  await test('an answer that does not update lastAt is refused', () =>
    assertFails(alice.ref('play/r1/alice/answers/1').set(2)));
  await test('a made-up lastAt is refused', () =>
    assertFails(alice.ref('play/r1/alice').update({ lastAt: 12345, 'answers/1': 2 })));

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});