// Calls generateQuiz running in the LOCAL emulators. Costs nothing.
const PROJECT = 'edtug-f46f0';
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-key';
const FN = `http://127.0.0.1:5001/${PROJECT}/us-central1/generateQuiz`;

const fs = require('fs');
const fileArg = process.argv[2]; // optional: path to a real file to upload


const NOTES = [
  'Photosynthesis is the process plants use to turn sunlight, water, and carbon dioxide into food and oxygen.',
  'This process takes place inside tiny green structures called chloroplasts found in the cells of leaves.',
  'Chloroplasts contain a green pigment named chlorophyll, which absorbs light energy from the sun very effectively.',
  'Plants take in carbon dioxide from the air through small openings on their leaves called stomata.',
  'Water is absorbed by the roots and travels up through the stem to reach the leaves.',
  'Inside the chloroplasts, light energy is used to split water molecules into hydrogen and oxygen atoms.',
  'The oxygen produced during this step is released into the air, and animals breathe it in.',
  'The hydrogen is combined with carbon dioxide to build glucose, a simple sugar that stores energy for the plant.',
  'Plants use some of this glucose immediately for growth and store the rest as starch in their roots.',
  'Without sunlight, photosynthesis slows down or stops completely, which is why most plants grow toward bright light.',
].join(' ');

async function signUp(body) {
  const res = await fetch(AUTH, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ...body, returnSecureToken: true }),
  });
  return (await res.json()).idToken;
}

async function call(token, data) {
  const res = await fetch(FN, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ data }),
  });
  const json = await res.json();
  return `${res.status} ${JSON.stringify(json.error ?? json.result)}`;
}

async function main() {
  const anon = await signUp({}); // no email: an anonymous user
  const user = await signUp({ email: `t${Date.now()}@example.com`, password: 'secret123' });

  const bytes = fileArg ? fs.readFileSync(fileArg) : Buffer.from(NOTES);
  const good = { fileBase64: bytes.toString('base64'), subject: 'science', setName: 'Plants' };

  console.log('anonymous user  :', await call(anon, good));
  console.log('too-short notes :', await call(user, { ...good, fileBase64: Buffer.from('Too short.').toString('base64') }));
    for (let i = 1; i <= 4; i++) {
    console.log(`good notes #${i}   :`, await call(user, good));
  }
}
main();