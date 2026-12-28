// Tests database.rules.json against the LOCAL Realtime Database emulator. Costs nothing.
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database
const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'database.rules.json'), 'utf8');

const CODE = 'K7P2QX'; // a valid room code
const NOW = { '.sv': 'timestamp' }; // "use the server's clock"
const metaPath = `rooms/${CODE}/meta`;
const p1 = `rooms/${CODE}/seats/p1`;
const p2 = `rooms/${CODE}/seats/p2`;

const OTHER = 'M3N4P5'; // a second valid room code
const keyPath = (id) => `keys/${CODE}/${id}`;
const qPath = (id) => `rooms/${CODE}/questions/${id}`;
const mcq = (o = {}) => ({ text: 'What is 2 + 2?', type: 'mcq', options: ['3', '4', '5', '6'], ...o });
const typed = (o = {}) => ({ text: 'What is 6 x 7?', type: 'typed', inputMode: 'number', ...o });

const RID = 'rnd1a';
const RID2 = 'rnd2b';
const DECK = { 1: 'q7', 2: 'q8', 3: 't1' };
const deckPath = (rid, uid, turn) => `decks/${CODE}/${rid}/${uid}/${turn}`;
const readyPath = (rid, uid) => `rooms/${CODE}/rounds/${rid}/ready/${uid}`;
// One update that starts a round and makes it the live one.
const startRound = (db, rid, o = {}) =>
db.ref(`rooms/${CODE}`).update({
    [`rounds/${rid}/startAt`]: NOW,
    currentRound: rid,
    ...o,
});
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
// One update that writes an answer AND stamps the time (both are required).
const answer = (db, uid, turn, value, o = {}) =>
  db.ref(`answers/${CODE}/${RID}/${uid}`).update({
    lastAt: NOW, [`picks/${turn}`]: value, ...o,
  });
const claim = (db, uid, turn, value = true) =>
  db.ref(`rooms/${CODE}/points/${RID}/${uid}/${turn}`).set(value);
const meta = (o = {}) => ({
  source: 'builtin', topic: 'math', version: '3', keySet: 'builtin_math_3',
  duration: 120000, host: 'alice', createdAt: NOW, ...o,
});
const metaPrivate = (code, o = {}) => ({
  source: 'private', keySet: code, duration: 120000, host: 'alice', createdAt: NOW, ...o,
});
const seat = (uid, name, avatar) => ({ uid, name, avatar });

let testEnv;
let alice, bob, carol, visitor; // each one is the database "as this person"
let passed = 0;
let failed = 0;

// Starting situations, written with the rules switched off.
async function withRoom(db) {
  await db.ref(metaPath).set({
    source: 'builtin', topic: 'math', version: '3', keySet: 'builtin_math_3',
    duration: 120000, host: 'alice', createdAt: Date.now(),
  });
}
async function withHost(db) {
  await withRoom(db);
  await db.ref(p1).set(seat('alice', 'Alice', 'fox'));
}
async function withBoth(db) {
  await withHost(db);
  await db.ref(p2).set(seat('bob', 'Bob', 'owl'));
}
async function withPrivateHost(db) {
  await db.ref(metaPath).set({
    source: 'private', keySet: CODE, duration: 120000, host: 'alice', createdAt: Date.now(),
  });
  await db.ref(p1).set(seat('alice', 'Alice', 'fox'));
}
async function withPrivateBoth(db) {
  await withPrivateHost(db);
  await db.ref(p2).set(seat('bob', 'Bob', 'owl'));
}
async function withTwoPrivateRooms(db) {
  await withPrivateHost(db);
  await db.ref(`rooms/${OTHER}/meta`).set({
    source: 'private', keySet: OTHER, duration: 120000, host: 'bob', createdAt: Date.now(),
  });
  await db.ref(`rooms/${OTHER}/seats/p1`).set(seat('bob', 'Bob', 'owl'));
}
async function withRoundStarted(db) {
  await withPrivateHost(db);
  await db.ref(`rooms/${CODE}/currentRound`).set('r1abc');
}
async function withKey(db) {
  await withPrivateBoth(db);
  await db.ref(keyPath('q1')).set({ choice: 2 });
}
async function withQuestion(db) {
  await withPrivateBoth(db);
  await db.ref(qPath('q1')).set(mcq());
}
async function withKeys(db) {
  await withBoth(db);
  await db.ref('keys/builtin_math_3').set({
    q7: { choice: 2 }, q8: { choice: 0 }, t1: { accepted: { '0%2E5': true } },
  });
}
async function putDecks(db, rid, uids = ['alice', 'bob']) {
  for (const uid of uids) await db.ref(`decks/${CODE}/${rid}/${uid}`).set(DECK);
}
async function withDecks(db) {
  await withKeys(db);
  await putDecks(db, RID);
}
async function withCarolDeck(db) {
  await withDecks(db);
  await putDecks(db, RID, ['carol']);
}
async function withOneReady(db) {
  await withDecks(db);
  await db.ref(readyPath(RID, 'alice')).set(true);
}
async function withBothReady(db) {
  await withOneReady(db);
  await db.ref(readyPath(RID, 'bob')).set(true);
}
async function withStartedAliceReadyOnly(db) {
  await withOneReady(db);
 await db.ref(`rooms/${CODE}/rounds/${RID}`).update({ startAt: Date.now() - 1000 });
}
async function withStarted(db, { agoMs = 1000 } = {}) {
  await withBothReady(db);
  await db.ref(`rooms/${CODE}/rounds/${RID}`).update({ startAt: Date.now() - agoMs });
  await db.ref(`rooms/${CODE}/currentRound`).set(RID);
}
async function withCarolDeckStarted(db) {
  await withStarted(db);
  await putDecks(db, RID, ['carol']);
}
async function withPick(db, uid, turn, value, opts) {
  await withStarted(db, opts);
  await db.ref(`answers/${CODE}/${RID}/${uid}/picks/${turn}`).set(value);
}
async function withPoint(db) {
  await withPick(db, 'alice', 1, 2);
  await db.ref(`rooms/${CODE}/points/${RID}/alice/1`).set(true);
}

