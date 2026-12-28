// Removes old online rooms with everything that belongs to them: decks, answers
// and the answer keys of private rooms. Built-in answer keys are never touched.
//
//   node clean_rooms.js --emulator            list what would be removed (nothing changes)
//   node clean_rooms.js --emulator --delete   really remove them (cannot be undone)
//   node clean_rooms.js --real                the same two, on the REAL project
//   add --hours=48 for only rooms older than that (default 24, at least 1)
const { getDatabase } = require('firebase-admin/database');
const { connect } = require('./connect');

const HOUR = 3600 * 1000;
const ROOM_CODE = /^[2-9A-HJKMNP-Z]{6}$/;

function readHours(argv) {
  const given = argv.find((a) => a.startsWith('--hours'));
  if (!given) return 24;
  const hours = Number(given.split('=')[1]);
  // A match lasts at most 10 minutes, so after an hour no room can be in use.
  if (!(hours >= 1)) throw new Error('--hours must be a number, 1 or more (like --hours=48).');
  return hours;
}

// Which room codes can go. `owners` are the codes that have decks, answers or
// private keys; read them BEFORE the rooms, so a brand-new room is never
// mistaken for a missing one.
function planCleanup({ rooms, owners, now, hours }) {
  const old = [];
  const broken = [];
  for (const [code, room] of Object.entries(rooms ?? {})) {
    const createdAt = room?.meta?.createdAt;
    if (typeof createdAt !== 'number') broken.push(code);
    else if (now - createdAt > hours * HOUR) old.push(code);
  }
  const leftovers = [...new Set(owners)].filter((code) => ROOM_CODE.test(code) && !rooms?.[code]);
  return { old, broken, leftovers };
}

async function cleanRooms({ database, hours, remove, now = Date.now(), log = console.log }) {
  const read = async (p) => (await database.ref(p).get()).val() ?? {};
  const owners = [];
  for (const place of ['decks', 'answers', 'keys']) owners.push(...Object.keys(await read(place)));
  const rooms = await read('rooms');

  const plan = planCleanup({ rooms, owners, now, hours });
  const codes = [...plan.old, ...plan.broken, ...plan.leftovers];
  log(`${Object.keys(rooms).length} rooms in the database.`);
  log(`  older than ${hours} h:            ${plan.old.length}  ${plan.old.join(' ')}`);
  log(`  without a creation time:   ${plan.broken.length}  ${plan.broken.join(' ')}`);
  log(`  data left with no room:    ${plan.leftovers.length}  ${plan.leftovers.join(' ')}`);
  if (codes.length === 0) {
    log('\nNothing to remove.');
    return plan;
  }
  if (!remove) {
    log('\nPreview only: nothing was removed. Add --delete to remove them.');
    return plan;
  }
  for (let i = 0; i < codes.length; i += 50) {
    const update = {};
    for (const code of codes.slice(i, i + 50)) {
      for (const place of ['rooms', 'decks', 'answers', 'keys']) update[`${place}/${code}`] = null;
    }
    await database.ref().update(update);
  }
  log(`\nRemoved ${codes.length} room(s).`);
  return plan;
}

async function main() {
  const hours = readHours(process.argv);
  const { app } = connect(process.argv);
  await cleanRooms({ database: getDatabase(app), hours, remove: process.argv.includes('--delete') });
  process.exit(0);
}

if (require.main === module) {
  main().catch((e) => {
    console.error('\nFAILED:', e.message);
    process.exit(1);
  });
}

module.exports = { readHours, planCleanup, cleanRooms };
