const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue } = require('firebase-admin/firestore');

const { MIN_WORDS, countWords, targetCount, buildPrompt } = require('./lib/build_prompt');
const { sanitizeGenerated } = require('./lib/sanitize_generated');
const { generateQuestions } = require('./lib/gemini_ai');
const { ExtractError, MAX_FILE_BYTES, extractNotes } = require('./lib/extract_text');

initializeApp();
const db = getFirestore();
const geminiApiKey = defineSecret('GEMINI_API_KEY');

// Limits live here, in one place, so they are easy to change.
const FREE_SETS_PER_MONTH = 3;
const MAX_NOTES_CHARS = 60000; // about 15k tokens
const MIN_KEPT = 5;            // fewer good questions than this: fail and refund
// The longest base64 text a file of MAX_FILE_BYTES can turn into.
const MAX_BASE64_CHARS = Math.ceil(MAX_FILE_BYTES / 3) * 4;
const { findRepeatedEdge } = require('./lib/check_repetition');

exports.generateQuiz = onCall(
  { timeoutSeconds: 120, memory: '512MiB', secrets: [geminiApiKey] },
  async (request) => {
    // 1. Who is asking?
    const auth = request.auth;
    if (!auth) throw new HttpsError('unauthenticated', 'Please sign in first.');
    if (auth.token.firebase?.sign_in_provider === 'anonymous') {
      throw new HttpsError('permission-denied', 'Sign in with Google to upload notes.');
    }
    const uid = auth.uid;

    // 2. Is the request sensible? Nothing is charged yet.
    const { fileBase64, subject, setName } = request.data ?? {};
    if ([fileBase64, subject, setName].some((v) => typeof v !== 'string')) {
      throw new HttpsError('invalid-argument', 'Missing file, subject or name.');
    }
    const name = setName.trim();
    if (name.length < 1 || name.length > 60) {
      throw new HttpsError('invalid-argument', 'The set name must be 1 to 60 characters.');
    }
    if (subject.length < 1 || subject.length > 40) {
      throw new HttpsError('invalid-argument', 'Invalid subject.');
    }
    if (fileBase64.length > MAX_BASE64_CHARS) {
      throw new HttpsError('invalid-argument', 'This file is too large (the limit is 5 MB).');
    }

    // 3. Read the file. It lives in memory only and is never stored.
    let notesText;
    try {
      ({ text: notesText } = await extractNotes(Buffer.from(fileBase64, 'base64')));
    } catch (e) {
      if (e instanceof ExtractError) throw new HttpsError('invalid-argument', e.message);
      console.error('extractNotes failed:', e.name); // never log file contents
      throw new HttpsError('internal', 'We could not read this file. Please try another.');
    }
    if (notesText.length > MAX_NOTES_CHARS) {
      throw new HttpsError('invalid-argument', 'These notes are too long for your plan.');
    }
    if (countWords(notesText) < MIN_WORDS) {
      throw new HttpsError('invalid-argument', 'These notes are too short to build a quiz.');
    }

    // 4. Use one allowance. A transaction stops simultaneous taps slipping past.
    const month = new Date().toISOString().slice(0, 7); // e.g. "2026-11"
    const usageRef = db.doc(`users/${uid}/usage/${month}`);
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(usageRef);
      const used = snap.data()?.sets ?? 0;
      if (used >= FREE_SETS_PER_MONTH) {
        throw new HttpsError('resource-exhausted', 'You have used this month\'s free quizzes.');
      }
      tx.set(usageRef, { sets: used + 1 }, { merge: true });
    });
    const refund = () =>
      usageRef.set({ sets: FieldValue.increment(-1) }, { merge: true }).catch(() => {});

    try {
      // 5. The pipeline.
      const { goal, ask } = targetCount(notesText);
      const prompt = buildPrompt(notesText, { subject, setName: name, ask });
      const raw = await generateQuestions({
        prompt, notesText, ask, apiKey: geminiApiKey.value(),
      });

      const setRef = db.collection(`users/${uid}/sets`).doc();
      const { kept, dropped } = sanitizeGenerated(raw, {
        notesText, subject, setId: setRef.id,
      });
      // 5b. A style-injection often makes nearly every question open (or end)
      // with the same word. Treat that as a failed generation; the catch refunds.
      const repeated = findRepeatedEdge(kept);
      if (repeated) {
        console.error('generateQuiz: repeated question edge', repeated.edge, repeated.count, repeated.total);
        throw new HttpsError('failed-precondition', 'We could not make enough good questions from these notes.');
      }

      // 6. Too few good questions: fail, and the catch below refunds.
      if (kept.length < MIN_KEPT) {
        throw new HttpsError('failed-precondition', 'We could not make enough good questions from these notes.');
      }

      // 7. Save, in the same shape as a pack.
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
      // 8. Anything failed after we took an allowance: give it back.
      await refund();
      if (e instanceof HttpsError) throw e;
      console.error('generateQuiz failed:', e.code ?? e.name); // never log the notes
      throw new HttpsError('internal', 'Something went wrong. Please try again.');
    }
  },
);