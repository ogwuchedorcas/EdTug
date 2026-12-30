// The Vercel door for "Delete my account". Everything real happens in lib/.
const { createAccountServer } = require('../lib/setup');

module.exports = createAccountServer();
