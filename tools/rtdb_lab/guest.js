// Bob, the guest. Usage (from tools\rtdb_lab):  node guest.js ROOMCODE
// Needs the Firebase emulators running and the harness running in the Android emulator.
const fs = require('fs');
const path = require('path');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const { encodeAnswer } = require('../content_uploader/keys');

const RULES = fs.readFileSync(path.join(__dirname, '..', '..', 'database.rules.json'), 'utf8');
const SERVER = { '.sv': 'timestamp' };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (m) => console.log('BOB:', m);

async function waitFor(fn, label, ms = 60000) {
  const t = Date.now();
  while (Date.now() - t < ms) {
    const v = await fn();
    if (v) return v;
    await wait(400);
  }
  throw new Error(`timed out waiting for ${label}`);
}

async function main() {
  const code = (process.argv[2] || '').toUpperCase();
  if (!code) throw new Error('usage: node guest.js ROOMCODE');

  const testEnv = await initializeTestEnvironment({
    projectId: 'edtug-f46f0-default-rtdb', // assumed to be the app's database box on the emulator
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  const db = testEnv.authenticatedContext('bob').database();
  const ref = (p) => db.ref(p);

  const meta = (await ref(`rooms/${code}/meta`).get()).val();
  if (!meta) throw new Error('room not found. Wrong code, or the script is looking in a different database box than the app (check the Emulator UI).');
  log(`found the room: ${meta.source === 'private' ? `notes "${meta.name}"` : `topic ${meta.topic}`}, ${meta.duration / 1000} s`);

  await ref(`rooms/${code}/seats/p2`).set({ uid: 'bob', name: 'Bob', avatar: 'owl' });
  await ref(`rooms/${code}/presence/bob`).onDisconnect().set(SERVER);
  await ref(`rooms/${code}/presence/bob`).set(true);
  log('joined seat 2');

  const rid = await waitFor(async () => {
    const rounds = (await ref(`rooms/${code}/rounds`).get()).val();
    if (!rounds) return null;
    return Object.keys(rounds).find((k) => !rounds[k].startAt && rounds[k].ready && rounds[k].ready[meta.host]);
  }, 'a pending round');
  log(`pending round ${rid}`);

  // Notes rooms carry their own questions; otherwise use the bundled topic.
  let qs;
  if (meta.source === 'private') {
    const copied = (await ref(`rooms/${code}/questions`).get()).val() || {};
    qs = Object.entries(copied).map(([id, q]) => ({ id, type: q.type, answers: q.answers, correctIndex: q.correct }));
    if (qs.length !== meta.count) throw new Error(`expected ${meta.count} questions, found ${qs.length}`);
    log(`read ${qs.length} questions from the room`);
  } else {
    const file = path.join(__dirname, '..', '..', 'assets', 'content', 'math', 'add_subtract.json');
    qs = JSON.parse(fs.readFileSync(file, 'utf8')).questions;
  }
  const deckIds = Array.from({ length: 55 }, (_, i) => qs[i % qs.length].id);
  const deck = {};
  deckIds.forEach((id, i) => { deck[i + 1] = id; });
  await ref(`decks/${code}/${rid}/bob`).update(deck);
  await ref(`rooms/${code}/rounds/${rid}/ready/bob`).set(true);
  log('deck committed and ready');

  const startAt = await waitFor(async () => {
    const v = (await ref(`rooms/${code}/rounds/${rid}/startAt`).get()).val();
    return typeof v === 'number' ? v : null;
  }, 'the round to start');
  log('round started');

  for (let turn = 1; turn <= 4; turn++) {
    await wait(800);
    const q = qs[(turn - 1) % qs.length];
    const pick = q.type === 'typed' ? encodeAnswer(q.answers[0]).encoded : q.correctIndex;
    await ref(`answers/${code}/${rid}/bob`).update({ lastAt: SERVER, [`picks/${turn}`]: pick });
    await ref(`rooms/${code}/points/${rid}/bob/${turn}`).set(true);
    log(`turn ${turn}: answered and claimed`);
  }

    if (process.argv[3] === 'drop') {
    log('dropping my connection now (the whistle test)');
    db.goOffline();
    await wait(1500);
    process.exit(0);
  }
  await wait(Math.max(0, startAt + meta.duration + 5000 - Date.now()));
    const pts = (await ref(`rooms/${code}/points/${rid}`).get()).val() || {};
  const count = (v) => (v ? Object.keys(v).length : 0);
  log(`FINAL points: alice ${count(pts[meta.host])} (expected 2), bob ${count(pts.bob)} (expected 4)`);
  process.exit(0);
}

main().catch((e) => { console.error('FAILED:', e.message); process.exit(1); });