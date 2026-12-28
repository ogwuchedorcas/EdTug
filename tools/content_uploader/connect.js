// Connects a script to the emulators (--emulator) or the real project (--real).
// One of them must be given, so nothing real is ever changed by accident.
const fs = require('fs');
const path = require('path');
const { initializeApp, cert } = require('firebase-admin/app');

const PROJECT = 'edtug-f46f0';
const DATABASE_URL = `https://${PROJECT}-default-rtdb.europe-west1.firebasedatabase.app`;
const KEY_PATH = path.join(__dirname, 'serviceAccountKey.json');
const EMULATORS = {
  FIRESTORE_EMULATOR_HOST: '127.0.0.1:8080',
  FIREBASE_DATABASE_EMULATOR_HOST: '127.0.0.1:9000',
};

function chooseTarget(argv) {
  const real = argv.includes('--real');
  if (real === argv.includes('--emulator')) {
    throw new Error('say where: --emulator (this PC) or --real (the real project).');
  }
  return real ? 'real' : 'emulator';
}

function connect(argv) {
  const real = chooseTarget(argv) === 'real';
  if (!real) {
    Object.assign(process.env, EMULATORS);
    console.log('Using the EMULATORS on this PC.\n');
    return { real, app: initializeApp({ projectId: PROJECT, databaseURL: DATABASE_URL }) };
  }
  // Leftover emulator settings would silently send half the data to this PC.
  for (const name of Object.keys(EMULATORS)) {
    if (process.env[name]) throw new Error(`${name} is set. Open a new terminal for --real.`);
  }
  if (!fs.existsSync(KEY_PATH)) throw new Error('serviceAccountKey.json was not found next to this script.');
  const key = JSON.parse(fs.readFileSync(KEY_PATH, 'utf8'));
  if (key.project_id !== PROJECT) throw new Error(`the service account key is for ${key.project_id}, not ${PROJECT}.`);
  console.log(`Using the REAL project: ${PROJECT}\n`);
  return { real, app: initializeApp({ credential: cert(key), databaseURL: DATABASE_URL }) };
}

module.exports = { chooseTarget, connect };
