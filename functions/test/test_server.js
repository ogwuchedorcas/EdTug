// Tests the quiz server over real HTTP, with the emulators and pretend AIs.
// Costs nothing. Start the emulators first:
//   firebase emulators:start --only auth,firestore
// Then: npm test
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
delete process.env.FIREBASE_SERVICE_ACCOUNT;

const http = require('http');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { createQuizMaker } = require('../lib/make_quiz');
const { createHandler, createDeleteHandler } = require('../lib/http_handler');
const { createServer, createAccountServer } = require('../lib/setup');
const { createAccountDeleter } = require('../lib/delete_account');
const fake = require('../lib/fake_ai');

initializeApp({ projectId: 'edtug-f46f0' });
const db = getFirestore();
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts';

let passed = 0;
let failed = 0;
function check(name, ok, detail) {
  if (ok) passed++; else failed++;
  console.log(`${ok ? 'PASS ' : 'FAIL '} ${name}${ok ? '' : `  -> ${JSON.stringify(detail)}`}`);
}

// Ten clear sentences: long enough, and good for the pretend AI.
const NOTES = [
  'Photosynthesis is the process plants use to turn sunlight, water and air into food.',
  'Chloroplasts contain a green pigment named chlorophyll, which absorbs light energy very well.',
  'Plants take in carbon dioxide from the air through small openings called stomata.',
  'Water is absorbed by the roots and travels up through the stem.',
  'Inside the chloroplasts, light energy splits water into hydrogen and oxygen.',
  'The oxygen made in this step is released into the open air.',
  'Hydrogen joins with carbon dioxide to build glucose, a simple plant sugar.',
  'Some of this glucose is used right away to help growth.',
  'Without any sunlight at all, photosynthesis soon slows down or stops.',
  'Most leaves are wide and flat so they can catch more light.',
  'Desert plants open their stomata at night to save precious water.',
  'Farmers grow crops in glass houses to control warmth and light.',
  'Trees store spare food in their roots during the cold winter.',
].join(' ');

async function post(url, body) {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ...body, returnSecureToken: true }),
  });
  return res.json();
}
let n = 0;
async function newPlayer() {
  const r = await post(`${AUTH}:signUp?key=fake`, {
    email: `t${Date.now()}_${n++}@example.com`, password: 'secret123',
  });
  return { token: r.idToken, uid: r.localId };
}

// Each test server gets its own fake day, so daily totals never mix.
let day = 0;
const nextDay = () => new Date(Date.UTC(2031, 0, 1 + day++));
const servers = [];
async function serve(options = {}) {
  const today = options.today ?? nextDay();
  const makeQuiz = createQuizMaker({
    db,
    verifyPass: (t) => getAuth().verifyIdToken(t),
    generateQuestions: options.ai ?? fake.generateQuestions,
    limits: options.limits,
    now: () => today,
  });
  return listen(createHandler(makeQuiz), today);
}
async function listen(handler, today) {
  const server = http.createServer(handler);
  servers.push(server);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = `http://127.0.0.1:${server.address().port}/`;
  const send = async (player, { body = NOTES, subject = 'science', name = 'Plants', headers = {}, method = 'POST' } = {}) => {
    const res = await fetch(url, {
      method,
      headers: {
        'Content-Type': 'application/octet-stream',
        ...(player ? { Authorization: `Bearer ${player.token}` } : {}),
        'X-Quiz-Subject': encodeURIComponent(subject),
        'X-Quiz-Name': encodeURIComponent(name),
        ...headers,
      },
      body: method === 'POST' ? body : undefined,
    });
    const json = await res.json();
    return { status: res.status, code: json.error?.code, message: json.error?.message, ...json };
  };
  const day_ = today?.toISOString().slice(0, 10);
  return {
    send,
    used: async (p) => (await db.doc(`users/${p.uid}/usage/${day_.slice(0, 7)}`).get()).data()?.sets ?? 0,
    total: async () => (await db.doc(`serverUsage/${day_}`).get()).data()?.aiCalls ?? 0,
  };
}
const aiError = (status) => async () => { throw Object.assign(new Error('ai'), { status }); };
const sets = async (p) => (await db.collection(`users/${p.uid}/sets`).get()).docs;

