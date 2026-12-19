// The real AI. Same job as fake_ai.js, but it asks Gemini.
const { GoogleGenAI } = require('@google/genai');
const { QUESTION_SCHEMA, SYSTEM_INSTRUCTION } = require('./build_prompt');

const MODEL = 'gemini-3.5-flash-lite'; // the one place to change the model

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const RETRY_STATUSES = [429, 500, 503];
const MAX_ATTEMPTS = 3;

// Tries again after a short wait when Google says "busy".
async function callWithRetry(makeCall) {
  for (let attempt = 1; ; attempt++) {
    try {
      return await makeCall();
    } catch (e) {
      if (attempt >= MAX_ATTEMPTS || !RETRY_STATUSES.includes(e.status)) throw e;
      await sleep(2000 * attempt); // waits 2 seconds, then 4
    }
  }
}

// Returns the questions AND the token usage (the test script needs both).
async function generateWithUsage({ prompt, apiKey = process.env.GEMINI_API_KEY }) {
  if (!apiKey) throw new Error('GEMINI_API_KEY is not set');
  const ai = new GoogleGenAI({ apiKey });
  const response = await callWithRetry(() => ai.models.generateContent({
    model: MODEL,
    contents: prompt,
    config: {
      systemInstruction: SYSTEM_INSTRUCTION,
      responseMimeType: 'application/json',
      responseJsonSchema: QUESTION_SCHEMA,
    },
  }));
  const parsed = JSON.parse(response.text);
  return { questions: parsed.questions, usage: response.usageMetadata };
}

async function generateQuestions({ prompt, apiKey }) {
  const { questions } = await generateWithUsage({ prompt, apiKey });
  return questions;
}

module.exports = { generateWithUsage, generateQuestions };