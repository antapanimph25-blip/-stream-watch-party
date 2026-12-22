import assert from 'node:assert/strict';
import http from 'node:http';
import type { AddressInfo } from 'node:net';
import test from 'node:test';
import { createApp } from '../src/app.js';

test('GET /health mengembalikan status ok dan info database PostgreSQL', async () => {
  const app = createApp();
  const server = http.createServer(app);

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;

  try {
    const response = await fetch(`http://127.0.0.1:${port}/health`);
    assert.equal(response.status, 200);

    const body = (await response.json()) as {
      status: string;
      service: string;
      database: {
        engine: string;
        provider: string;
        orm: string;
        configured: boolean;
        directUrlConfigured: boolean;
        status: string;
      };
      uptimeSeconds: number;
      timestamp: string;
    };

    assert.equal(body.status, 'ok');
    assert.equal(body.service, 'stream-watch-party-api');
    assert.equal(body.database.engine, 'postgresql');
    assert.equal(body.database.provider, 'neon');
    assert.equal(body.database.orm, 'prisma');
    assert.equal(typeof body.database.configured, 'boolean');
    assert.equal(typeof body.database.directUrlConfigured, 'boolean');
    assert.equal(typeof body.uptimeSeconds, 'number');
    assert.equal(typeof body.timestamp, 'string');
  } finally {
    await new Promise<void>((resolve, reject) =>
      server.close((err) => (err ? reject(err) : resolve())),
    );
  }
});

test('Endpoint tidak dikenal mengembalikan status 404 JSON', async () => {
  const app = createApp();
  const server = http.createServer(app);

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;

  try {
    const response = await fetch(`http://127.0.0.1:${port}/tidak-ada`);
    assert.equal(response.status, 404);

    const body = (await response.json()) as { error: { code: string } };
    assert.equal(body.error.code, 'NOT_FOUND');
  } finally {
    await new Promise<void>((resolve, reject) =>
      server.close((err) => (err ? reject(err) : resolve())),
    );
  }
});