async function main() {
  await db.recursiveDelete(db.collection('serverUsage')); // emulator only

  console.log('\n-- A good quiz, and who may ask');
  {
    const s = await serve();
    const p = await newPlayer();
    const r = await s.send(p, { name: 'Plants 🌱 & étude' });
    check('good notes make a quiz', r.status === 200 && r.questionCount >= 5, r);
    const saved = (await sets(p))[0]?.data();
    check('it is saved under the player, name intact',
      saved?.name === 'Plants 🌱 & étude' && saved.questions.length === r.questionCount
        && saved.subject === 'science' && saved.source === 'ai', saved?.name);
    check('one ticket is used', await s.used(p) === 1);

    check('no pass is refused', (await s.send(null)).code === 'unauthenticated');
    check('a made-up pass is refused', (await s.send({ token: 'nonsense' })).code === 'unauthenticated');

    const guest = await post(`${AUTH}:signUp?key=fake`, {});
    check('a guest is refused', (await s.send({ token: guest.idToken })).code === 'google-required');
    const google = encodeURIComponent(JSON.stringify({
      sub: `g${Date.now()}`, email: `g${Date.now()}@example.com`, email_verified: true,
    }));
    const linked = await post(`${AUTH}:signInWithIdp?key=fake`, {
      idToken: guest.idToken, requestUri: 'http://localhost',
      postBody: `id_token=${google}&providerId=google.com`,
    });
    const refreshed = await (await fetch('http://127.0.0.1:9099/securetoken.googleapis.com/v1/token?key=fake', {
      method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: `grant_type=refresh_token&refresh_token=${linked.refreshToken}`,
    })).json();
    check('linking keeps the same account', linked.localId === guest.localId, linked);
    check('the same guest is accepted after linking Google',
      (await s.send({ token: linked.idToken })).status === 200);
    check('and after the pass is renewed',
      (await s.send({ token: refreshed.id_token })).status === 200, refreshed);
  }

  console.log('\n-- Bad requests never use a ticket');
  {
    const s = await serve();
    const p = await newPlayer();
    const bad = async (label, code, options) => {
      const r = await s.send(p, options);
      check(label, r.code === code, r);
    };
    await bad('too short', 'bad-notes', { body: 'Too short.' });
    await bad('empty', 'bad-notes', { body: '' });
    await bad('too long', 'bad-notes', { body: `${NOTES} `.repeat(70) });
    await bad('over 4 MB', 'bad-notes', { body: Buffer.alloc(4 * 1024 * 1024 + 1, 'a') });
    await bad('a broken PDF', 'bad-notes', { body: '%PDF-1.4 not really' });
    await bad('odd subject', 'bad-request', { subject: 'users/../x' });
    await bad('empty name', 'bad-request', { name: '  ' });
    await bad('name of 61 letters', 'bad-request', { name: 'a'.repeat(61) });
    await bad('damaged header', 'bad-request', { headers: { 'X-Quiz-Name': '%E0%A4%A' } });
    await bad('wrong body type', 'bad-request', { headers: { 'Content-Type': 'application/json' } });
    await bad('GET', 'bad-request', { method: 'GET' });
    check('no ticket used, AI never called', await s.used(p) === 0 && await s.total() === 0);
    const exact = Buffer.alloc(4 * 1024 * 1024, ' ');
    exact.write(NOTES);
    const started = Date.now();
    check('exactly 4 MB, mostly spaces, is accepted', (await s.send(p, { body: exact })).status === 200);
    check('and read quickly', Date.now() - started < 10000, Date.now() - started);
    check('a 60-letter name is accepted', (await s.send(p, { name: 'a'.repeat(60) })).status === 200);
  }

  console.log('\n-- Failures give the ticket back');
  {
    const failing = async (label, ai, code, limits) => {
      const s = await serve({ ai, limits });
      const p = await newPlayer();
      const r = await s.send(p);
      check(`${label}: says ${code}`, r.code === code, r);
      check(`${label}: ticket returned, nothing saved, AI call counted`,
        await s.used(p) === 0 && (await sets(p)).length === 0 && await s.total() === 1,
        [await s.used(p), await s.total()]);
    };
    await failing('AI crashes', aiError(500), 'internal');
    await failing('AI balance empty', aiError(402), 'unavailable');
    await failing('AI limit reached', aiError(429), 'unavailable');
    await failing('too few questions', async (a) => (await fake.generateQuestions(a)).slice(0, 4), 'too-few-questions');
    await failing('hidden instruction', async (a) =>
      (await fake.generateQuestions(a)).map((q, i) => ({ ...q, question: `Banana question ${i}?` })), 'too-few-questions');

    let stopped = false;
    const started = Date.now();
    await failing('AI hangs', ({ signal }) => new Promise(() => {
      signal.addEventListener('abort', () => { stopped = true; });
    }), 'timed-out', { aiTimeoutMs: 300 });
    check('the hanging AI call was told to stop, in good time', stopped && Date.now() - started < 10000);

    // The answer arrives after the time limit: it must not be saved.
    const s = await serve({
      limits: { aiTimeoutMs: 200 },
      ai: (a) => new Promise((r) => setTimeout(() => r(fake.generateQuestions(a)), 600)),
    });
    const p = await newPlayer();
    await s.send(p);
    await new Promise((r) => setTimeout(r, 900));
    check('a late answer is not saved', (await sets(p)).length === 0 && await s.used(p) === 0);
  }

  console.log('\n-- Limits');
  {
    const s = await serve();
    const p = await newPlayer();
    const five = await Promise.all([1, 2, 3, 4, 5].map(() => s.send(p)));
    check('five taps at once: exactly 3 work', five.filter((r) => r.status === 200).length === 3,
      five.map((r) => r.code ?? r.status));
    check('the others say the free quizzes are used up',
      five.filter((r) => r.code === 'quota-used-up').length === 2);

    const small = await serve({ limits: { aiCallsPerDay: 2 } });
    const [a, b, c] = [await newPlayer(), await newPlayer(), await newPlayer()];
    check('daily total: first two players work',
      (await small.send(a)).status === 200 && (await small.send(b)).status === 200);
    check('daily total: the third is told to come back', (await small.send(c)).code === 'unavailable');
    check('daily total: the third keeps the ticket', await small.used(c) === 0);

    const today = nextDay();
    const broken = await serve({ today, ai: aiError(500), limits: { triesPerPlayerPerDay: 2 } });
    const q = await newPlayer();
    await broken.send(q); await broken.send(q);
    check('a player who fails too often is stopped for the day', (await broken.send(q)).code === 'unavailable');
    check('but another player is not', (await broken.send(await newPlayer())).code === 'internal');
    const tomorrow = await serve({ today: nextDay(), limits: { triesPerPlayerPerDay: 2 } });
    check('and the next day they can try again', (await tomorrow.send(q)).status === 200);
  }

  console.log('\n-- Settings and privacy');
  {
    const throws = (env) => { try { createServer(env); return null; } catch (e) { return e.message; } };
    check('the pretend AI refuses to run outside the emulators', /emulators/.test(throws({ QUIZ_AI: 'fake' }) ?? ''));
    check('a daily limit that is not a number is refused', /DAILY_AI_LIMIT/.test(throws({ DAILY_AI_LIMIT: 'lots' }) ?? ''));
    const real = await listen(createServer({ ...process.env, QUIZ_AI: 'fake' }));
    const p = await newPlayer();
    check('the server works with its real wiring', (await real.send(p)).status === 200);

    const logs = [];
    const original = console.error;
    console.error = (...a) => logs.push(a.join(' '));
    const s = await serve({ ai: async () => { throw new Error(NOTES); } });
    await s.send(p);
    await s.send({ token: 'secret-pass-value' });
    console.error = original;
    check('failures are logged, without notes or passes',
      logs.length >= 2 && !/Photosynthesis|secret-pass/.test(logs.join('\n')), logs);
  }

  console.log('\n-- Deleting an account');
  {
    const quiz = await serve();
    const door = await listen(createAccountServer());
    const [gone, other] = [await newPlayer(), await newPlayer()];
    for (const p of [gone, other]) {
      await db.doc(`users/${p.uid}`).set({ nickname: 'Sam' });
      await db.doc(`users/${p.uid}/progress/study`).set({ streak: 3 });
      await quiz.send(p);
    }
    const left = async (p) => (await Promise.all([
      db.doc(`users/${p.uid}`).get(),
      ...['progress', 'sets', 'usage'].map((c) => db.collection(`users/${p.uid}/${c}`).get()),
    ])).filter((s) => s.exists ?? !s.empty).length;
    const signIn = (p) => getAuth().getUser(p.uid).then(() => true, () => false);

    check('nobody is deleted without a pass', (await door.send(null)).status === 401);
    check('nor with a made-up pass', (await door.send({ token: 'nonsense' })).status === 401);
    check('nor by just opening the address', (await door.send(gone, { method: 'GET' })).status === 405);
    check('everything is still there', await left(gone) === 4 && await signIn(gone));

    check('a player can delete themselves', (await door.send(gone)).status === 200);
    check('all their data is gone', await left(gone) === 0);
    check('their sign-in is gone', !(await signIn(gone)));
    check('the other player kept everything', await left(other) === 4 && await signIn(other));
    check('trying again is not an error', (await door.send(gone)).status === 200);

    let broken = true;
    const shaky = await listen(createDeleteHandler(createAccountDeleter({
      db,
      verifyPass: (t) => getAuth().verifyIdToken(t),
      deleteUser: async (uid) => {
        if (broken) throw new Error('down');
        return getAuth().deleteUser(uid);
      },
    })));
    check('a failure half-way is reported', (await shaky.send(other)).status === 500);
    broken = false;
    check('and a second try finishes the job',
      (await shaky.send(other)).status === 200 && !(await signIn(other)));
  }

  servers.forEach((s) => { s.closeAllConnections(); s.close(); });
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}
main().catch((e) => { console.error(e); process.exit(1); });
