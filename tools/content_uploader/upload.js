// Publishes assets/content: the questions to Firestore AND their sealed answer
// keys to the Realtime Database, always under the same version number.
//
//   npm run check             validate the content only (nothing is written)
//   npm run upload:emulator   publish to the emulators on this PC
//   npm run upload:real       publish to the REAL project
//
// Nothing is written unless EVERY file passes validation. When a topic's
// questions change, its version goes up. Order matters: keys first, then the
// questions, then the index, so phones never see a version that has no keys.
// Last, the version is written back to index.json, which is also packed inside
// the app as its offline copy. Stopped half way? Just run it again.

const { validateQuestion: checkQuestion } = require('../../functions/lib/validate_question');
const fs = require('fs');
const path = require('path');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');
const { getDatabase } = require('firebase-admin/database');
const { buildKey } = require('./keys');
const { connect } = require('./connect');

const ROOT = path.join(__dirname, '..', '..');
const CONTENT_DIR = path.join(ROOT, 'assets', 'content');
const ID_OK = /^[a-zA-Z0-9_-]{1,40}$/; // same pattern as the database rules
const MAX_VERSION = 999999; // the database rules allow 6 digits
const MAX_PACK_BYTES = 900 * 1024; // Firestore's limit is 1 MiB per document

let errors = [];
const fail = (message) => errors.push(message);
const rel = (file) => path.relative(ROOT, file);

const isText = (v) => typeof v === 'string' && v.trim().length > 0;
const isHexColor = (v) => typeof v === 'string' && /^#[0-9a-fA-F]{6}$/.test(v);

function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    fail(`${rel(file)}: ${e.message}`);
    return null;
  }
}

// Same file convention as the app: math_add_subtract -> math/add_subtract.json
function packFile(contentDir, topic) {
  const prefix = `${topic.subject}_`;
  const name = topic.id.startsWith(prefix)
    ? topic.id.slice(prefix.length)
    : topic.id;
  return path.join(contentDir, topic.subject, `${name}.json`);
}

function validateIndex(index) {
  if (!index) return;

  const subjectIds = new Set();
  for (const s of index.subjects ?? []) {
    if (!isText(s.id)) { fail('A subject has no id'); continue; }
    if (subjectIds.has(s.id)) fail(`Duplicate subject id "${s.id}"`);
    subjectIds.add(s.id);
    if (!isText(s.name)) fail(`Subject "${s.id}" needs a name`);
    if (!Number.isInteger(s.order)) fail(`Subject "${s.id}" needs an integer order`);
    if (!isText(s.iconKey)) fail(`Subject "${s.id}" needs an iconKey`);
    if (!isHexColor(s.color)) fail(`Subject "${s.id}" needs a color like "#FFA630"`);
  }

  const topicIds = new Set();
  for (const t of index.topics ?? []) {
    if (!isText(t.id)) { fail('A topic has no id'); continue; }
    if (topicIds.has(t.id)) fail(`Duplicate topic id "${t.id}"`);
    topicIds.add(t.id);
    if (!ID_OK.test(t.id)) fail(`Topic id "${t.id}" is not allowed in the database`);
    if (!Number.isInteger(t.contentVersion) || t.contentVersion < 1 || t.contentVersion > MAX_VERSION) {
      fail(`Topic "${t.id}" needs a contentVersion from 1 to ${MAX_VERSION}`);
    }
    if (!subjectIds.has(t.subject)) {
      fail(`Topic "${t.id}" points to unknown subject "${t.subject}"`);
    }
    if (!isText(t.name)) fail(`Topic "${t.id}" needs a name`);
    if (!Number.isInteger(t.order)) fail(`Topic "${t.id}" needs an integer order`);
  }
}

function validateQuestion(q, topic, seenIds, where) {
  if (q && isText(q.id)) {
    if (seenIds.has(q.id)) fail(`${where}: question "${q.id}" has an id used elsewhere`);
    seenIds.add(q.id);
  }
  for (const problem of checkQuestion(q, topic)) {
    fail(`${where}: question "${q?.id}" ${problem}`);
  }
}

// Sorts keys so two copies of the same data compare as equal, because
// Firestore doesn't keep the order of keys inside a map.
function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') {
    return Object.fromEntries(
      Object.keys(value).sort().map((k) => [k, canonical(value[k])])
    );
  }
  return value;
}
const same = (a, b) => JSON.stringify(canonical(a)) === JSON.stringify(canonical(b));

