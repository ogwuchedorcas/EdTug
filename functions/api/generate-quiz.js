// The Vercel door. Everything real happens in lib/.
const { createServer } = require('../lib/setup');

module.exports = createServer();
