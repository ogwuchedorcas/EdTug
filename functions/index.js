// The Firebase door: a spare, in case the project ever moves to Blaze.
// It runs exactly the same code as the Vercel door in api/.
const { onRequest } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { createServer } = require('./lib/setup');

const claudeApiKey = defineSecret('ANTHROPIC_API_KEY');

let handler; // made on the first request, when the secret can be read
exports.generateQuiz = onRequest(
  { timeoutSeconds: 150, memory: '512MiB', secrets: [claudeApiKey] },
  (req, res) => (handler ??= createServer())(req, res),
);