// Reads and checks everything on disk. Returns { index, packs, errors }.
function readContent(contentDir) {
  errors = [];
  const index = readJson(path.join(contentDir, 'index.json'));
  validateIndex(index);

  const seenIds = new Set();
  const packs = [];
  for (const topic of index?.topics ?? []) {
    const file = packFile(contentDir, topic);
    const where = rel(file);
    const data = readJson(file);
    if (!data) continue;
    if (!Array.isArray(data.questions) || data.questions.length === 0) {
      fail(`${where}: needs a non-empty "questions" list`);
      continue;
    }
    const keys = {};
    for (const q of data.questions) {
      validateQuestion(q, topic, seenIds, where);
      if (!ID_OK.test(String(q?.id))) {
        fail(`${where}: question id "${q?.id}" is not allowed in the database`);
        continue;
      }
      const built = buildKey(q);
      for (const p of built.problems ?? []) fail(`${where}: question "${q.id}" ${p}`);
      keys[q.id] = built.key;
    }
    const bytes = Buffer.byteLength(JSON.stringify(data.questions)) + 1024;
    if (bytes > MAX_PACK_BYTES) {
      fail(`${where}: ${Math.round(bytes / 1024)} KB is too big for one document`);
    }
    packs.push({ topic, questions: data.questions, keys });
  }
  return { index, packs, errors, questionCount: seenIds.size };
}

// The version to publish. `old` is the published pack, or null.
function nextVersion(old, topic, questions) {
  if (!old) return topic.contentVersion;
  if (same(old.questions, questions)) return old.contentVersion;
  return Math.max(old.contentVersion + 1, topic.contentVersion);
}

// Puts the published versions and counts into index.json, keeping its layout.
function updateIndexText(text, topics) {
  for (const t of topics) {
    for (const field of ['questionCount', 'contentVersion']) {
      const spot = new RegExp(`("id":\\s*"${t.id}"[^}]*?"${field}":\\s*)\\d+`);
      if (!spot.test(text)) throw new Error(`index.json: no ${field} found for ${t.id}`);
      text = text.replace(spot, `$1${t[field]}`);
    }
  }
  return text;
}

async function publish({ firestore, database, contentDir, content, log = console.log }) {
  const { index, packs } = content;
  const published = [];
  for (const { topic, questions, keys } of packs) {
    const ref = firestore.collection('packs').doc(topic.id);
    const snap = await ref.get();
    const old = snap.exists ? snap.data() : null;
    const version = nextVersion(old, topic, questions);
    if (version > MAX_VERSION) throw new Error(`${topic.id}: version ${version} is too high`);

    // 1. The keys. Also repairs a missing or damaged drawer of an unchanged topic.
    const drawer = database.ref(`keys/builtin_${topic.id}_${version}`);
    if (same((await drawer.get()).val(), keys)) {
      log(`  =  ${topic.id}: answer keys already there (version ${version})`);
    } else {
      await drawer.set(keys);
      if (!same((await drawer.get()).val(), keys)) {
        throw new Error(`${topic.id}: the answer keys did not arrive correctly`);
      }
      log(`  ↑  ${topic.id}: ${Object.keys(keys).length} answer keys, version ${version}`);
    }

    // 2. The questions.
    if (old && old.contentVersion === version) {
      log(`  =  ${topic.id}: questions unchanged (version ${version})`);
    } else {
      await ref.set({
        topic: topic.id,
        contentVersion: version,
        questionCount: questions.length,
        questions,
      });
      log(`  ↑  ${topic.id}: ${questions.length} questions, now version ${version}`);
    }
    published.push({ ...topic, questionCount: questions.length, contentVersion: version });
  }

  // 3. The index: only now do phones start looking for the new versions.
  await firestore.collection('content').doc('index').set({
    version: index.version ?? 1,
    subjects: index.subjects,
    topics: published,
    updatedAt: FieldValue.serverTimestamp(),
  });
  log('\n  ↑  content/index updated');

  // 4. Warn about packs in Firestore that are no longer in index.json.
  const known = new Set(packs.map((p) => p.topic.id));
  for (const ref of await firestore.collection('packs').listDocuments()) {
    if (!known.has(ref.id)) {
      log(`  !  packs/${ref.id} is in Firestore but not in index.json (left as is)`);
    }
  }

  // 5. The copy packed inside the app.
  if (contentDir) {
    const file = path.join(contentDir, 'index.json');
    const before = fs.readFileSync(file, 'utf8');
    const after = updateIndexText(before, published);
    if (after !== before) {
      fs.writeFileSync(file, after);
      log('  ↑  index.json on this PC updated to match (commit it, and rebuild the app)');
    }
  }
  return published;
}

async function main() {
  const content = readContent(CONTENT_DIR);
  if (content.errors.length > 0) {
    console.error(`\n${content.errors.length} problem(s) found. Nothing was uploaded:\n`);
    content.errors.forEach((e) => console.error(`  - ${e}`));
    process.exit(1);
  }
  console.log(`Checked ${content.packs.length} topics and ${content.questionCount} questions: all valid.`);
  if (process.argv.includes('--check')) return;

  const { app, real } = connect(process.argv);
  await publish({
    firestore: getFirestore(app),
    database: getDatabase(app),
    content,
    // Versions on the emulators are only practice: keep them out of the app.
    contentDir: real ? CONTENT_DIR : null,
  });
  console.log('\nDone.');
  process.exit(0);
}

if (require.main === module) {
  main().catch((e) => {
    console.error('\nFAILED:', e.message);
    process.exit(1);
  });
}

module.exports = { readContent, nextVersion, updateIndexText, publish };
