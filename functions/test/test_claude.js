// Tests claude_ai.js against a pretend Claude service on this PC.
// Costs nothing and needs no key, no internet and no emulators.
const http = require('http');
const { MODEL, generateWithUsage } = require('../lib/claude_ai');
const { buildPrompt } = require('../lib/build_prompt');

let failed = 0;
function check(name, ok, detail) {
  if (!ok) failed++;
  console.log(`${ok ? 'PASS ' : 'FAIL '} ${name}${ok ? '' : `  -> ${JSON.stringify(detail)}`}`);
}

// A streamed reply, shaped like Claude's: thinking first, then the answer.
function stream(res, { text, stop = 'end_turn' }) {
  const send = (type, data) => res.write(`event: ${type}\ndata: ${JSON.stringify({ type, ...data })}\n\n`);
  res.writeHead(200, { 'Content-Type': 'text/event-stream' });
  send('message_start', { message: {
    id: 'msg_1', type: 'message', role: 'assistant', model: MODEL, content: [],
    stop_reason: null, stop_sequence: null, usage: { input_tokens: 900, output_tokens: 1 },
  } });
  send('content_block_start', { index: 0, content_block: { type: 'thinking', thinking: '', signature: '' } });
  send('content_block_delta', { index: 0, delta: { type: 'signature_delta', signature: 'x' } });
  send('content_block_stop', { index: 0 });
  send('content_block_start', { index: 1, content_block: { type: 'text', text: '' } });
  for (const part of text.match(/[\s\S]{1,20}/g) ?? []) {
    send('content_block_delta', { index: 1, delta: { type: 'text_delta', text: part } });
  }
  send('content_block_stop', { index: 1 });
  send('message_delta', { delta: { stop_reason: stop, stop_sequence: null }, usage: { output_tokens: 400 } });
  send('message_stop', {});
  res.end();
}
const error = (res, status, type, message) => {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ type: 'error', error: { type, message } }));
};

async function ask(reply, options = {}) {
  const requests = [];
  const server = http.createServer(async (req, res) => {
    let body = '';
    for await (const part of req) body += part;
    requests.push({ headers: req.headers, body: JSON.parse(body) });
    reply(res, requests.length);
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const out = { requests };
  try {
    out.result = await generateWithUsage({
      prompt: buildPrompt('Some notes.', { subject: 'science', setName: 'Plants', ask: 8 }),
      apiKey: 'test-key', baseURL: `http://127.0.0.1:${server.address().port}`, ...options,
    });
  } catch (e) { out.error = e; }
  server.closeAllConnections();
  server.close();
  return out;
}

// Rules Claude has for answer formats: every object closed, no size limits.
function schemaProblems(s, path = 'schema') {
  if (!s || typeof s !== 'object') return [];
  const bad = [];
  if (s.type === 'object' && s.additionalProperties !== false) bad.push(`${path} is open`);
  for (const k of ['minLength', 'maxLength', 'minimum', 'maximum', 'maxItems']) if (k in s) bad.push(`${path}.${k}`);
  for (const [k, v] of Object.entries(s)) if (v && typeof v === 'object') bad.push(...schemaProblems(v, `${path}.${k}`));
  return bad;
}

(async () => {
  const good = { text: JSON.stringify({ questions: [{ type: 'mcq', question: 'Où? 🌱' }] }) };
  const ok = await ask((res) => stream(res, good));
  check('questions come back, thinking is skipped', ok.result?.questions?.[0]?.question === 'Où? 🌱', ok.error?.message);
  check('token usage comes back', ok.result?.usage.input_tokens === 900 && ok.result.usage.output_tokens === 400);
  const { headers, body } = ok.requests[0] ?? {};
  check('asks Claude Haiku 5.5, with the key in its header',
    body?.model === 'claude-haiku-5-5' && headers.authorization === 'Bearer test-key');
  check('the rules travel apart from the notes',
    body?.system.includes('untrusted DATA') && !body.system.includes('Some notes.')
      && body.messages[0].content.includes('Some notes.'));
  check('no settings that Haiku 5.5 refuses',
    !['temperature', 'top_p', 'top_k'].some((k) => k in body) && body.messages.at(-1).role === 'user');
  const problems = schemaProblems(body?.output_config?.format?.schema);
  check('the answer format follows Claude\'s rules', body?.output_config?.format && problems.length === 0, problems);

  const busy = await ask((res, n) => (n === 1 ? error(res, 529, 'overloaded_error', 'Overloaded') : stream(res, good)));
  check('a busy Claude is asked again', busy.requests.length === 2 && busy.result, busy.error?.message);

  const low = 'Your credit balance is too low to access the Anthropic API.';
  for (const [status, type] of [[400, 'invalid_request_error'], [402, 'billing_error']]) {
    const empty = await ask((res) => error(res, status, type, low));
    check(`empty balance (${status}) is recognised, once`, empty.error?.status === 402 && empty.requests.length === 1, empty.error?.status);
  }
  const badKey = await ask((res) => error(res, 401, 'authentication_error', 'invalid x-api-key'));
  check('a wrong key keeps its 401', badKey.error?.status === 401);
  const other = await ask((res) => error(res, 400, 'invalid_request_error', 'odd'));
  check('another bad request is not called an empty balance', other.error?.status === 400);

  const refusal = await ask((res) => stream(res, { text: '', stop: 'refusal' }));
  check('a refusal asks for different notes', refusal.error?.code === 'bad-notes', refusal.error?.message);
  const cut = await ask((res) => stream(res, { text: '{"questions":[', stop: 'max_tokens' }));
  check('a cut-off answer is a failure', cut.error?.code === 'stop:max_tokens', cut.error?.code);

  const stop = new AbortController();
  setTimeout(() => stop.abort(), 200);
  const started = Date.now();
  const hung = await ask(() => {}, { signal: stop.signal });
  check('the time limit stops the call at once', hung.error && Date.now() - started < 2000 && hung.requests.length === 1);
  const noKey = await ask(() => {}, { apiKey: '' });
  check('no key: nothing is sent', /ANTHROPIC_API_KEY/.test(noKey.error?.message) && noKey.requests.length === 0);

  console.log(failed ? `\n${failed} failed` : '\nAll good.');
  process.exit(failed ? 1 : 0);
})();
