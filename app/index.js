const os = require('node:os');
const express = require('express');
const { name } = require('./package.json');

const app = express();

app.get('/', (req, res) => {
  res.json({
    name,
    version: process.env.APP_VERSION || 'dev',
    hostname: os.hostname(),
  });
});

app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

if (require.main === module) {
  const port = Number(process.env.PORT) || 3000;
  app.listen(port, () => {
    console.log(`${name} listening on port ${port}!`);
  });
}

module.exports = app;
