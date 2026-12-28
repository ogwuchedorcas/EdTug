// Tests upload.js and clean_rooms.js. Needs the emulators running:
//   firebase emulators:start --only auth,firestore,database
// Uses its own practice project, so it never touches your test rooms.
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_DATABASE_EMULATOR_HOST = '127.0.0.1:9000';
const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getDatabase } = require('firebase-admin/database');
const { readContent, nextVersion, updateIndexText, publish } = require('./upload');
const { readHours, planCleanup, cleanRooms } = require('./clean_rooms');
const { chooseTarget } = require('./connect');

const PROJECT = 'demo-edtug-tools'; // "demo-" can never touch a real project
const app = initializeApp({ projectId: PROJECT, databaseURL: `http://127.0.0.1:9000?ns=${PROJECT}` });
const firestore = getFirestore(app);
const database = getDatabase(app);
const quiet = () => {};
const val = async (p) => (await database.ref(p).get()).val();

let passed = 0;
let failed = 0;
async function test(name, action) {
  try {
    await action();
    console.log('  PASS', name);
    passed++;
  } catch (e) {
    console.log('  FAIL', name, '->', String(e.message).split('\n')[0]);
    failed++;
  }
}

// A copy of the real content that tests may change.
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'edtug-content-'));
fs.cpSync(path.join(__dirname, '..', '..', 'assets', 'content'), dir, { recursive: true });
const PLANTS = path.join(dir, 'science', 'plants.json');
const editPlants = (change) => {
  const data = JSON.parse(fs.readFileSync(PLANTS, 'utf8'));
  change(data.questions);
  fs.writeFileSync(PLANTS, JSON.stringify(data));
};
const indexTopic = (id) =>
  JSON.parse(fs.readFileSync(path.join(dir, 'index.json'), 'utf8')).topics.find((t) => t.id === id);
const run = (extra = {}) =>
  publish({ firestore, database, contentDir: dir, content: readContent(dir), log: quiet, ...extra });
const pack = async (id) => (await firestore.doc(`packs/${id}`).get()).data();
const indexVersion = async (id) =>
  (await firestore.doc('content/index').get()).data().topics.find((t) => t.id === id).contentVersion;

