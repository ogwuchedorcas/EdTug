// The whole recipe: check the player, read the notes, take a ticket, ask the
// AI, check the questions, save the quiz. It knows nothing about Vercel or
// Firebase Functions, so it can run on any host.

const { FieldValue } = require('firebase-admin/firestore');
const { MIN_WORDS, countWords, targetCount, buildPrompt } = require('./build_prompt');
const { sanitizeGenerated } = require('./sanitize_generated');
const { findRepeatedEdge } = require('./check_repetition');
const { ExtractError, extractNotes } = require('./extract_text');
const { QuizError } = require('./quiz_error');

// Limits live here, in one place, so they are easy to change.
const DEFAULT_LIMITS = {
  freeSetsPerMonth: 3,     // per player; given back when a quiz fails
  triesPerPlayerPerDay: 10, // failed tries cost AI money too
  aiCallsPerDay: 50,       // everyone together: the most one day can cost
  maxNotesChars: 60000,    // about 15k tokens
  minKept: 5,              // fewer good questions than this: fail and refund
  aiTimeoutMs: 100000,     // must stay below the host's own cut-off (vercel.json)
};

const TOO_FEW = 'We could not make enough good questions from these notes. ' +
  'Your free quiz was not used up.';
const RESTING = 'The quiz maker is taking a break. Please try again later. ' +
  'Your free quiz was not used up.';

// A guest who has just linked Google can keep a pass that still says
// "anonymous", but the linked Google account is listed in `identities`.
function isGuest(pass) {
  const identities = Object.keys(pass.firebase?.identities ?? {});
  return pass.firebase?.sign_in_provider === 'anonymous' && identities.length === 0;
}

// Rejects after `ms`, and tells the AI call to stop. Without this the host
// would cut us off before we could give the ticket back.
async function withTimeLimit(ms, work) {
  const stop = new AbortController();
  let timer;
  const limit = new Promise((_, reject) => {
    timer = setTimeout(() => {
      reject(new QuizError('timed-out',
        'This is taking too long. Please try again. Your free quiz was not used up.'));
      stop.abort();
    }, ms);
  });
  try {
    return await Promise.race([work(stop.signal), limit]);
  } finally {
    clearTimeout(timer);
  }
}

