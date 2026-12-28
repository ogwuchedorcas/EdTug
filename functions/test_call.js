// Sends notes to the LOCAL quiz server (npm run local). Costs nothing.
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-key';
const SERVER = 'http://127.0.0.1:3001/api/generate-quiz';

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

async function call(token, { bytes, subject, setName }) {
  const res = await fetch(SERVER, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/octet-stream',
      Authorization: `Bearer ${token}`,
      'X-Quiz-Subject': encodeURIComponent(subject),
      'X-Quiz-Name': encodeURIComponent(setName),
    },
    body: bytes,
  });
  return `${res.status} ${await res.text()}`;
}

async function main() {
  const anon = await signUp({}); // no email: an anonymous user
  const user = await signUp({ email: `t${Date.now()}@example.com`, password: 'secret123' });

  const bytes = fileArg ? fs.readFileSync(fileArg) : Buffer.from(NOTES);
  const good = { bytes, subject: 'science', setName: 'Plants' };

  console.log('anonymous user  :', await call(anon, good));
  console.log('too-short notes :', await call(user, { ...good, bytes: Buffer.from('Too short.') }));
    for (let i = 1; i <= 4; i++) {
    console.log(`good notes #${i}   :`, await call(user, good));
  }
}
main();