async function main() {
  await database.ref().set(null);
  for (const d of await firestore.collection('packs').listDocuments()) await d.delete();
  await firestore.doc('content/index').delete();

  console.log('Choosing where to write');
  await test('--emulator and --real are accepted', () => {
    assert.equal(chooseTarget(['--emulator']), 'emulator');
    assert.equal(chooseTarget(['--real']), 'real');
  });
  await test('neither, or both, is refused', () => {
    assert.throws(() => chooseTarget([]));
    assert.throws(() => chooseTarget(['--real', '--emulator']));
  });

  console.log('\nUpload');
  await test('first upload: questions, keys and index share version 1', async () => {
    await run();
    assert.equal((await pack('science_plants')).contentVersion, 1);
    assert.equal(Object.keys(await val('keys/builtin_science_plants_1')).length, 5);
    assert.equal(await indexVersion('science_plants'), 1);
  });
  await test('nothing changed: the version stays, index.json is untouched', async () => {
    const before = fs.readFileSync(path.join(dir, 'index.json'), 'utf8');
    await run();
    assert.equal((await pack('science_plants')).contentVersion, 1);
    assert.equal(fs.readFileSync(path.join(dir, 'index.json'), 'utf8'), before);
  });
  await test('missing keys are repaired without a new version', async () => {
    await database.ref('keys/builtin_science_plants_1').remove();
    await run();
    assert.equal(Object.keys(await val('keys/builtin_science_plants_1')).length, 5);
    assert.equal((await pack('science_plants')).contentVersion, 1);
  });
  await test('a changed question: everything moves to version 2 together', async () => {
    const oldKeys = await val('keys/builtin_science_plants_1');
    editPlants((qs) => { qs[0].correctIndex = (qs[0].correctIndex + 1) % 4; });
    await run();
    const id = (await pack('science_plants')).questions[0].id;
    assert.equal((await pack('science_plants')).contentVersion, 2);
    assert.equal(
      (await val('keys/builtin_science_plants_2'))[id].choice,
      (await pack('science_plants')).questions[0].correctIndex);
    assert.equal(await indexVersion('science_plants'), 2);
    assert.equal(indexTopic('science_plants').contentVersion, 2);
    assert.deepEqual(await val('keys/builtin_science_plants_1'), oldKeys); // for phones not updated yet
    assert.equal((await pack('math_add_subtract')).contentVersion, 1); // others stay
  });
  await test('stopped half way: phones still see the old version, a rerun finishes', async () => {
    editPlants((qs) => { qs[0].correctIndex = (qs[0].correctIndex + 1) % 4; });
    const broken = {
      collection: (name) => ({
        ...firestore.collection(name),
        doc: (id) => {
          const real = firestore.collection(name).doc(id);
          return { get: () => real.get(), set: () => { throw new Error('connection lost'); } };
        },
      }),
    };
    await assert.rejects(run({ firestore: broken }), /connection lost/);
    assert.equal(await indexVersion('science_plants'), 2);
    assert.equal((await pack('science_plants')).contentVersion, 2);
    await run();
    assert.equal(await indexVersion('science_plants'), 3);
    assert.equal((await pack('science_plants')).contentVersion, 3);
    assert.ok(await val('keys/builtin_science_plants_3'));
  });
  await test('practice uploads leave index.json alone', async () => {
    editPlants((qs) => { qs[0].correctIndex = (qs[0].correctIndex + 1) % 4; });
    await run({ contentDir: null });
    assert.equal(await indexVersion('science_plants'), 4);
    assert.equal(indexTopic('science_plants').contentVersion, 3);
  });
  await test('a version raised by hand is respected', () => {
    const old = { contentVersion: 2, questions: ['a'] };
    assert.equal(nextVersion(old, { contentVersion: 7 }, ['b']), 7);
    assert.equal(nextVersion(old, { contentVersion: 1 }, ['b']), 3);
  });
  await test('valid content is accepted', () => assert.deepEqual(readContent(dir).errors, []));
  await test('an answer the database cannot hold is refused', () => {
    const file = path.join(dir, 'math', 'times_tables.json');
    const saved = fs.readFileSync(file, 'utf8');
    const data = JSON.parse(saved);
    data.questions[0].answers = ['é'];
    fs.writeFileSync(file, JSON.stringify(data));
    assert.ok(readContent(dir).errors.some((e) => e.includes('unsupported character')));
    fs.writeFileSync(file, saved);
  });
  await test('index.json keeps its layout', () => {
    const text = '{ "id": "a", "questionCount": 1, "contentVersion": 1 },\r\n{ "id": "b", "questionCount": 1, "contentVersion": 1 }';
    assert.equal(
      updateIndexText(text, [{ id: 'b', questionCount: 9, contentVersion: 12 }]),
      '{ "id": "a", "questionCount": 1, "contentVersion": 1 },\r\n{ "id": "b", "questionCount": 9, "contentVersion": 12 }');
  });

  console.log('\nRoom clean-up');
  const now = Date.now();
  const hoursAgo = (h) => ({ meta: { createdAt: now - h * 3600 * 1000 } });
  const seedRooms = () => database.ref().set({
    rooms: { AAAAAA: hoursAgo(25), BBBBBB: hoursAgo(23), CCCCCC: { presence: { x: 1 } } },
    decks: { AAAAAA: { r: 1 }, BBBBBB: { r: 1 }, DDDDDD: { r: 1 } },
    answers: { AAAAAA: { r: 1 }, BBBBBB: { r: 1 } },
    keys: { AAAAAA: { q: 1 }, builtin_math_1: { q: 1 } },
  });
  await test('preview removes nothing', async () => {
    await seedRooms();
    const before = await val('/');
    const plan = await cleanRooms({ database, hours: 24, remove: false, now, log: quiet });
    assert.deepEqual(plan, { old: ['AAAAAA'], broken: ['CCCCCC'], leftovers: ['DDDDDD'] });
    assert.deepEqual(await val('/'), before);
  });
  await test('--delete removes old rooms and keeps recent ones and built-in keys', async () => {
    await seedRooms();
    await cleanRooms({ database, hours: 24, remove: true, now, log: quiet });
    const left = await val('/');
    assert.deepEqual(Object.keys(left.rooms), ['BBBBBB']);
    assert.deepEqual(Object.keys(left.decks), ['BBBBBB']);
    assert.deepEqual(Object.keys(left.answers), ['BBBBBB']);
    assert.deepEqual(Object.keys(left.keys), ['builtin_math_1']);
  });
  await test('an empty database is fine', () =>
    assert.deepEqual(planCleanup({ rooms: null, owners: [], now, hours: 24 }), { old: [], broken: [], leftovers: [] }));
  await test('--hours=48 is accepted, and 24 is the default', () => {
    assert.equal(readHours(['--hours=48']), 48);
    assert.equal(readHours([]), 24);
  });
  await test('--hours of 0, text or nothing is refused', () => {
    for (const bad of ['--hours=0', '--hours=abc', '--hours', '--hours=-5']) assert.throws(() => readHours([bad]));
  });

  await database.ref().set(null);
  fs.rmSync(dir, { recursive: true, force: true });
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error('Could not run the tests. Are the emulators running?\n', e.message);
  process.exit(1);
});
