// Batch 3: does the Admin SDK bypass the rules? And which emulator "namespace" is which?
// Start the emulators first:  firebase emulators:start --only auth,functions,firestore,database

// Must be set BEFORE the Admin SDK is used. No "http://" in front.
process.env.FIREBASE_DATABASE_EMULATOR_HOST = '127.0.0.1:9000';

const fs = require('fs');
const path = require('path');
const { initializeApp } = require('firebase-admin/app');
const { getDatabaseWithUrl } = require('firebase-admin/database');const {
  initializeTestEnvironment,
  assertFails,
} = require('@firebase/rules-unit-testing');

// Batch 2's rules: clients may NOT write under "keys".
const RULES = fs.readFileSync(path.join(__dirname, 'lab2.rules.json'), 'utf8');

async function main() {
  const testEnv = await initializeTestEnvironment({
    projectId: 'demo-edtug-lab',
    database: { rules: RULES, host: '127.0.0.1', port: 9000 },
  });
  await testEnv.clearDatabase();
  const alice = testEnv.authenticatedContext('alice').database();

  console.log('1. A normal player cannot write a key');
  try {
    await assertFails(alice.ref('keys/r1/q9').set(5));
    console.log('  PASS Alice was refused');
  } catch (e) {
    console.log('  FAIL Alice was NOT refused ->', String(e.message).split('\n')[0]);
  }

  console.log('\n2. The Admin SDK writes the same place');
  const candidates = {
    'demo-edtug-lab-default-rtdb': 'https://demo-edtug-lab-default-rtdb.firebaseio.com',
    'demo-edtug-lab': 'https://demo-edtug-lab.firebaseio.com',
  };
  for (const [name, url] of Object.entries(candidates)) {
    try {
           const app = initializeApp(
        { projectId: 'demo-edtug-lab', databaseURL: url },
        name,
      );
      await getDatabaseWithUrl(url, app).ref('keys/r1/q9').set(5);

      // Can the test library (rules switched off) see what the Admin SDK wrote?
      let seen = null;
      await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const snap = await ctx.database().ref('keys/r1/q9').get();
        seen = snap.val();
      });
      console.log(`  admin wrote under "${name}" -> test library sees: ${seen}`);
      await testEnv.clearDatabase();
    } catch (e) {
      console.log(`  admin under "${name}" FAILED ->`, String(e.message).split('\n')[0]);
    }
  }

  await testEnv.cleanup();
  process.exit(0);
}

main().catch((e) => {
  console.error('Could not run. Is the database emulator running on port 9000?\n', e);
  process.exit(1);
});