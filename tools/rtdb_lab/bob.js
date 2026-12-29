// Bob, a pretend friend who joins a REAL room and plays along.
//
//   node bob.js ROOMCODE              the real Firebase project
//   node bob.js ROOMCODE --emulator   the emulators (auth, database)
//
// He signs in as an ordinary guest, so the real rules apply to him, and he
// deletes that guest account when he is done (also after Ctrl+C).
//
// What he does:  match 1, then waits for YOU to tap "Tug again" and agrees
//                match 2, then HE asks to tug again and waits for you
//                match 3, then he goes home
const fs = require('fs');
const path = require('path');
const { initializeApp } = require('firebase/app');
const { getAuth, connectAuthEmulator, signInAnonymously, deleteUser } = require('firebase/auth');
const {
  getDatabase, connectDatabaseEmulator, ref, get, set, update, remove, onValue,
  onDisconnect, serverTimestamp, goOffline,
} = require('firebase/database');
const { encodeAnswer } = require('../content_uploader/keys');

const MATCHES = 3;
const RIGHT_SHARE = 0.7;         // Bob gets about 7 in 10 right
const ANSWER_EVERY = [2500, 4500]; // ms per question, like a person
const PATIENCE = 10 * 60 * 1000; // gives up when nothing happens for so long
const CLAIM_GRACE = 4000;        // same as in the rules
const COUNTDOWN_ROOM = 1500;     // a little pause before he taps

const ROOT = path.join(__dirname, '..', '..');
const code = (process.argv[2] || '').toUpperCase();
const emulator = process.argv.includes('--emulator');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (m) => console.log(`BOB: ${m}`);
class Stop extends Error {}      // a normal ending, with a reason

// The web settings the app itself ships with. They are not secret.
function appConfig() {
  const text = fs.readFileSync(path.join(ROOT, 'lib', 'firebase_options.dart'), 'utf8');
  const web = text.slice(text.indexOf('FirebaseOptions web'));
  const pick = (k) => new RegExp(`${k}: '([^']+)'`).exec(web)[1];
  return {
    apiKey: pick('apiKey'), appId: pick('appId'), projectId: pick('projectId'),
    databaseURL: 'https://edtug-f46f0-default-rtdb.europe-west1.firebasedatabase.app',
  };
}

let db, auth, me, room;          // `room` always holds the newest snapshot
let offset = 0;
let seated = false;
const at = (p) => ref(db, `rooms/${code}${p}`);
const now = () => Date.now() + offset;

// Waits until check(room) gives something, or the room or the host is gone.
async function until(check, what, ms = PATIENCE) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    if (room === null) throw new Stop('the room was closed.');
    const v = room && check(room);
    if (v) return v;
    if (room?.left?.[room.meta.host]) throw new Stop('you went home.');
    await wait(200);
  }
  throw new Stop(`I waited ${Math.round(ms / 60000)} minutes for ${what}.`);
}

async function loadQuestions(meta) {
  if (meta.source === 'private') {
    const copied = (await get(at('/questions'))).val() ?? {};
    const list = Object.entries(copied).map(([id, q]) => ({ ...q, id, correctIndex: q.correct }));
    if (list.length !== meta.count) throw new Error(`expected ${meta.count} questions, found ${list.length}`);
    log(`playing your notes "${meta.name}" (${list.length} questions)`);
    return list;
  }
  const { topics } = JSON.parse(fs.readFileSync(path.join(ROOT, 'assets/content/index.json'), 'utf8'));
  const topic = topics.find((t) => t.id === meta.topic);
  if (!topic || `${topic.contentVersion}` !== meta.version) {
    throw new Error(`this PC doesn't have version ${meta.version} of ${meta.topic}`);
  }
  const file = `${topic.id.slice(topic.subject.length + 1)}.json`;
  const list = JSON.parse(fs.readFileSync(path.join(ROOT, 'assets/content', topic.subject, file), 'utf8')).questions;
  log(`playing "${topic.name}" (${list.length} questions)`);
  return list;
}

const shuffled = (a) => a.map((v) => [Math.random(), v]).sort((x, y) => x[0] - y[0]).map(([, v]) => v);

// Hands in a deck and says "ready" (or "Tug again"). Returns the deck.
async function getReady(rid, questions) {
  const turns = Math.floor(room.meta.duration / 600) + 5;
  const deck = [];
  while (deck.length < turns) deck.push(...shuffled(questions));
  deck.length = turns;
  await update(ref(db, `decks/${code}/${rid}/${me}`), Object.fromEntries(deck.map((q, i) => [i + 1, q.id])));
  await set(at(`/rounds/${rid}/ready/${me}`), true);
  return deck;
}

