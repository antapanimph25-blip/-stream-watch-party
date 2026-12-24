import assert from 'node:assert/strict';
import type { AddressInfo } from 'node:net';
import test from 'node:test';
import { io as ioClient, type Socket } from 'socket.io-client';
import { createHttpServer } from '../src/app.js';

async function start() {
  const server = createHttpServer();
  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address() as AddressInfo;
  return { server, base: `http://127.0.0.1:${port}` };
}

async function call(base: string, path: string, opts: RequestInit = {}, token?: string) {
  const resp = await fetch(`${base}${path}`, {
    ...opts,
    headers: {
      'content-type': 'application/json',
      'x-device-id': `device-${Math.random().toString(36).slice(2)}-test`,
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(opts.headers ?? {}),
    },
  });
  return { status: resp.status, body: (await resp.json()) as any };
}

const suffix = Math.random().toString(36).slice(2, 8);

test('alur inti: daftar, room, gabung, chat socket, playback, antrean, referral koin', async () => {
  const { server, base } = await start();
  const sockets: Socket[] = [];
  try {
    const host = await call(base, '/api/auth/register', {
      method: 'POST',
      body: JSON.stringify({
        username: `host_${suffix}`,
        email: `host_${suffix}@example.com`,
        password: 'password123',
        displayName: 'Host Uji',
      }),
    });
    assert.equal(host.status, 201);
    assert.equal(host.body.user.coins, 100);
    const hostToken = host.body.token as string;
    const referralCode = host.body.user.referralCode as string;

    const guest = await call(base, '/api/auth/register', {
      method: 'POST',
      body: JSON.stringify({
        username: `guest_${suffix}`,
        email: `guest_${suffix}@example.com`,
        password: 'password123',
        referralCode,
      }),
    });
    assert.equal(guest.status, 201);
    const guestToken = guest.body.token as string;

    const login = await call(base, '/api/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email: `host_${suffix}@example.com`, password: 'password123' }),
    });
    assert.equal(login.status, 200);

    const created = await call(
      base,
      '/api/rooms',
      { method: 'POST', body: JSON.stringify({ title: 'Room Uji THRIDS', category: 'Film' }) },
      hostToken,
    );
    assert.equal(created.status, 201);
    const code = created.body.room.code as string;
    assert.equal(code.length, 6);

    const joined = await call(base, `/api/rooms/${code}/join`, { method: 'POST', body: '{}' }, guestToken);
    assert.equal(joined.status, 200);
    assert.equal(joined.body.room.members.length, 2);

    // Referral: host dapat koin setelah guest bergabung room.
    const coins = await call(base, '/api/me/coins', {}, hostToken);
    assert.ok(coins.body.coins > 100, `koin host bertambah: ${coins.body.coins}`);

    // Antrean + playback
    const queued = await call(
      base,
      `/api/rooms/${code}/queue`,
      {
        method: 'POST',
        body: JSON.stringify({
          kind: 'video',
          title: 'Video Uji',
          url: 'https://example.com/video.mp4',
        }),
      },
      guestToken,
    );
    assert.equal(queued.status, 201);
    const next = await call(base, `/api/rooms/${code}/queue/next`, { method: 'POST', body: '{}' }, hostToken);
    assert.equal(next.status, 200);
    assert.equal(next.body.playback.isPlaying, true);

    // Guest tidak bisa kontrol playback saat dikunci host.
    const locked = await call(
      base,
      `/api/rooms/${code}/playback`,
      {
        method: 'POST',
        body: JSON.stringify({ kind: 'video', title: 'X', url: 'https://example.com/x.mp4', isPlaying: false, positionMs: 0 }),
      },
      guestToken,
    );
    assert.equal(locked.status, 403);

    // Socket: chat + reaksi + playback sync + peers WebRTC signaling list
    const sHost = ioClient(base, { auth: { token: hostToken }, transports: ['websocket'] });
    const sGuest = ioClient(base, { auth: { token: guestToken }, transports: ['websocket'] });
    sockets.push(sHost, sGuest);
    await Promise.all([
      new Promise<void>((r) => sHost.on('connect', () => r())),
      new Promise<void>((r) => sGuest.on('connect', () => r())),
    ]);
    const joinAck = (s: Socket) =>
      new Promise<any>((r) => s.emit('room:join', { code }, r));
    assert.equal((await joinAck(sHost)).ok, true);
    assert.equal((await joinAck(sGuest)).ok, true);

    const chatPromise = new Promise<any>((r) => sGuest.once('chat:new', r));
    sHost.emit('chat:send', { content: 'Halo THRIDS PARTY!' });
    const chat = await chatPromise;
    assert.equal(chat.content, 'Halo THRIDS PARTY!');

    const reactionPromise = new Promise<any>((r) => sHost.once('reaction:new', r));
    sGuest.emit('reaction:send', { emoji: '🔥' });
    assert.equal((await reactionPromise).emoji, '🔥');

    const playbackPromise = new Promise<any>((r) => sGuest.once('playback:state', r));
    sHost.emit('playback:update', {
      kind: 'video',
      title: 'Video Uji',
      url: 'https://example.com/video.mp4',
      isPlaying: false,
      positionMs: 5000,
    });
    const playback = await playbackPromise;
    assert.equal(playback.positionMs, 5000);
    assert.equal(playback.isPlaying, false);

    const peers = await new Promise<any>((r) => sHost.emit('webrtc:peers', r));
    assert.equal(peers.peers.length, 1);

    // Moderasi: host mute guest, chat guest tidak terkirim.
    const guestId = guest.body.user.id as string;
    const mod = await call(
      base,
      `/api/rooms/${code}/moderate`,
      { method: 'POST', body: JSON.stringify({ targetUserId: guestId, action: 'mute' }) },
      hostToken,
    );
    assert.equal(mod.status, 200);
  } finally {
    for (const s of sockets) s.close();
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
});

test('login Google tanpa konfigurasi memberi 501 yang jujur', async () => {
  const { server, base } = await start();
  try {
    const resp = await call(base, '/api/auth/google', {
      method: 'POST',
      body: JSON.stringify({ idToken: 'x'.repeat(40) }),
    });
    assert.equal(resp.status, 501);
    const config = await call(base, '/api/config');
    assert.equal(config.body.appName, 'THRIDS PARTY');
    assert.equal(typeof config.body.googleLoginEnabled, 'boolean');
  } finally {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
});
