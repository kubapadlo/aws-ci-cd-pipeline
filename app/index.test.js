const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');

const app = require('./index');

let server;
let baseUrl;

before(async () => {
  server = app.listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(() => {
  server.close();
});

test('GET /health returns 200 with status ok', async () => {
  const res = await fetch(`${baseUrl}/health`);

  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: 'ok' });
});

test('GET / returns app name, version from APP_VERSION and hostname', async () => {
  process.env.APP_VERSION = 'abc1234';
  try {
    const res = await fetch(`${baseUrl}/`);

    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), {
      name: 'aws-deploy-app',
      version: 'abc1234',
      hostname: os.hostname(),
    });
  } finally {
    delete process.env.APP_VERSION;
  }
});

test('GET / reports version "dev" when APP_VERSION is not set', async () => {
  delete process.env.APP_VERSION;

  const res = await fetch(`${baseUrl}/`);

  assert.equal((await res.json()).version, 'dev');
});