async function play(rid, deck) {
  const startAt = await until((r) => r.currentRound === rid && r.rounds[rid].startAt, 'the match to start');
  const end = startAt + room.meta.duration;
  log(`the match has started (${room.meta.duration / 1000} s)`);
  const over = () => now() >= end || room?.rounds?.[rid]?.endedAt || room === null;
  for (let turn = 1; turn < deck.length; turn++) {
    await wait(ANSWER_EVERY[0] + Math.random() * (ANSWER_EVERY[1] - ANSWER_EVERY[0]));
    if (over()) break;
    if (Math.random() > RIGHT_SHARE) { log(`question ${turn}: wrong`); continue; } // like the app: sends nothing
    const q = deck[turn - 1];
    const pick = q.type === 'typed' ? encodeAnswer(q.answers[0]).encoded : q.correctIndex;
    try {
      await update(ref(db, `answers/${code}/${rid}/${me}`), { lastAt: serverTimestamp(), [`picks/${turn}`]: pick });
      await set(at(`/points/${rid}/${me}/${turn}`), true);
      log(`question ${turn}: right, +1`);
    } catch (e) {
      log(`question ${turn}: not counted (${e.code ?? e.message})`);
    }
  }
  while (!over()) await wait(200);
  if (room === null) throw new Stop('the room was closed.');
  if (!room.rounds[rid].endedAt) await wait(Math.max(0, end + CLAIM_GRACE + 500 - now()));
  const points = (uid) => Object.values(room?.points?.[rid]?.[uid] ?? {}).filter(Boolean).length;
  log(`match over: you ${points(room.meta.host)}, Bob ${points(me)}`);
}

async function main() {
  if (!/^[2-9A-HJKMNP-Z]{6}$/.test(code)) throw new Stop('give me your room code, like: node bob.js K7P2QX');
  const app = initializeApp(appConfig());
  auth = getAuth(app);
  db = getDatabase(app);
  if (emulator) {
    connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
    connectDatabaseEmulator(db, '127.0.0.1', 9000);
  }
  me = (await signInAnonymously(auth)).user.uid;
  log(`signed in as a new guest${emulator ? ' (emulator)' : ''}`);
  onValue(ref(db, '.info/serverTimeOffset'), (s) => { offset = s.val() ?? 0; });

  const first = (await get(at(''))).val();
  if (!first?.meta || !first.seats?.p1) throw new Stop(`there is no room ${code}. Is it still open on your phone?`);
  if (first.seats.p2 || first.currentRound) throw new Stop('that room is already full.');
  const questions = await loadQuestions(first.meta);

  await set(at('/seats/p2'), { uid: me, name: 'Bob', avatar: 'owl' });
  seated = true;
  await onDisconnect(at(`/presence/${me}`)).set(serverTimestamp());
  await set(at(`/presence/${me}`), true);
  onValue(at(''), (s) => { room = s.val(); }, (e) => log(`cannot watch the room: ${e.code}`));
  log('I joined your room');

  const host = first.meta.host;
  let rid = await until(
    (r) => Object.keys(r.rounds ?? {}).find((id) => !r.rounds[id].startAt && r.rounds[id].ready?.[host]),
    'your phone to get ready',
  );
  await wait(COUNTDOWN_ROOM);
  let deck = await getReady(rid, questions);
  log("I'm ready. Tap Start on your phone.");

  for (let match = 1; ; match++) {
    await play(rid, deck);
    if (match === MATCHES) return log('that was fun, I am going home now');
    rid = `again${match + 1}`;
    if (match % 2 === 1) {
      log('waiting for you to tap "Tug again"');
      await until((r) => r.rounds?.[rid]?.ready?.[host], '"Tug again"');
      log('you want to tug again! Give me a moment...');
      await wait(COUNTDOWN_ROOM);
      deck = await getReady(rid, questions);
      log('I tapped it too: 3, 2, 1...');
    } else {
      await wait(COUNTDOWN_ROOM);
      deck = await getReady(rid, questions);
      log('I asked to tug again. Your screen should say so. Tap "Tug again".');
    }
  }
}

// Leaves like the app does, then removes his own guest account.
let leaving;
const goHome = () => (leaving ??= (async () => {
  const quietly = (p) => Promise.race([p, wait(5000)]).catch(() => {});
  if (seated && room) {
    const started = !!room.currentRound;
    if (started) await quietly(set(at(`/left/${me}`), true));
    await quietly(onDisconnect(at(`/presence/${me}`)).cancel());
    await quietly(set(at(`/presence/${me}`), serverTimestamp()));
    if (!started) await quietly(remove(at('/seats/p2')));
    else {
      // Only allowed when you have already left: the last one tidies up.
      const gone = { [`rooms/${code}`]: null, [`decks/${code}`]: null, [`answers/${code}`]: null };
      if (room?.meta?.source === 'private') gone[`keys/${code}`] = null;
      await quietly(update(ref(db), gone));
    }
  }
  if (auth?.currentUser) {
    try {
      await deleteUser(auth.currentUser);
      log('my guest account is deleted');
    } catch (e) {
      log(`COULD NOT delete my guest account ${me}: ${e.code}`);
    }
  }
  if (db) goOffline(db);
})());

process.on('SIGINT', async () => { log('stopping'); await goHome(); process.exit(0); });
main()
  // Closing the room can interrupt him anywhere; that is not a failure.
  .catch((e) => { throw room === null && !(e instanceof Stop) ? new Stop('the room was closed.') : e; })
  .catch((e) => { log(e instanceof Stop ? `stopping: ${e.message}` : `FAILED: ${e.code ?? e.message}`); process.exitCode = e instanceof Stop ? 0 : 1; })
  .finally(async () => { await goHome(); process.exit(); });
