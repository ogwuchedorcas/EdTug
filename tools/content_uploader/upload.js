// Publishes assets/content to Firestore.
//
//   npm run check    validate the content only (nothing is written)
//   npm run upload   validate, then publish to Firestore
//
// Nothing is written unless EVERY file passes validation.

const { validateQuestion: checkQuestion } = require('../../functions/lib/validate_question');
const fs = require('fs');
const path = require('path');
const { initializeApp, cert } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const CHECK_ONLY = process.argv.includes('--check');
const ROOT = path.join(__dirname, '..', '..');
const CONTENT_DIR = path.join(ROOT, 'assets', 'content');
const KEY_PATH = path.join(__dirname, 'serviceAccountKey.json');
const MAX_PACK_BYTES = 900 * 1024; // Firestore's limit is 1 MiB per document

const errors = [];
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
function packFile(topic) {
  const prefix = `${topic.subject}_`;
  const name = topic.id.startsWith(prefix)
    ? topic.id.slice(prefix.length)
    : topic.id;
  return path.join(CONTENT_DIR, topic.subject, `${name}.json`);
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

async function main() {
  // 1. Read and validate everything on disk first.
  const index = readJson(path.join(CONTENT_DIR, 'index.json'));
  validateIndex(index);

  const seenIds = new Set();
  const packs = [];
  for (const topic of index?.topics ?? []) {
    const file = packFile(topic);
    const where = rel(file);
    const data = readJson(file);
    if (!data) continue;
    if (!Array.isArray(data.questions) || data.questions.length === 0) {
      fail(`${where}: needs a non-empty "questions" list`);
      continue;
    }
    for (const q of data.questions) validateQuestion(q, topic, seenIds, where);
    packs.push({ topic, where, questions: data.questions });
  }

  if (errors.length > 0) {
    console.error(`\n${errors.length} problem(s) found. Nothing was uploaded:\n`);
    errors.forEach((e) => console.error(`  - ${e}`));
    process.exit(1);
  }
  console.log(`Checked ${packs.length} topics and ${seenIds.size} questions: all valid.`);
  if (CHECK_ONLY) return;

  // 2. Connect to Firestore as the admin.
  if (!fs.existsSync(KEY_PATH)) {
    console.error('\nserviceAccountKey.json was not found next to upload.js.');
    process.exit(1);
  }
  const key = require(KEY_PATH);
  initializeApp({ credential: cert(key) });
  const db = getFirestore();
  console.log(`Publishing to project: ${key.project_id}\n`);

  // 3. One pack document per topic. The version only goes up if the content changed.
  const publishedTopics = [];
  for (const { topic, where, questions } of packs) {
    const ref = db.collection('packs').doc(topic.id);
    const snap = await ref.get();
    const old = snap.exists ? snap.data() : null;

    let version;
    if (old && same(old.questions, questions)) {
      version = old.contentVersion;
      console.log(`  =  ${topic.id}: unchanged (version ${version})`);
    } else {
      version = (old?.contentVersion ?? 0) + 1;
      const pack = {
        topic: topic.id,
        contentVersion: version,
        questionCount: questions.length,
        questions,
      };
      const bytes = Buffer.byteLength(JSON.stringify(pack));
      if (bytes > MAX_PACK_BYTES) {
        console.error(`${topic.id} is ${Math.round(bytes / 1024)} KB, too big for one document.`);
        process.exit(1);
      }
      await ref.set(pack);
      console.log(`  ↑  ${topic.id}: ${questions.length} questions, now version ${version}`);
    }

    if (topic.questionCount !== questions.length) {
      console.warn(`     note: index.json says ${topic.questionCount} questions for ${topic.id}, ${where} has ${questions.length}`);
    }
    publishedTopics.push({ ...topic, questionCount: questions.length, contentVersion: version });
  }

  // 4. The index, with the real counts and versions filled in.
  await db.collection('content').doc('index').set({
    version: index.version ?? 1,
    subjects: index.subjects,
    topics: publishedTopics,
    updatedAt: FieldValue.serverTimestamp(),
  });
  console.log('\n  ↑  content/index updated');

  // 5. Warn about packs in Firestore that are no longer in index.json.
  const known = new Set(packs.map((p) => p.topic.id));
  for (const ref of await db.collection('packs').listDocuments()) {
    if (!known.has(ref.id)) {
      console.warn(`  !  packs/${ref.id} is in Firestore but not in index.json (left as is)`);
    }
  }
  console.log('\nDone.');
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});