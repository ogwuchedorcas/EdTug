// Batch 4b: pause rules, resume arithmetic, onDisconnect.
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, 'lab4b.rules.json'), 'utf8');
const SERVER_TIME = { '.sv': 'timestamp' };
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let testEnv;
let alice, bob, carol;
let passed = 0;
let failed = 0;

// cfg.paused: seed a paused round that began cfg.pausedAgo ms ago.
// cfg.pauseUsed: Bob's one pause was already used earlier this round.
// cfg.bobOnline: Bob's presence is true (default false = offline).
async function seed(cfg = {}) {
  const T = Date.now();
  const endAt = T + 90000;
  const round = cfg.paused
    ? {
        startAt: T - 30000, endAt, status: 'paused',
        pausedAt: T - cfg.pausedAgo, pausedOf: 'bob', pausesUsed: { bob: true },
      }
    : {
        startAt: T - 30000, endAt, status: 'playing',
        ...(cfg.pauseUsed ? { pausesUsed: { bob: true } } : {}),
      };
  await testEnv.clearDatabase();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await ctx.database().ref('rooms/r1').set({
      seats: { p1: { uid: 'alice' }, p2: { uid: 'bob' } },
      presence: { alice: true, bob: !!cfg.bobOnline },
      rounds: { 1: round },
    });
  });
  return { endAt };
}

async function test(name, cfg, action) {
  const info = await seed(cfg);
  try {
    await action(info);
    console.log('  PASS', name);
    passed++;
  } catch (e) {
    console.log('  FAIL', name, '->', String(e.message).split('\n')[0]);
    failed++;
  }
}

const round = (db) => db.ref('rooms/r1/rounds/1');
const pause = (db) =>
  round(db).update({
    status: 'paused',
    pausedAt: SERVER_TIME,
    pausedOf: 'bob',
    'pausesUsed/bob': true,
  });
const resume = (db, endAt) =>
  round(db).update({ status: 'playing', endAt, pausedAt: null, pausedOf: null });

async function readPresence() {
  let value;
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    value = (await ctx.database().ref('rooms/r1/presence/alice').get()).val();
  });
  return value;
}

async function main() {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-lab',
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  alice = testEnv.authenticatedContext('alice').database();
  bob = testEnv.authenticatedContext('bob').database();
  carol = testEnv.authenticatedContext('carol').database();

  console.log('8. Pausing');
  await test('Alice can pause because Bob is offline', {}, () =>
    assertSucceeds(pause(alice)));
  await test('pausing while Bob is online is refused', { bobOnline: true }, () =>
    assertFails(pause(alice)));
  await test('a player cannot pause by naming themselves', {}, () =>
    assertFails(
      round(alice).update({
        status: 'paused', pausedAt: SERVER_TIME,
        pausedOf: 'alice', 'pausesUsed/alice': true,
      }),
    ));
  await test('a stranger cannot pause', {}, () => assertFails(pause(carol)));
  await test('a second pause for Bob in the same round is refused', { pauseUsed: true }, () =>
    assertFails(pause(alice)));
  await test('a made-up pausedAt is refused', {}, () =>
    assertFails(
      round(alice).update({
        status: 'paused', pausedAt: 12345,
        pausedOf: 'bob', 'pausesUsed/bob': true,
      }),
    ));
  await test('pausing without marking the pause as used is refused', {}, () =>
    assertFails(
      round(alice).update({ status: 'paused', pausedAt: SERVER_TIME, pausedOf: 'bob' }),
    ));

  console.log('\n9. Resuming');
  await test('resume with the right extension (+5 s) is accepted',
    { paused: true, pausedAgo: 5000 },
    ({ endAt }) => assertSucceeds(resume(alice, endAt + 5000)));
  await test('resume with far too much extra time (+30 s) is refused',
    { paused: true, pausedAgo: 5000 },
    ({ endAt }) => assertFails(resume(alice, endAt + 30000)));
  await test('resume without moving the end is refused',
    { paused: true, pausedAgo: 5000 },
    ({ endAt }) => assertFails(resume(alice, endAt)));
  await test('resume without writing an end time is refused',
    { paused: true, pausedAgo: 5000 },
    () => assertFails(round(alice).update({ status: 'playing', pausedAt: null, pausedOf: null })));
  await test('after a time-out, +60 s is accepted',
    { paused: true, pausedAgo: 90000 },
    ({ endAt }) => assertSucceeds(resume(alice, endAt + 60000)));
  await test('after a time-out, +90 s is refused',
    { paused: true, pausedAgo: 90000 },
    ({ endAt }) => assertFails(resume(alice, endAt + 90000)));
  await test('a stranger cannot resume',
    { paused: true, pausedAgo: 5000 },
    ({ endAt }) => assertFails(resume(carol, endAt + 5000)));
  await test('resume that leaves pausedAt in place is refused',
    { paused: true, pausedAgo: 5000 },
    ({ endAt }) =>
      assertFails(round(alice).update({ status: 'playing', endAt: endAt + 5000, pausedOf: null })));
  await test('"resuming" a round that is not paused is refused', {}, ({ endAt }) =>
    assertFails(resume(alice, endAt + 5000)));

  console.log('\n10. onDisconnect');
  await test('a player can register onDisconnect on their own presence', {}, () =>
    assertSucceeds(alice.ref('rooms/r1/presence/alice').onDisconnect().set(false)));
  await test("a player cannot register one on someone else's presence", {}, () =>
    assertFails(bob.ref('rooms/r1/presence/alice').onDisconnect().set(false)));
  await test('going offline flips presence to false', {}, async () => {
    const a2 = testEnv.authenticatedContext('alice').database(); // a fresh connection
    await assertSucceeds(a2.ref('rooms/r1/presence/alice').set(true));
    await assertSucceeds(a2.ref('rooms/r1/presence/alice').onDisconnect().set(false));
    if ((await readPresence()) !== true) throw new Error('presence should be true before');
    a2.goOffline();
    await wait(1500);
    const after = await readPresence();
    if (after !== false) throw new Error(`presence should be false after, got ${after}`);
  });

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});