// `verifyPass(token)` returns the decoded sign-in pass, or throws.
// `generateQuestions({prompt, notesText, ask, signal})` is the AI.
function createQuizMaker({ db, verifyPass, generateQuestions, limits: changes = {}, now = () => new Date() }) {
  const limits = { ...DEFAULT_LIMITS, ...changes };

  // One transaction, so simultaneous taps can't slip past a limit.
  async function takeTicket(uid) {
    const day = now().toISOString().slice(0, 10); // e.g. "2026-12-28"
    const usageRef = db.doc(`users/${uid}/usage/${day.slice(0, 7)}`);
    // No security rule mentions serverUsage, so no app can read or change it.
    const totalRef = db.doc(`serverUsage/${day}`);

    await db.runTransaction(async (tx) => {
      const [usageSnap, totalSnap] = await Promise.all([tx.get(usageRef), tx.get(totalRef)]);
      const usage = usageSnap.data() ?? {};
      const used = usage.sets ?? 0;
      const triesToday = usage.triesDay === day ? (usage.tries ?? 0) : 0;
      const total = totalSnap.data()?.aiCalls ?? 0;

      if (used >= limits.freeSetsPerMonth) {
        throw new QuizError('quota-used-up', 'You have used this month\'s free quizzes.');
      }
      if (triesToday >= limits.triesPerPlayerPerDay) {
        throw new QuizError('unavailable',
          'That was a lot of tries for one day. Please try again tomorrow.');
      }
      if (total >= limits.aiCallsPerDay) {
        console.error('make_quiz: DAILY AI LIMIT reached', total);
        throw new QuizError('unavailable', RESTING);
      }
      tx.set(usageRef, { sets: used + 1, triesDay: day, tries: triesToday + 1 }, { merge: true });
      tx.set(totalRef, { aiCalls: total + 1 }, { merge: true });
    });
    return usageRef;
  }

  // Gives back the player's ticket only. The daily counts stay, because the
  // AI may already have charged us for the try.
  async function refund(usageRef) {
    for (let attempt = 1; attempt <= 2; attempt++) {
      try {
        await usageRef.set({ sets: FieldValue.increment(-1) }, { merge: true });
        return;
      } catch (e) {
        console.error('make_quiz: refund failed, attempt', attempt, e.code ?? e.name);
      }
    }
  }

  return async function makeQuiz({ token, fileBytes, subject, setName }) {
    // 1. Who is asking?
    if (!token) throw new QuizError('unauthenticated', 'Please sign in first.');
    let pass;
    try {
      pass = await verifyPass(token);
    } catch (e) {
      console.error('make_quiz: pass refused', e.code ?? e.name);
      throw new QuizError('unauthenticated', 'Please sign in again.');
    }
    if (isGuest(pass)) {
      throw new QuizError('google-required', 'Sign in with Google to upload notes.');
    }
    const uid = pass.uid;

    // 2. Is the request sensible? Nothing is charged yet.
    const name = String(setName ?? '').trim();
    if (name.length < 1 || name.length > 60) {
      throw new QuizError('bad-request', 'The set name must be 1 to 60 characters.');
    }
    if (!/^[a-z0-9_-]{1,40}$/.test(String(subject ?? ''))) {
      throw new QuizError('bad-request', 'Invalid subject.');
    }

    // 3. Read the file. It lives in memory only and is never stored.
    let notesText;
    try {
      ({ text: notesText } = await extractNotes(fileBytes));
    } catch (e) {
      if (e instanceof ExtractError) throw new QuizError('bad-notes', e.message);
      console.error('make_quiz: extractNotes failed', e.name); // never log file contents
      throw new QuizError('bad-notes', 'We could not read this file. Please try another.');
    }
    if (notesText.length > limits.maxNotesChars) {
      throw new QuizError('bad-notes', 'These notes are too long. Try one chapter at a time.');
    }
    if (countWords(notesText) < MIN_WORDS) {
      throw new QuizError('bad-notes',
        `These notes are too short to build a quiz. Try at least ${MIN_WORDS} words.`);
    }

    // 4. Take a ticket. From here on, every failure gives it back.
    const usageRef = await takeTicket(uid);
    try {
      // 5. Ask the AI, then keep only questions the notes really support.
      const { goal, ask } = targetCount(notesText);
      const prompt = buildPrompt(notesText, { subject, setName: name, ask });
      const raw = await withTimeLimit(limits.aiTimeoutMs,
        (signal) => generateQuestions({ prompt, notesText, ask, signal }));

      const setRef = db.collection(`users/${uid}/sets`).doc();
      const { kept, dropped } = sanitizeGenerated(raw, { notesText, subject, setId: setRef.id });

      // Hidden instructions in notes often make nearly every question open (or
      // end) with the same word. Treat that as a failure.
      const repeated = findRepeatedEdge(kept);
      if (repeated) {
        console.error('make_quiz: repeated question edge', repeated.edge, repeated.count, repeated.total);
        throw new QuizError('too-few-questions', TOO_FEW);
      }
      if (kept.length < limits.minKept) throw new QuizError('too-few-questions', TOO_FEW);

      // 6. Save, in the same shape as a pack.
      const questions = kept.slice(0, goal);
      await setRef.set({
        name,
        subject,
        source: 'ai',
        topic: setRef.id,
        contentVersion: 1,
        questionCount: questions.length,
        questions,
        createdAt: FieldValue.serverTimestamp(),
      });
      return { setId: setRef.id, questionCount: questions.length, dropped: dropped.length };
    } catch (e) {
      await refund(usageRef);
      if (e instanceof QuizError) throw e;
      // 401/402/403/429 from the AI: bad key, empty balance or limit reached.
      if ([401, 402, 403, 429].includes(e.status)) {
        console.error('make_quiz: ACTION NEEDED, the AI refused us. Check its key and balance.', e.status);
        throw new QuizError('unavailable', RESTING);
      }
      console.error('make_quiz failed:', e.status ?? e.code ?? e.name); // never log the notes
      throw new QuizError('internal',
        'Something went wrong. Please try again. Your free quiz was not used up.');
    }
  };
}

module.exports = { createQuizMaker, DEFAULT_LIMITS };
