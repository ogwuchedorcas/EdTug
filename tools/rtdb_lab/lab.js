// Experiments for the Realtime Database rules, run against the LOCAL emulator.
// Start it first:  firebase emulators:start --only auth,functions,firestore,database
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, 'lab.rules.json'), 'utf8');

// This little object is what ServerValue.TIMESTAMP is: "use the server's clock".
const SERVER_TIME = { '.sv': 'timestamp' };

let testEnv;
let alice; // the database "as Alice"
let passed = 0;
let failed = 0;

// Fresh data before EVERY test, so tests cannot affect each other.
async function seed() {
  await testEnv.clearDatabase();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.database();
    await db.ref('rooms/r1').set({ title: 'Room one', hidden: 'shh' });
    await db.ref('keys/r1').set({ q7: 2 });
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
    projectId: 'demo-edtug-lab', // "demo-" can never touch a real project
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  alice = testEnv.authenticatedContext('alice').database();

  console.log('1. Write-once');
  await test('a first write succeeds', () =>
    assertSucceeds(alice.ref('once/a').set('first')));
  await test('a second write to the same place is refused', async () => {
    await assertSucceeds(alice.ref('once/a').set('first'));
    await assertFails(alice.ref('once/a').set('second'));
  });
  await test('deleting it is refused', async () => {
    await assertSucceeds(alice.ref('once/a').set('first'));
    await assertFails(alice.ref('once/a').remove());
  });

  console.log('\n2. Clock');
  await test('a server timestamp is accepted as startAt', () =>
    assertSucceeds(alice.ref('clock/startAt').set(SERVER_TIME)));
  await test('a made-up time is refused', () =>
    assertFails(alice.ref('clock/startAt').set(12345)));

  console.log('\n3. Cascade and sealed branch');
  await test('reading a room works', () =>
    assertSucceeds(alice.ref('rooms/r1').get()));
  await test('a child marked unreadable is STILL readable (parent grant wins)', () =>
    assertSucceeds(alice.ref('rooms/r1/hidden').get()));
  await test('the separate keys branch stays sealed', () =>
    assertFails(alice.ref('keys/r1').get()));

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});