async function withNextRoundReady(db, opts) {
  await withStarted(db, opts);
  await putDecks(db, RID2);
  await db.ref(`rooms/${CODE}/rounds/${RID2}/ready`).set({ alice: true, bob: true });
}
const whistle = (db, value = NOW) =>
  db.ref(`rooms/${CODE}/rounds/${RID}/endedAt`).set(value);

// A started round where `uid`'s connection was lost lostAgoMs ago (the other player is online).
async function withLost(db, uid, lostAgoMs, startOpts) {
  await withStarted(db, startOpts);
  const other = uid === 'alice' ? 'bob' : 'alice';
  await db.ref(`rooms/${CODE}/presence`).set({ [uid]: Date.now() - lostAgoMs, [other]: true });
}
// What the app sends to delete a room with everything in it.
const deleteRoom = (db, o = {}) => db.ref().update({
  [`rooms/${CODE}`]: null, [`decks/${CODE}`]: null, [`answers/${CODE}`]: null, ...o,
});
// A match of 120 s that started agoMs ago, with who is still there.
async function withOver(db, presence, { agoMs = 125000 } = {}) {
  await withPick(db, 'alice', 1, 2, { agoMs });
  await db.ref(`rooms/${CODE}/presence`).set(presence);
}
async function withWhistled(db, presence) {
  await withOver(db, presence, { agoMs: 60000 });
  await db.ref(`rooms/${CODE}/rounds/${RID}/endedAt`).set(Date.now());
}
async function nothingLeft() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    for (const place of ['rooms', 'decks', 'answers']) {
      const snap = await ctx.database().ref(`${place}/${CODE}`).get();
      if (snap.exists()) throw new Error(`${place} is still there`);
    }
  });
}
async function withPickEnded(db) {
  await withPick(db, 'alice', 1, 2);
  await db.ref(`rooms/${CODE}/rounds/${RID}/endedAt`).set(Date.now());
}
async function withNextRoundEnded(db) {
  await withNextRoundReady(db);
  await db.ref(`rooms/${CODE}/rounds/${RID}/endedAt`).set(Date.now());
}

