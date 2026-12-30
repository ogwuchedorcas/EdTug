// Connects the recipe to the real Firebase project and the chosen AI, using
// settings the host provides. Secrets are only ever read from there.
//   FIREBASE_SERVICE_ACCOUNT  the Firebase key (JSON). Not needed on Firebase
//                             itself or with the emulators.
//   ANTHROPIC_API_KEY         the Claude key.
//   DAILY_AI_LIMIT            optional: AI calls allowed per day in total.
//   QUIZ_AI=fake              the pretend AI. Emulators only.

const { initializeApp, getApps, cert } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { createQuizMaker, DEFAULT_LIMITS } = require('./make_quiz');
const { createAccountDeleter } = require('./delete_account');
const { createHandler, createDeleteHandler } = require('./http_handler');

const PROJECT_ID = 'edtug-f46f0';

function firebaseOptions(env) {
  if (!env.FIREBASE_SERVICE_ACCOUNT) return { projectId: PROJECT_ID };
  let key;
  try {
    key = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  } catch {
    // The original error can quote part of the key, so it is not passed on.
    throw new Error('FIREBASE_SERVICE_ACCOUNT is not valid JSON');
  }
  return { projectId: PROJECT_ID, credential: cert(key) };
}

function chooseAi(env) {
  if (env.QUIZ_AI === 'fake') {
    if (!env.FIRESTORE_EMULATOR_HOST) {
      throw new Error('The pretend AI only works with the emulators');
    }
    return require('./fake_ai').generateQuestions;
  }
  return require('./claude_ai').generateQuestions;
}

function dailyLimit(env) {
  const wanted = Number(env.DAILY_AI_LIMIT || DEFAULT_LIMITS.aiCallsPerDay);
  if (!Number.isInteger(wanted) || wanted < 0) {
    throw new Error('DAILY_AI_LIMIT must be a whole number');
  }
  return wanted;
}

function connect(env) {
  if (getApps().length === 0) initializeApp(firebaseOptions(env));
}

function createServer(env = process.env) {
  connect(env);
  return createHandler(createQuizMaker({
    db: getFirestore(),
    verifyPass: (token) => getAuth().verifyIdToken(token),
    generateQuestions: chooseAi(env),
    limits: { aiCallsPerDay: dailyLimit(env) },
  }));
}

function createAccountServer(env = process.env) {
  connect(env);
  return createDeleteHandler(createAccountDeleter({
    db: getFirestore(),
    verifyPass: (token) => getAuth().verifyIdToken(token),
    deleteUser: (uid) => getAuth().deleteUser(uid),
  }));
}

module.exports = { createServer, createAccountServer };
