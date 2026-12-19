// Lab 5: can onDisconnect write a server lost-time under the REAL rules?
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database
// Run from tools\rtdb_lab:  node lab5.js   (takes about 50 seconds)
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'database.rules.json'), 'utf8');
const CODE = 'K7P2QX';
const RID = 'rnd1a';
const SERVER_TIME = { '.sv': 'timestamp' };
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let testEnv;
let passed = 0;
let failed = 0;

// A started round; Bob's presence is whatever we pass (true, or an old lost-time).
async function fresh(bobPresence = true) {
  await testEnv.clearDatabase();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await ctx.database().ref(`rooms/${CODE}`).set({
      meta: {
        source: 'builtin', topic: 'math', version: '3', keySet: 'builtin_math_3',
        duration: 120000, host: 'alice', createdAt: Date.now(),
      },
      seats: {
        p1: { uid: 'alice', name: 'Alice', avatar: 'fox' },
        p2: { uid: 'bob', name: 'Bob', avatar: 'owl' },
      },
      presence: { alice: true, bob: bobPresence },
      rounds: { [RID]: { startAt: Date.now() - 1000 } },
    });
  });
}

async function readBob() {
  let value;
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    value = (await ctx.database().ref(`rooms/${CODE}/presence/bob`).get()).val();
  });
  return value;
}

const whistle = (db) =>
  db.ref(`rooms/${CODE}/rounds/${RID}/endedAt`).set(SERVER_TIME);

async function run(name, action) {
  try {
    await action();
    console.log('  PASS', name);
    passed++;
  } catch (e) {
    console.log('  FAIL', name, '->', String(e.message).split('\n')[0]);
    failed++;
  }
}

// Bob connects, says he is online, registers the note, then drops.
async function bobDrops() {
  const b2 = testEnv.authenticatedContext('bob').database(); // a fresh connection
  await assertSucceeds(b2.ref(`rooms/${CODE}/presence/bob`).set(true));
  await assertSucceeds(b2.ref(`rooms/${CODE}/presence/bob`).onDisconnect().set(SERVER_TIME));
  b2.goOffline();
  await wait(1500);
}

async function main() {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-lab',
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  const alice = testEnv.authenticatedContext('alice').database();

  console.log('1. The server stamps the lost-time');
  await run('registering the note is accepted and a sensible number appears', async () => {
    await fresh();
    await bobDrops();
    const lost = await readBob();
    if (typeof lost !== 'number') throw new Error(`presence should be a number, got ${lost}`);
    const ageMs = Date.now() - lost;
    console.log(`     lost-time is ${ageMs} ms old`);
    if (ageMs < 0 || ageMs > 10000) throw new Error('the number is not close to now');
  });

  console.log('\n2. Coming back cancels the lost-time');
  await run('after reconnecting (presence true) the whistle is refused', async () => {
    await fresh(Date.now() - 50000); // Bob's lost-time is already 50 s old
    const b3 = testEnv.authenticatedContext('bob').database();
    await assertSucceeds(b3.ref(`rooms/${CODE}/presence/bob`).set(true));
    if ((await readBob()) !== true) throw new Error('presence should be true again');
    await assertFails(whistle(alice));
  });

  console.log('\n3. The whistle with a real wait (about 50 s)');
  await run('too early is refused, after 46 s is accepted', async () => {
    await fresh();
    await bobDrops();
    const lost = await readBob();
    if (typeof lost !== 'number') throw new Error(`presence should be a number, got ${lost}`);
    await assertFails(whistle(alice)); // about 2 s after the drop
    await wait(Math.max(0, lost + 46000 - Date.now()));
    await assertSucceeds(whistle(alice));
  });

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the lab. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});