// Fresh data before EVERY test, so tests cannot affect each other.
async function test(name, seedFn, action) {
  await testEnv.clearDatabase();
  if (seedFn) {
    await testEnv.withSecurityRulesDisabled(async (ctx) => seedFn(ctx.database()));
  }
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
    projectId: 'demo-edtug-rules', // "demo-" can never touch a real project
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  alice = testEnv.authenticatedContext('alice').database();
  bob = testEnv.authenticatedContext('bob').database();
  carol = testEnv.authenticatedContext('carol').database();
  visitor = testEnv.unauthenticatedContext().database();

  console.log('Creating a room');
  await test('host can create a built-in room', null, () =>
    assertSucceeds(alice.ref(metaPath).set(meta())));
  await test('host can create a private room', null, () =>
    assertSucceeds(alice.ref(metaPath).set(metaPrivate(CODE))));
  for (const bad of ['K7P2Q', 'k7p2qx', 'K7P2QO', 'K7P2Q1', 'K7P2QXX']) {
    await test(`a bad room code is refused: ${bad}`, null, () =>
      assertFails(alice.ref(`rooms/${bad}/meta`).set(meta())));
  }
  await test('a signed-out visitor cannot create a room', null, () =>
    assertFails(visitor.ref(metaPath).set(meta())));
  await test('meta cannot name someone else as host', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ host: 'bob' }))));
  await test('createdAt must be the server time', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ createdAt: 12345 }))));
  await test('the shortest allowed duration (30 s) is accepted', null, () =>
    assertSucceeds(alice.ref(metaPath).set(meta({ duration: 30000 }))));
  await test('a too-short duration is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ duration: 10000 }))));
  await test('a too-long duration is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ duration: 700000 }))));
  await test('an unknown source is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ source: 'weird' }))));
  await test('a built-in room with the wrong keySet is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ keySet: 'builtin_math_4' }))));
  await test('a private room must use its own code as keySet', null, () =>
    assertFails(alice.ref(metaPath).set(metaPrivate('ZZZZZZ'))));
  await test('a topic with a slash is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ topic: 'a/b', keySet: 'builtin_a/b_3' }))));
  await test('an extra field in meta is refused', null, () =>
    assertFails(alice.ref(metaPath).set(meta({ extra: 1 }))));
  await test('meta cannot be overwritten', withRoom, () =>
    assertFails(alice.ref(metaPath).set(meta({ duration: 60000 }))));

  console.log('\nSeats');
  await test('the host can take seat 1', withRoom, () =>
    assertSucceeds(alice.ref(p1).set(seat('alice', 'Alice', 'fox'))));
  await test('seat 1 must carry the host\'s own uid', withRoom, () =>
    assertFails(alice.ref(p1).set(seat('bob', 'Bob', 'owl'))));
  await test('a stranger cannot take seat 1', withRoom, () =>
    assertFails(bob.ref(p1).set(seat('bob', 'Bob', 'owl'))));
  await test('a friend can join in seat 2', withHost, () =>
    assertSucceeds(bob.ref(p2).set(seat('bob', 'Bob', 'owl'))));
  await test('the host cannot also take seat 2', withHost, () =>
    assertFails(alice.ref(p2).set(seat('alice', 'Alice', 'fox'))));
  await test('seat 2 cannot be taken twice', withBoth, () =>
    assertFails(carol.ref(p2).set(seat('carol', 'Carol', 'lion'))));
  await test('seat 2 needs seat 1 filled first', withRoom, () =>
    assertFails(bob.ref(p2).set(seat('bob', 'Bob', 'owl'))));
  await test('a friend cannot take seat 2 under another uid', withHost, () =>
    assertFails(bob.ref(p2).set(seat('carol', 'Carol', 'lion'))));
  await test('a seat cannot be overwritten', withBoth, () =>
    assertFails(bob.ref(p1).set(seat('bob', 'Bob', 'owl'))));
  await test('the friend can give back seat 2 before round 1', withBoth, () =>
    assertSucceeds(bob.ref(p2).remove()));
  await test('the host cannot empty seat 1 alone (they delete the room)', withBoth, () =>
    assertFails(alice.ref(p1).remove()));
  await test('after the friend leaves, someone else can join', withBoth, async () => {
    await assertSucceeds(bob.ref(p2).remove());
    await assertSucceeds(carol.ref(p2).set(seat('carol', 'Carol', 'lion')));
  });
  await test('after the host leaves, nobody can join', withHost, async () => {
    await assertSucceeds(deleteRoom(alice));
    await assertFails(bob.ref(p2).set(seat('bob', 'Bob', 'owl')));
  });
  await test('the friend cannot remove the host', withBoth, () =>
    assertFails(bob.ref(p1).remove()));
  await test('the host cannot remove the friend', withBoth, () =>
    assertFails(alice.ref(p2).remove()));
  await test('a visitor cannot remove a seat', withBoth, () =>
    assertFails(visitor.ref(p2).remove()));
  await test('seat 2 cannot be given back once a round started', withStarted, () =>
    assertFails(bob.ref(p2).remove()));
  await test('seat 1 cannot be given back once a round started', withStarted, () =>
    assertFails(alice.ref(p1).remove()));
  await test('a 16-character name is accepted', withHost, () =>
    assertSucceeds(bob.ref(p2).set(seat('bob', 'A'.repeat(16), 'owl'))));
  await test('a 17-character name is refused', withHost, () =>
    assertFails(bob.ref(p2).set(seat('bob', 'A'.repeat(17), 'owl'))));
  await test('an empty name is refused', withHost, () =>
    assertFails(bob.ref(p2).set(seat('bob', '', 'owl'))));
  for (const a of ['fox', 'frog', 'panda', 'owl', 'tiger', 'octopus', 'lion', 'koala']) {
    await test(`every avatar in the app is accepted in seat 1: ${a}`, withRoom, () =>
      assertSucceeds(alice.ref(p1).set(seat('alice', 'Alice', a))));
    await test(`every avatar in the app is accepted in seat 2: ${a}`, withHost, () =>
      assertSucceeds(bob.ref(p2).set(seat('bob', 'Bob', a))));
  }
  await test('an avatar the app does not have is refused', withHost, () =>
    assertFails(bob.ref(p2).set(seat('bob', 'Bob', 'dragon'))));
  await test('an extra field in a seat is refused', withHost, () =>
    assertFails(bob.ref(p2).set({ ...seat('bob', 'Bob', 'owl'), admin: true })));
  await test('a signed-out visitor cannot take a seat', withHost, () =>
    assertFails(visitor.ref(p2).set(seat('x', 'Visitor', 'owl'))));

  console.log('\nPresence');
  await test('a seated player can write their own presence', withBoth, () =>
    assertSucceeds(alice.ref(`rooms/${CODE}/presence/alice`).set(true)));
  await test("a player cannot write someone else's presence", withBoth, () =>
    assertFails(bob.ref(`rooms/${CODE}/presence/alice`).set(false)));
  await test('an unseated user cannot write presence', withBoth, () =>
    assertFails(carol.ref(`rooms/${CODE}/presence/carol`).set(true)));
  await test('presence must be true or false', withBoth, () =>
    assertFails(alice.ref(`rooms/${CODE}/presence/alice`).set('yes')));
  await test('presence can be set to the server time (connection lost)', withBoth, () =>
  assertSucceeds(alice.ref(`rooms/${CODE}/presence/alice`).set(NOW)));
await test('a made-up lost-time is refused', withBoth, () =>
  assertFails(alice.ref(`rooms/${CODE}/presence/alice`).set(12345)));
await test('presence false is no longer accepted', withBoth, () =>
  assertFails(alice.ref(`rooms/${CODE}/presence/alice`).set(false)));

  console.log('\nReading');
  await test('a signed-in user can open a room by its code', withBoth, () =>
    assertSucceeds(carol.ref(`rooms/${CODE}`).get()));
  await test('a signed-out visitor cannot read a room', withBoth, () =>
    assertFails(visitor.ref(`rooms/${CODE}`).get()));
  await test('nobody can list all rooms', withBoth, () =>
    assertFails(alice.ref('rooms').get()));
  await test('an undeclared place inside a room is not writable', withHost, () =>
    assertFails(alice.ref(`rooms/${CODE}/secret`).set(1)));

    console.log('\nKeys (the sealed drawer)');
  await test('the host can write a multiple-choice key', withPrivateHost, () =>
    assertSucceeds(alice.ref(keyPath('q1')).set({ choice: 2 })));
  await test('the host can write a typed key', withPrivateHost, () =>
    assertSucceeds(alice.ref(keyPath('t1')).set({ accepted: { '0%2E5': true, '1%2F2': true } })));
  await test('the host can send a whole set of keys in one update', withPrivateHost, () =>
    assertSucceeds(alice.ref(`keys/${CODE}`).update({
      q1: { choice: 0 }, q2: { choice: 3 }, t1: { accepted: { '42': true } },
    })));
  await test('a key with both choice and accepted is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('q1')).set({ choice: 1, accepted: { a: true } })));
  await test('a key with neither is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('q1')).set({ other: 1 })));
  await test('choice 3 is accepted', withPrivateHost, () =>
    assertSucceeds(alice.ref(keyPath('q1')).set({ choice: 3 })));
  await test('choice 4 is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('q1')).set({ choice: 4 })));
  await test('a text choice is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('q1')).set({ choice: '2' })));
  await test('a 60-character accepted spelling is accepted', withPrivateHost, () =>
    assertSucceeds(alice.ref(keyPath('t1')).set({ accepted: { ['a'.repeat(60)]: true } })));
  await test('a 61-character accepted spelling is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('t1')).set({ accepted: { ['a'.repeat(61)]: true } })));
  await test('an accepted spelling with a bad character is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('t1')).set({ accepted: { 'bad!': true } })));
  await test('a question id with a bad character is refused', withPrivateHost, () =>
    assertFails(alice.ref(keyPath('bad!id')).set({ choice: 1 })));
  await test('a key cannot be overwritten', withPrivateHost, async () => {
    await assertSucceeds(alice.ref(keyPath('q1')).set({ choice: 2 }));
    await assertFails(alice.ref(keyPath('q1')).set({ choice: 1 }));
  });
  await test('the friend in seat 2 cannot write keys', withPrivateBoth, () =>
    assertFails(bob.ref(keyPath('q1')).set({ choice: 1 })));
  await test("a host can write keys for their own room", withTwoPrivateRooms, () =>
    assertSucceeds(bob.ref(`keys/${OTHER}/q1`).set({ choice: 1 })));
  await test("a host cannot write into another room's keys", withTwoPrivateRooms, () =>
    assertFails(alice.ref(`keys/${OTHER}/q1`).set({ choice: 1 })));
  await test('keys cannot be added once a round exists', withRoundStarted, () =>
    assertFails(alice.ref(keyPath('q1')).set({ choice: 2 })));
  await test('a built-in room cannot get keys under its own code', withHost, () =>
    assertFails(alice.ref(keyPath('q1')).set({ choice: 1 })));
  await test('nobody can write into a built-in compartment', withHost, () =>
    assertFails(alice.ref('keys/builtin_math_3/q9').set({ choice: 0 })));
  await test('even the host cannot read a key back', withKey, () =>
    assertFails(alice.ref(keyPath('q1')).get()));
  await test('the friend cannot read a key either', withKey, () =>
    assertFails(bob.ref(keyPath('q1')).get()));
  await test('nobody can read the whole keys branch', withKey, () =>
    assertFails(alice.ref('keys').get()));

  console.log('\nPrivate-set questions (public text)');
  await test('the host can publish a multiple-choice question', withPrivateHost, () =>
    assertSucceeds(alice.ref(qPath('q1')).set(mcq())));
  await test('the host can publish a typed question', withPrivateHost, () =>
    assertSucceeds(alice.ref(qPath('t1')).set(typed())));
  await test('a multiple-choice question with 3 options is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ options: ['a', 'b', 'c'] }))));
  await test('a multiple-choice question with 5 options is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ options: ['a', 'b', 'c', 'd', 'e'] }))));
  await test('a multiple-choice question without options is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set({ text: 'No options?', type: 'mcq' })));
  await test('a typed question with options is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('t1')).set(typed({ options: ['a', 'b', 'c', 'd'] }))));
  await test('a multiple-choice question with an input mode is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ inputMode: 'number' }))));
  await test('a 120-character question is accepted', withPrivateHost, () =>
    assertSucceeds(alice.ref(qPath('q1')).set(mcq({ text: 'x'.repeat(120) }))));
  await test('a 121-character question is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ text: 'x'.repeat(121) }))));
  await test('a 40-character option is accepted', withPrivateHost, () =>
    assertSucceeds(alice.ref(qPath('q1')).set(mcq({ options: ['a'.repeat(40), '4', '5', '6'] }))));
  await test('a 41-character option is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ options: ['a'.repeat(41), '4', '5', '6'] }))));
  await test('an empty question is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ text: '' }))));
  await test('an unknown type is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ type: 'essay' }))));
  await test('an extra field is refused', withPrivateHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ extra: 1 }))));
  await test('the friend cannot publish questions', withPrivateBoth, () =>
    assertFails(bob.ref(qPath('q1')).set(mcq())));
  await test('a built-in room cannot hold question text', withHost, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq())));
  await test('a question cannot be overwritten', withQuestion, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq({ text: 'Changed?' }))));
  await test('questions cannot be added once a round exists', withRoundStarted, () =>
    assertFails(alice.ref(qPath('q1')).set(mcq())));
  await test('the friend can read the questions', withQuestion, () =>
    assertSucceeds(bob.ref(qPath('q1')).get()));
  await test('a signed-out visitor cannot read the questions', withQuestion, () =>
    assertFails(visitor.ref(qPath('q1')).get()));

    console.log('\nDecks');
  await test('a seated player can commit a deck', withKeys, () =>
    assertSucceeds(alice.ref(`decks/${CODE}/${RID}/alice`).update(DECK)));
  await test('the friend can commit a deck too', withKeys, () =>
    assertSucceeds(bob.ref(`decks/${CODE}/${RID}/bob`).update(DECK)));
  await test('a 1,000-turn deck can be committed in one update', withKeys, () => {
    const big = {};
    for (let i = 1; i <= 1000; i++) big[i] = ['q7', 'q8', 't1'][i % 3];
    return assertSucceeds(alice.ref(`decks/${CODE}/${RID}/alice`).update(big));
  });
  await test('a deck entry pointing at an unknown question is refused', withKeys, () =>
    assertFails(alice.ref(deckPath(RID, 'alice', 1)).set('nope')));
  await test('a deck entry must be text', withKeys, () =>
    assertFails(alice.ref(deckPath(RID, 'alice', 1)).set(5)));
  for (const bad of ['0', '01', 'abc', '10000']) {
    await test(`a bad turn number is refused: ${bad}`, withKeys, () =>
      assertFails(alice.ref(deckPath(RID, 'alice', bad)).set('q7')));
  }
  await test("a player cannot write the other player's deck", withKeys, () =>
    assertFails(alice.ref(deckPath(RID, 'bob', 1)).set('q7')));
  await test('an unseated user cannot commit a deck', withKeys, () =>
    assertFails(carol.ref(deckPath(RID, 'carol', 1)).set('q7')));
  await test('a deck entry cannot be overwritten', withDecks, () =>
    assertFails(alice.ref(deckPath(RID, 'alice', 1)).set('q8')));
  await test('a deck cannot change once the round has started', withStarted, () =>
    assertFails(alice.ref(deckPath(RID, 'alice', 4)).set('q7')));
  await test('a bad round id is refused', withKeys, () =>
    assertFails(alice.ref(deckPath('ab', 'alice', 1)).set('q7')));
  await test('a player can read their own deck', withDecks, () =>
    assertSucceeds(alice.ref(`decks/${CODE}/${RID}/alice`).get()));
  await test("the other player cannot read someone's deck", withDecks, () =>
    assertFails(bob.ref(`decks/${CODE}/${RID}/alice`).get()));

  console.log('\nReady');
  await test('a player with a deck can mark themselves ready', withDecks, () =>
    assertSucceeds(alice.ref(readyPath(RID, 'alice')).set(true)));
  await test('ready without a deck is refused', withKeys, () =>
    assertFails(alice.ref(readyPath(RID, 'alice')).set(true)));
  await test('a player cannot mark someone else ready', withDecks, () =>
    assertFails(alice.ref(readyPath(RID, 'bob')).set(true)));
  await test('ready must be true', withDecks, () =>
    assertFails(alice.ref(readyPath(RID, 'alice')).set(false)));
  await test('an unseated user cannot mark ready', withCarolDeck, () =>
    assertFails(carol.ref(readyPath(RID, 'carol')).set(true)));
  await test('ready cannot be written after the start', withStartedAliceReadyOnly, () =>
    assertFails(bob.ref(readyPath(RID, 'bob')).set(true)));

  console.log('\nStarting a round');
  await test('the host can start the round', withBothReady, () =>
    assertSucceeds(startRound(alice, RID)));
  await test('starting with only one player ready is refused', withOneReady, () =>
    assertFails(startRound(alice, RID)));
  await test('only the host can start', withBothReady, () =>
    assertFails(startRound(bob, RID)));
  await test('startAt must be the server time', withBothReady, () =>
    assertFails(startRound(alice, RID, { [`rounds/${RID}/startAt`]: 12345 })));
  
  await test('a round cannot be started twice', withStarted, () =>
    assertFails(startRound(alice, RID)));
  await test('currentRound cannot point at a round that was not just started', withBothReady, () =>
    assertFails(alice.ref(`rooms/${CODE}/currentRound`).set(RID)));
  await test('a second round cannot start while the first is running', withNextRoundReady, () =>
    assertFails(startRound(alice, RID2)));
  await test('a second round can start once the first is over',
    (db) => withNextRoundReady(db, { agoMs: 400000 }),
    () => assertSucceeds(startRound(alice, RID2)));

  console.log('\nReading the live round');
  await test('the friend can read the live round', withStarted, () =>
    assertSucceeds(bob.ref(`rooms/${CODE}/currentRound`).get()));  

    console.log('\nAnswering');
  await test('a player can answer', withStarted, () =>
    assertSucceeds(answer(alice, 'alice', 1, 2)));
  await test('the friend can answer too', withStarted, () =>
    assertSucceeds(answer(bob, 'bob', 1, 0)));
  await test('a typed (text) answer is accepted', withStarted, () =>
    assertSucceeds(answer(alice, 'alice', 3, '0%2E5')));
  await test('a multiple-choice answer of 4 is refused', withStarted, () =>
    assertFails(answer(alice, 'alice', 1, 4)));
  await test('a text answer with a bad character is refused', withStarted, () =>
    assertFails(answer(alice, 'alice', 1, 'bad!')));
  await test('an answer for a turn that is not in the deck is refused', withStarted, () =>
    assertFails(answer(alice, 'alice', 4, 1)));
  await test('a second answer for the same turn is refused', withStarted, async () => {
    await assertSucceeds(answer(alice, 'alice', 1, 2));
    await wait(700);
    await assertFails(answer(alice, 'alice', 1, 1));
  });
  await test('a second answer right away is refused (minimum gap)', withStarted, async () => {
    await assertSucceeds(answer(alice, 'alice', 1, 2));
    await assertFails(answer(alice, 'alice', 2, 1));
  });
  await test('a second answer after the gap is accepted', withStarted, async () => {
    await assertSucceeds(answer(alice, 'alice', 1, 2));
    await wait(700);
    await assertSucceeds(answer(alice, 'alice', 2, 1));
  });
  await test('an answer that does not stamp the time is refused', withStarted, () =>
    assertFails(alice.ref(`answers/${CODE}/${RID}/alice/picks/1`).set(2)));
  await test('a made-up time stamp is refused', withStarted, () =>
    assertFails(answer(alice, 'alice', 1, 2, { lastAt: 12345 })));
  await test('a player cannot answer for the other player', withStarted, () =>
    assertFails(answer(alice, 'bob', 1, 2)));
  await test('an unseated user cannot answer', withCarolDeckStarted, () =>
    assertFails(answer(carol, 'carol', 1, 2)));
  await test('answers are refused before the round starts', withBothReady, () =>
    assertFails(answer(alice, 'alice', 1, 2)));
  await test('an answer inside the 2 s grace period is accepted',
    (db) => withStarted(db, { agoMs: 121000 }),
    () => assertSucceeds(answer(alice, 'alice', 1, 2)));
  await test('an answer after the grace period is refused',
    (db) => withStarted(db, { agoMs: 123000 }),
    () => assertFails(answer(alice, 'alice', 1, 2)));
  await test('a player can read their own answers',
    (db) => withPick(db, 'alice', 1, 2),
    () => assertSucceeds(alice.ref(`answers/${CODE}/${RID}/alice`).get()));
  await test("the other player cannot read someone's answers",
    (db) => withPick(db, 'alice', 1, 2),
    () => assertFails(bob.ref(`answers/${CODE}/${RID}/alice`).get()));

  console.log('\nPoint cards');
  await test('a correct answer earns a point card',
    (db) => withPick(db, 'alice', 1, 2),
    () => assertSucceeds(claim(alice, 'alice', 1)));
  await test('a wrong answer earns nothing',
    (db) => withPick(db, 'alice', 1, 1),
    () => assertFails(claim(alice, 'alice', 1)));
  await test('a correct typed answer earns a point card',
    (db) => withPick(db, 'alice', 3, '0%2E5'),
    () => assertSucceeds(claim(alice, 'alice', 3)));
  await test('a wrong typed answer earns nothing',
    (db) => withPick(db, 'alice', 3, '0%2E7'),
    () => assertFails(claim(alice, 'alice', 3)));
  await test('a point card with no answer is refused', withStarted, () =>
    assertFails(claim(alice, 'alice', 1)));
  await test('a point card cannot be claimed twice',
    (db) => withPick(db, 'alice', 1, 2),
    async () => {
      await assertSucceeds(claim(alice, 'alice', 1));
      await assertFails(claim(alice, 'alice', 1));
    });
  await test('a player cannot claim for the other player',
    (db) => withPick(db, 'bob', 1, 2),
    () => assertFails(claim(alice, 'bob', 1)));
  await test('a point card must be true',
    (db) => withPick(db, 'alice', 1, 2),
    () => assertFails(claim(alice, 'alice', 1, false)));
  await test('a point card for a turn outside the deck is refused',
    (db) => withPick(db, 'alice', 4, 2),
    () => assertFails(claim(alice, 'alice', 4)));
  await test('a claim shortly after the grace period is accepted',
    (db) => withPick(db, 'alice', 1, 2, { agoMs: 123000 }),
    () => assertSucceeds(claim(alice, 'alice', 1)));
  await test('a claim long after the end is refused',
    (db) => withPick(db, 'alice', 1, 2, { agoMs: 125000 }),
    () => assertFails(claim(alice, 'alice', 1)));
  await test('a bad turn number on a point card is refused',
    (db) => withPick(db, 'alice', 1, 2),
    () => assertFails(claim(alice, 'alice', '0')));
  await test('answering and then claiming back to back works', withStarted, async () => {
    await assertSucceeds(answer(alice, 'alice', 1, 2));
    await assertSucceeds(claim(alice, 'alice', 1));
  });
  await test('point cards are public to the friend', withPoint, () =>
    assertSucceeds(bob.ref(`rooms/${CODE}/points/${RID}`).get()));
  await test('a signed-out visitor cannot read point cards', withPoint, () =>
    assertFails(visitor.ref(`rooms/${CODE}/points/${RID}`).get())); 

    console.log('\nEnding early (the whistle)');
  await test('the host can end the round when the friend was lost for 46 s',
    (db) => withLost(db, 'bob', 46000),
    () => assertSucceeds(whistle(alice)));
  await test('the friend can end the round when the host was lost for 46 s',
    (db) => withLost(db, 'alice', 46000),
    () => assertSucceeds(whistle(bob)));
  await test('ending early is refused when the other player was lost for only 30 s',
    (db) => withLost(db, 'bob', 30000),
    () => assertFails(whistle(alice)));
  await test('ending early is refused when the other player is back online',
    (db) => withStarted(db).then(() =>
      db.ref(`rooms/${CODE}/presence`).set({ alice: true, bob: true })),
    () => assertFails(whistle(alice)));
  await test('the player who was lost cannot end the round',
    (db) => withLost(db, 'alice', 46000),
    () => assertFails(whistle(alice)));
  await test('a stranger cannot end the round',
    (db) => withLost(db, 'bob', 46000),
    () => assertFails(whistle(carol)));
  await test('endedAt must be the server time',
    (db) => withLost(db, 'bob', 46000),
    () => assertFails(whistle(alice, 12345)));
  await test('endedAt cannot be written twice',
    (db) => withLost(db, 'bob', 46000),
    async () => {
      await assertSucceeds(whistle(alice));
      await assertFails(whistle(alice));
    });
  await test('ending early after the natural end is refused',
    (db) => withLost(db, 'bob', 46000, { agoMs: 130000 }),
    () => assertFails(whistle(alice)));
  await test('answers are refused after the round has ended early',
    (db) => withPickEnded(db),
    () => assertFails(answer(bob, 'bob', 1, 0)));
  await test('point cards are refused after the round has ended early',
    (db) => withPickEnded(db),
    () => assertFails(claim(alice, 'alice', 1)));
  await test('a new round can start once the old one ended early',
    (db) => withNextRoundEnded(db),
    () => assertSucceeds(startRound(alice, RID2)));

  // ---------- deleting rooms ----------
  const GONE = Date.now() - 1000;
  await test('before the start the host can delete the room', withDecks, async () => {
    await assertSucceeds(deleteRoom(alice));
    await nothingLeft();
  });
  await test('the host can delete a room that has no seats yet', withRoom, () =>
    assertSucceeds(deleteRoom(alice)));
  await test('before the start the friend cannot delete the room', withDecks, () =>
    assertFails(deleteRoom(bob)));
  await test('before the start a stranger cannot delete the room', withDecks, () =>
    assertFails(deleteRoom(carol)));
  await test('before the start a visitor cannot delete the room', withDecks, () =>
    assertFails(deleteRoom(visitor)));

  for (const [me, other, db] of [['alice', 'bob', () => alice], ['bob', 'alice', () => bob]]) {
    await test(`after the match ${me} can delete once ${other} is gone`,
      (d) => withOver(d, { [me]: GONE, [other]: GONE }), async () => {
        await assertSucceeds(deleteRoom(db()));
        await nothingLeft();
      });
    await test(`after the match ${me} cannot delete while ${other} is there`,
      (d) => withOver(d, { [me]: GONE, [other]: true }), () => assertFails(deleteRoom(db())));
    await test(`during the match ${me} cannot delete, even if ${other} is gone`,
      (d) => withOver(d, { [me]: true, [other]: GONE }, { agoMs: 60000 }), () =>
        assertFails(deleteRoom(db())));
    await test(`after the whistle ${me} can delete once ${other} is gone`,
      (d) => withWhistled(d, { [me]: GONE, [other]: GONE }), () => assertSucceeds(deleteRoom(db())));
    await test(`after the whistle ${me} cannot delete while ${other} is there`,
      (d) => withWhistled(d, { [me]: GONE, [other]: true }), () => assertFails(deleteRoom(db())));
  }
  await test('while late points can still arrive, nobody can delete',
    (d) => withOver(d, { alice: GONE, bob: GONE }, { agoMs: 121000 }), () =>
      assertFails(deleteRoom(alice)));
  await test('after the match a stranger cannot delete the room',
    (d) => withOver(d, { alice: GONE, bob: GONE }), () => assertFails(deleteRoom(carol)));

  await test('decks cannot be deleted without the room', withDecks, () =>
    assertFails(alice.ref(`decks/${CODE}`).remove()));
  await test('answers cannot be deleted without the room',
    (d) => withOver(d, { alice: GONE, bob: GONE }), () =>
      assertFails(alice.ref(`answers/${CODE}`).remove()));
  await test("deleting my room cannot take another room's decks along",
    async (d) => {
      await withDecks(d);
      await d.ref(`rooms/${OTHER}/meta/host`).set('bob');
      await d.ref(`decks/${OTHER}/r/bob/1`).set('q7');
    }, () => assertFails(deleteRoom(alice, { [`decks/${OTHER}`]: null })));
  await test('the host cannot erase that a match was played',
    (d) => withOver(d, { alice: true, bob: true }), () =>
      assertFails(alice.ref(`rooms/${CODE}/currentRound`).remove()));
  await test('a player who reconnects cannot bring a deleted room back',
    (d) => withOver(d, { alice: GONE, bob: GONE }), async () => {
      await assertSucceeds(deleteRoom(alice));
      await assertFails(bob.ref(`rooms/${CODE}/presence/bob`).set(true));
    });

  console.log(`\n${passed} passed, ${failed} failed`);
  await testEnv.cleanup();
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});