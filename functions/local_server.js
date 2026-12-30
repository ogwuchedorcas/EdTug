// Runs the quiz server on this PC, against the Firebase EMULATORS and the
// pretend AI. Costs nothing and never touches the real project.
//   1. firebase emulators:start --only auth,firestore
//   2. npm run local
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
process.env.QUIZ_AI = 'fake';
delete process.env.FIREBASE_SERVICE_ACCOUNT;

const http = require('http');
const PORT = 3001; // the app's emulator mode uses this too

// Listens on this PC only. The virtual phone reaches it as 10.0.2.2.
const makeQuiz = require('./api/generate-quiz');
const deleteAccount = require('./api/delete-account');
const door = (req, res) => (req.url === '/api/delete-account' ? deleteAccount : makeQuiz)(req, res);
http.createServer(door).listen(PORT, '127.0.0.1', () => {
  console.log(`Quiz server (pretend AI) on http://127.0.0.1:${PORT}/api/generate-quiz`);
});
