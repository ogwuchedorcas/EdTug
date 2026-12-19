// Writes the sealed answer keys for built-in topics into the Realtime Database.
//   keys/builtin_{topicId}_{contentVersion}/{questionId}
// Admin SDK bypasses the rules. Refuses to run unless pointed at the EMULATOR.
//
// PowerShell, from tools\content_uploader, with the Firebase emulators running:
//   $env:FIREBASE_DATABASE_EMULATOR_HOST = "127.0.0.1:9000"
//   node upload_keys.js          (add --dry to only check)

const fs = require('fs');
const path = require('path');
const { initializeApp } = require('firebase-admin/app');
const { getDatabaseWithUrl } = require('firebase-admin/database');
const { validateQuestion } = require('../../functions/lib/validate_question');
const { buildKey } = require('./keys');

const DB_URL = 'https://edtug-f46f0-default-rtdb.europe-west1.firebasedatabase.app';
const DRY = process.argv.includes('--dry');
const ROOT = path.join(__dirname, '..', '..');
const CONTENT_DIR = path.join(ROOT, 'assets', 'content');
const ID_OK = /^[a-zA-Z0-9_-]{1,40}$/; // same pattern as the database rules

if (!DRY && !process.env.FIREBASE_DATABASE_EMULATOR_HOST) {
  console.error('FIREBASE_DATABASE_EMULATOR_HOST is not set. Until Phase 9 this script only writes to the emulator.');
  process.exit(1);
}

const errors = [];
const fail = (m) => errors.push(m);

function readJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    fail(`${path.relative(ROOT, file)}: ${e.message}`);
    return null;
  }
}

// math_add_subtract -> assets/content/math/add_subtract.json (same as upload.js)
function packFile(topic) {
  const prefix = `${topic.subject}_`;
  const name = topic.id.startsWith(prefix) ? topic.id.slice(prefix.length) : topic.id;
  return path.join(CONTENT_DIR, topic.subject, `${name}.json`);
}

async function main() {
  const index = readJson(path.join(CONTENT_DIR, 'index.json'));
  if (!index) { errors.forEach((e) => console.error('  -', e)); process.exit(1); }

  const drawers = []; // { name, keys: {questionId: key}, count }
  const seenDrawers = new Set();

  for (const topic of index.topics ?? []) {
    const where = path.relative(ROOT, packFile(topic));
    if (!ID_OK.test(topic.id)) fail(`${where}: topic id "${topic.id}" is not allowed in the database`);
    if (!Number.isInteger(topic.contentVersion) || topic.contentVersion < 1 || topic.contentVersion > 999999) {
      fail(`${where}: contentVersion must be a whole number from 1 to 999999`);
      continue;
    }
    const data = readJson(packFile(topic));
    if (!data) continue;
    if (!Array.isArray(data.questions) || data.questions.length === 0) {
      fail(`${where}: needs a non-empty "questions" list`);
      continue;
    }

    const name = `builtin_${topic.id}_${topic.contentVersion}`;
    if (seenDrawers.has(name)) fail(`${where}: two topics would share the drawer "${name}"`);
    seenDrawers.add(name);

    const keys = {};
    for (const q of data.questions) {
      if (!ID_OK.test(String(q?.id))) { fail(`${where}: question id "${q?.id}" is not allowed in the database`); continue; }
      if (keys[q.id]) { fail(`${where}: duplicate question id "${q.id}"`); continue; }
      for (const p of validateQuestion(q, topic)) fail(`${where}: question "${q.id}" ${p}`);
      const built = buildKey(q);
      if (built.problems) {
        built.problems.forEach((p) => fail(`${where}: question "${q.id}" ${p}`));
        continue;
      }
      keys[q.id] = built.key;
    }
    drawers.push({ name, keys, count: Object.keys(keys).length });
  }

  if (errors.length > 0) {
    console.error(`\n${errors.length} problem(s) found. Nothing was written:\n`);
    errors.forEach((e) => console.error(`  - ${e}`));
    process.exit(1);
  }
  const total = drawers.reduce((n, d) => n + d.count, 0);
  console.log(`Checked ${drawers.length} topics and ${total} keys: all valid.`);
  if (DRY) return;

  initializeApp({ projectId: 'edtug-f46f0' });
  const db = getDatabaseWithUrl(DB_URL);
  for (const d of drawers) {
    await db.ref(`keys/${d.name}`).set(d.keys); // replaces the whole drawer
    const back = await db.ref(`keys/${d.name}`).get();
    const n = Object.keys(back.val() ?? {}).length;
    console.log(`  ↑  keys/${d.name}: wrote ${d.count}, read back ${n}${n === d.count ? '' : '  <-- MISMATCH'}`);
  }
  console.log('\nDone.');
  process.exit(0);
}

main().catch((e) => { console.error(e); process.exit(1); });