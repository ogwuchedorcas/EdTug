// Turns a web request into a makeQuiz() call and the result into a reply.
// It uses only plain Node features, so Vercel, Firebase and local_server.js
// can all run this same file.
//
// Request:  POST, body = the file's raw bytes (application/octet-stream)
//   Authorization: Bearer <Firebase sign-in pass>
//   X-Quiz-Subject, X-Quiz-Name: URL-encoded text
// Reply:    200 { setId, questionCount, dropped }
//           or an error status with { error: { code, message } }

const { MAX_FILE_BYTES } = require('./extract_text');
const { QuizError } = require('./quiz_error');

const tooLarge = () => new QuizError('bad-notes',
  `This file is too large (the limit is ${MAX_FILE_BYTES / 1024 / 1024} MB).`);

// Some hosts have already read the body for us; otherwise read it here.
async function readBody(req) {
  const ready = req.rawBody ?? req.body;
  if (Buffer.isBuffer(ready)) {
    if (ready.length > MAX_FILE_BYTES) throw tooLarge();
    return ready;
  }
  const parts = [];
  let size = 0;
  for await (const part of req) {
    size += part.length;
    if (size > MAX_FILE_BYTES) throw tooLarge();
    parts.push(part);
  }
  return Buffer.concat(parts);
}

function headerText(req, name) {
  try {
    return decodeURIComponent(req.headers[name] ?? '');
  } catch {
    throw new QuizError('bad-request', 'The request was damaged. Please try again.');
  }
}

function reply(res, status, data) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.end(JSON.stringify(data));
}

// What every door shares: POST only, and errors the app can read.
function postOnly(work) {
  return async function handler(req, res) {
    try {
      if (req.method !== 'POST') {
        res.setHeader('Allow', 'POST');
        return reply(res, 405, { error: { code: 'bad-request', message: 'Use POST.' } });
      }
      return reply(res, 200, await work(req));
    } catch (e) {
      if (!(e instanceof QuizError)) console.error('http_handler failed:', e.code ?? e.name);
      const known = e instanceof QuizError
        ? e : new QuizError('internal', 'Something went wrong. Please try again.');
      return reply(res, known.status, { error: { code: known.code, message: known.message } });
    }
  };
}

function signInPass(req) {
  return /^Bearer (.+)$/.exec(req.headers.authorization ?? '')?.[1];
}

function createHandler(makeQuiz) {
  return postOnly(async (req) => {
    if (!(req.headers['content-type'] ?? '').startsWith('application/octet-stream')) {
      throw new QuizError('bad-request', 'Please update the app and try again.');
    }
    return makeQuiz({
      token: signInPass(req),
      subject: headerText(req, 'x-quiz-subject'),
      setName: headerText(req, 'x-quiz-name'),
      fileBytes: await readBody(req),
    });
  });
}

// "Delete my account": the sign-in pass is all it needs, so there is no body.
function createDeleteHandler(deleteAccount) {
  return postOnly((req) => deleteAccount({ token: signInPass(req) }));
}

module.exports = { createHandler, createDeleteHandler };
