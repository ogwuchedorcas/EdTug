// The real AI. Same job as fake_ai.js, but it asks Claude.
const Anthropic = require('@anthropic-ai/sdk');
const { QUESTION_SCHEMA, SYSTEM_INSTRUCTION } = require('./build_prompt');
const { QuizError } = require('./quiz_error');

const MODEL = 'claude-haiku-5-5'; // the one place to change the model
// Room for 50 questions plus Claude's own thinking. Also caps the cost.
const MAX_TOKENS = 32000;

// An empty balance can arrive as a plain "bad request". Give it the status
// make_quiz.js looks for, so the player sees "taking a break".
function markEmptyBalance(e) {
  if (e instanceof Anthropic.APIError
      && (e.type === 'billing_error' || /credit balance is too low/i.test(e.message))) {
    return Object.assign(new Error('Claude balance is empty'), { status: 402 });
  }
  return e;
}

// Returns the questions AND the token usage (test_real_ai.js needs both).
// `signal` stops the wait when the server runs out of time.
// The package itself tries again (twice) when Claude is busy.
async function generateWithUsage({
  prompt, signal, apiKey = process.env.ANTHROPIC_API_KEY, baseURL,
}) {
  if (!apiKey) throw new Error('ANTHROPIC_API_KEY is not set');
  const client = new Anthropic({ apiKey, baseURL });

  let message;
  try {
    message = await client.messages.stream({
      model: MODEL,
      max_tokens: MAX_TOKENS,
      system: SYSTEM_INSTRUCTION,
      messages: [{ role: 'user', content: prompt }],
      output_config: {
        effort: 'medium',
        format: { type: 'json_schema', schema: QUESTION_SCHEMA },
      },
    }, { signal }).finalMessage();
  } catch (e) {
    throw markEmptyBalance(e);
  }

  if (message.stop_reason === 'refusal') {
    throw new QuizError('bad-notes',
      'We can\'t make a quiz from these notes. Please try different ones.');
  }
  // Anything else but a normal ending means the answer is cut short.
  if (message.stop_reason !== 'end_turn') {
    throw Object.assign(new Error('Claude stopped early'), { code: `stop:${message.stop_reason}` });
  }
  const text = message.content.filter((b) => b.type === 'text').map((b) => b.text).join('');
  return { questions: JSON.parse(text).questions, usage: message.usage };
}

async function generateQuestions({ prompt, signal }) {
  const { questions } = await generateWithUsage({ prompt, signal });
  return questions;
}

module.exports = { MODEL, generateWithUsage, generateQuestions };
