// Tests firestore.rules against the LOCAL Firestore emulator. Costs nothing.
// Start the emulator first:  firebase emulators:start --only auth,functions,firestore
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8');

const q = (n) => ({ id: `set1_00${n}`, question: `Question ${n}?`, type: 'mcq' });
const SET = {
  name: 'Plants', subject: 'science', source: 'ai', topic: 'set1', contentVersion: 1,
  questionCount: 3, questions: [q(1), q(2), q(3)],
};

let testEnv;
let alice, bob, visitor; // each one is a Firestore "as this person"
let passed = 0;
let failed = 0;

// Fresh data before EVERY test, so tests cannot affect each other.
async function seed() {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await db.doc('users/alice/sets/set1').set(SET);
    await db.doc('users/alice/usage/2026-11').set({ sets: 1 });
    await db.doc('users/alice').set({ nickname: 'Alice', avatarId: 'fox', ageBracket: '12-16' });
  });
}

async function test(name, action) {
  await seed();
  try {
    await action();
    console.log('  PASS', name);
    passed++;
  } catch (e) {
    console.log('  FAIL', name, '->', e.message.split('\n')[0]);
    failed++;
  }
}

async function main() {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-rules', // "demo-" can never touch a real project
    firestore: { rules: RULES, host: '127.0.0.1', port: 8080 },
  });
  alice = testEnv.authenticatedContext('alice').firestore();
  bob = testEnv.authenticatedContext('bob').firestore();
  visitor = testEnv.unauthenticatedContext().firestore();

  console.log('Existing rules (regression)');
  await test('anyone can read content', () => assertSucceeds(visitor.doc('content/index').get()));
  await test('nobody can write content', () => assertFails(alice.doc('content/index').set({ x: 1 })));
  await test('nobody can write packs', () => assertFails(alice.doc('packs/p1').set({ x: 1 })));
  await test('owner can create a valid profile', () =>
    assertSucceeds(bob.doc('users/bob').set({ nickname: 'Bob', avatarId: 'owl', ageBracket: '17+' })));
  await test('invalid ageBracket is refused', () =>
    assertFails(bob.doc('users/bob').set({ nickname: 'Bob', avatarId: 'owl', ageBracket: '99' })));
  await test('an extra profile field is refused', () =>
    assertFails(bob.doc('users/bob').set({ nickname: 'Bob', ageBracket: '17+', isAdmin: true })));
  await test('a stranger cannot read a profile', () => assertFails(bob.doc('users/alice').get()));
  await test('profiles cannot be deleted', () => assertFails(alice.doc('users/alice').delete()));

  console.log('\nSets');
  await test('owner can read her set', () => assertSucceeds(alice.doc('users/alice/sets/set1').get()));
  await test('a stranger cannot read it', () => assertFails(bob.doc('users/alice/sets/set1').get()));
  await test('a signed-out visitor cannot read it', () => assertFails(visitor.doc('users/alice/sets/set1').get()));
  await test('owner cannot CREATE a set from the app', () =>
    assertFails(alice.doc('users/alice/sets/fake').set(SET)));
  await test('owner can rename a set', () =>
    assertSucceeds(alice.doc('users/alice/sets/set1').update({ name: 'Renamed' })));
  await test('owner can remove a question', () =>
    assertSucceeds(alice.doc('users/alice/sets/set1').update({ questions: [q(1), q(2)], questionCount: 2 })));
  await test('owner cannot ADD a question', () =>
    assertFails(alice.doc('users/alice/sets/set1').update({ questions: [q(1), q(2), q(3), q(4)], questionCount: 4 })));
  await test('questionCount must match the list', () =>
    assertFails(alice.doc('users/alice/sets/set1').update({ questionCount: 10 })));
  await test('other fields are locked (source)', () =>
    assertFails(alice.doc('users/alice/sets/set1').update({ source: 'curated' })));
  await test('an empty name is refused', () =>
    assertFails(alice.doc('users/alice/sets/set1').update({ name: '' })));
  await test('a stranger cannot edit it', () =>
    assertFails(bob.doc('users/alice/sets/set1').update({ name: 'Hacked' })));
  await test('owner can delete her set', () => assertSucceeds(alice.doc('users/alice/sets/set1').delete()));

  console.log('\nUsage counters');
  await test('owner can read her usage', () => assertSucceeds(alice.doc('users/alice/usage/2026-11').get()));
  await test('a stranger cannot read it', () => assertFails(bob.doc('users/alice/usage/2026-11').get()));
  await test('owner cannot reset her counter', () =>
    assertFails(alice.doc('users/alice/usage/2026-11').set({ sets: 0 })));
  await test('owner cannot delete her counter', () =>
    assertFails(alice.doc('users/alice/usage/2026-11').delete()));

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the Firestore emulator running on port 8080?\n', e);
  process.exit(1);
});