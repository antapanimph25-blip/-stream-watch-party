import { createHash, randomUUID } from 'node:crypto';
import { Router, type Response } from 'express';
import { z } from 'zod';
import { authRateLimit, hashPassword, requireAuth, signToken, verifyPassword, type AuthedRequest } from './auth.js';
import { env } from './config/env.js';
import { publicUser, roomDetail, roomSummary, store, type Room, type User } from './store.js';

export const api = Router();

function fail(res: Response, status: number, code: string, message: string) {
  res.status(status).json({ error: { code, message } });
}

function deviceHash(req: AuthedRequest): string | null {
  const raw = req.headers['x-device-id'];
  if (typeof raw !== 'string' || raw.length < 8) return null;
  return createHash('sha256').update(raw).digest('hex');
}

const registerSchema = z.object({
  username: z.string().regex(/^[a-zA-Z0-9_]{3,24}$/, 'Username 3-24 karakter huruf/angka/underscore'),
  email: z.string().email(),
  password: z.string().min(8).max(128),
  displayName: z.string().min(1).max(40).optional(),
  referralCode: z.string().max(16).optional(),
});

api.post('/auth/register', authRateLimit, (req: AuthedRequest, res) => {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', parsed.error.issues[0].message);
  const { username, email, password, displayName, referralCode } = parsed.data;
  if (store.usersByEmail.has(email.toLowerCase())) return fail(res, 409, 'EMAIL_TAKEN', 'Email sudah terdaftar.');
  if (store.usersByUsername.has(username.toLowerCase())) return fail(res, 409, 'USERNAME_TAKEN', 'Username sudah dipakai.');
  let referredBy: string | null = null;
  if (referralCode) {
    referredBy = store.usersByReferral.get(referralCode.toUpperCase()) ?? null;
    if (!referredBy) return fail(res, 400, 'REFERRAL_INVALID', 'Kode undangan tidak ditemukan.');
  }
  const user = store.createUser({
    username,
    email,
    passwordHash: hashPassword(password),
    displayName: displayName ?? username,
    referredBy,
    deviceHash: deviceHash(req),
  });
  res.status(201).json({ token: signToken(user), user: publicUser(user) });
});

api.post('/auth/login', authRateLimit, (req, res) => {
  const parsed = z.object({ email: z.string().email(), password: z.string().min(1) }).safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'Email/password tidak valid.');
  const id = store.usersByEmail.get(parsed.data.email.toLowerCase());
  const user = id ? store.users.get(id) : undefined;
  if (!user || !verifyPassword(parsed.data.password, user.passwordHash)) {
    return fail(res, 401, 'BAD_CREDENTIALS', 'Email atau password salah.');
  }
  res.json({ token: signToken(user), user: publicUser(user) });
});

// Login Google: aktif hanya bila GOOGLE_CLIENT_ID dikonfigurasi di server.
// Aplikasi mengirim Google ID token; server memverifikasinya ke Google.
api.post('/auth/google', authRateLimit, async (req, res) => {
  if (!env.isGoogleConfigured) {
    return fail(res, 501, 'GOOGLE_NOT_CONFIGURED', 'Login Google belum dikonfigurasi di server (GOOGLE_CLIENT_ID kosong).');
  }
  const parsed = z.object({ idToken: z.string().min(20) }).safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'ID token tidak valid.');
  try {
    const resp = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(parsed.data.idToken)}`,
    );
    if (!resp.ok) return fail(res, 401, 'GOOGLE_INVALID', 'Token Google ditolak.');
    const info = (await resp.json()) as { aud?: string; email?: string; sub?: string; name?: string; email_verified?: string };
    if (info.aud !== env.GOOGLE_CLIENT_ID || !info.email || info.email_verified !== 'true') {
      return fail(res, 401, 'GOOGLE_INVALID', 'Token Google tidak cocok untuk aplikasi ini.');
    }
    const existingId = store.usersByEmail.get(info.email.toLowerCase());
    let user = existingId ? store.users.get(existingId) : undefined;
    if (!user) {
      const base = info.email.split('@')[0].replace(/[^a-zA-Z0-9_]/g, '_').slice(0, 20) || 'pengguna';
      let username = base;
      let n = 1;
      while (store.usersByUsername.has(username.toLowerCase())) username = `${base}${n++}`;
      user = store.createUser({
        username,
        email: info.email,
        googleId: info.sub ?? null,
        displayName: info.name ?? username,
      });
    }
    res.json({ token: signToken(user), user: publicUser(user) });
  } catch {
    fail(res, 502, 'GOOGLE_UNREACHABLE', 'Server tidak bisa menghubungi Google.');
  }
});

api.get('/config', (_req, res) => {
  const iceServers: Array<Record<string, unknown>> = [
    { urls: ['stun:stun.l.google.com:19302', 'stun:stun1.l.google.com:19302'] },
  ];
  if (env.isTurnConfigured) {
    iceServers.push({
      urls: env.TURN_URL,
      username: env.TURN_USERNAME,
      credential: env.TURN_CREDENTIAL,
    });
  }
  res.json({
    appName: 'THRIDS PARTY',
    googleLoginEnabled: env.isGoogleConfigured,
    turnConfigured: env.isTurnConfigured,
    referralRewardCoins: env.REFERRAL_REWARD_COINS,
    iceServers,
    dataMode: env.isDatabaseConfigured ? 'database-configured' : 'in-memory-demo',
  });
});

api.get('/auth/me', requireAuth, (req: AuthedRequest, res) => {
  res.json({ user: publicUser(req.user!) });
});

api.patch('/auth/me', requireAuth, (req: AuthedRequest, res) => {
  const parsed = z
    .object({ displayName: z.string().min(1).max(40).optional(), avatarEmoji: z.string().max(8).optional() })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'Data profil tidak valid.');
  Object.assign(req.user!, parsed.data);
  res.json({ user: publicUser(req.user!) });
});

api.get('/me/coins', requireAuth, (req: AuthedRequest, res) => {
  res.json({
    coins: req.user!.coins,
    referralCode: req.user!.referralCode,
    referralRewardCoins: env.REFERRAL_REWARD_COINS,
    ledger: store.coinLedger.filter((e) => e.userId === req.user!.id).slice(-50).reverse(),
  });
});

function getRoom(req: AuthedRequest, res: Response): Room | null {
  const room = store.rooms.get(String(req.params.code).toUpperCase());
  if (!room || room.status !== 'active') {
    fail(res, 404, 'ROOM_NOT_FOUND', 'Room tidak ditemukan atau sudah berakhir.');
    return null;
  }
  return room;
}

function memberOf(room: Room, user: User) {
  const m = room.members.get(user.id);
  return m && !m.kicked ? m : null;
}

function canControl(room: Room, user: User): boolean {
  const m = memberOf(room, user);
  if (!m) return false;
  return !room.hostOnlyControl || m.role === 'host' || m.role === 'moderator';
}

// Hadiah referral diberikan saat pengguna undangan pertama kali bergabung ke
// room (aktivitas nyata), bukan saat daftar, untuk mengurangi akun palsu.
function maybeRewardReferral(user: User) {
  if (user.referralRewarded || !user.referredBy) return;
  const referrer = store.users.get(user.referredBy);
  if (!referrer || referrer.id === user.id) return;
  if (user.deviceHash && referrer.deviceHash && user.deviceHash === referrer.deviceHash) return;
  const today = new Date().toISOString().slice(0, 10);
  const rewardedToday = store.coinLedger.filter(
    (e) => e.userId === referrer.id && e.reason.startsWith('Undangan') && e.createdAt.startsWith(today),
  ).length;
  if (rewardedToday >= 20) return; // batas harian anti-abuse
  user.referralRewarded = true;
  store.addCoins(referrer.id, env.REFERRAL_REWARD_COINS, `Undangan: ${user.username} bergabung`);
  store.addCoins(user.id, Math.floor(env.REFERRAL_REWARD_COINS / 2), 'Bonus bergabung dari undangan');
}

api.get('/rooms', requireAuth, (_req, res) => {
  const rooms = [...store.rooms.values()]
    .filter((r) => r.status === 'active' && !r.isPrivate)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
    .map((r) => roomSummary(r, store));
  res.json({ rooms });
});

api.post('/rooms', requireAuth, (req: AuthedRequest, res) => {
  const parsed = z
    .object({
      title: z.string().min(3).max(80),
      description: z.string().max(300).optional(),
      category: z.enum(['Film', 'Musik', 'Ngobrol', 'Game', 'Belajar', 'Lainnya']).default('Ngobrol'),
      isPrivate: z.boolean().default(false),
    })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', parsed.error.issues[0].message);
  const room = store.createRoom(req.user!, parsed.data);
  res.status(201).json({ room: roomDetail(room, store) });
});

api.get('/rooms/:code', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (room) res.json({ room: roomDetail(room, store) });
});

api.post('/rooms/:code/join', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  const existing = room.members.get(req.user!.id);
  if (existing?.kicked) return fail(res, 403, 'KICKED', 'Kamu dikeluarkan dari room ini.');
  if (!existing) {
    room.members.set(req.user!.id, {
      userId: req.user!.id,
      role: 'member',
      joinedAt: new Date().toISOString(),
      online: false,
      muted: false,
      cameraOn: false,
      micOn: false,
      kicked: false,
    });
  }
  maybeRewardReferral(req.user!);
  res.json({ room: roomDetail(room, store) });
});

api.post('/rooms/:code/leave', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  const m = room.members.get(req.user!.id);
  if (m) m.online = false;
  res.json({ ok: true });
});

api.patch('/rooms/:code', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  if (room.hostId !== req.user!.id) return fail(res, 403, 'HOST_ONLY', 'Hanya host yang bisa mengubah room.');
  const parsed = z
    .object({
      title: z.string().min(3).max(80).optional(),
      description: z.string().max(300).optional(),
      isPrivate: z.boolean().optional(),
      hostOnlyControl: z.boolean().optional(),
    })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'Data room tidak valid.');
  Object.assign(room, parsed.data);
  res.json({ room: roomDetail(room, store) });
});

api.delete('/rooms/:code', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  if (room.hostId !== req.user!.id) return fail(res, 403, 'HOST_ONLY', 'Hanya host yang bisa menutup room.');
  room.status = 'ended';
  res.json({ ok: true });
});

const mediaUrl = z
  .string()
  .url()
  .refine((u) => /^https?:\/\//.test(u), 'URL harus http/https');

api.post('/rooms/:code/playback', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  if (!canControl(room, req.user!)) return fail(res, 403, 'CONTROL_LOCKED', 'Kontrol pemutaran dikunci host.');
  const parsed = z
    .object({
      kind: z.enum(['video', 'music', 'none']),
      title: z.string().max(160).default(''),
      url: z.union([mediaUrl, z.literal('')]).default(''),
      isPlaying: z.boolean(),
      positionMs: z.number().int().min(0).max(24 * 3600 * 1000),
    })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', parsed.error.issues[0].message);
  room.playback = {
    ...parsed.data,
    updatedAt: new Date().toISOString(),
    updatedBy: req.user!.id,
  };
  res.json({ playback: room.playback });
});

api.get('/rooms/:code/queue', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (room) res.json({ queue: room.queue });
});

api.post('/rooms/:code/queue', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  if (!memberOf(room, req.user!)) return fail(res, 403, 'NOT_MEMBER', 'Gabung room dulu.');
  const parsed = z
    .object({ kind: z.enum(['video', 'music']), title: z.string().min(1).max(160), url: mediaUrl })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', parsed.error.issues[0].message);
  if (room.queue.length >= 50) return fail(res, 400, 'QUEUE_FULL', 'Antrean penuh.');
  const item = { id: randomUUID(), ...parsed.data, addedBy: req.user!.id, createdAt: new Date().toISOString() };
  room.queue.push(item);
  res.status(201).json({ item, queue: room.queue });
});

api.post('/rooms/:code/queue/next', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  if (!canControl(room, req.user!)) return fail(res, 403, 'CONTROL_LOCKED', 'Kontrol dikunci host.');
  const next = room.queue.shift();
  if (!next) return fail(res, 404, 'QUEUE_EMPTY', 'Antrean kosong.');
  room.playback = {
    kind: next.kind,
    title: next.title,
    url: next.url,
    isPlaying: true,
    positionMs: 0,
    updatedAt: new Date().toISOString(),
    updatedBy: req.user!.id,
  };
  res.json({ playback: room.playback, queue: room.queue });
});

api.get('/rooms/:code/messages', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  res.json({ messages: store.messages.filter((m) => m.roomCode === room.code).slice(-100) });
});

api.post('/rooms/:code/moderate', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  const actor = memberOf(room, req.user!);
  if (!actor || (actor.role !== 'host' && actor.role !== 'moderator')) {
    return fail(res, 403, 'MOD_ONLY', 'Hanya host/moderator.');
  }
  const parsed = z
    .object({
      targetUserId: z.string(),
      action: z.enum(['kick', 'mute', 'unmute', 'promote', 'demote']),
    })
    .safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'Aksi moderasi tidak valid.');
  const target = room.members.get(parsed.data.targetUserId);
  if (!target) return fail(res, 404, 'NOT_MEMBER', 'Pengguna bukan anggota room.');
  if (target.role === 'host') return fail(res, 403, 'HOST_PROTECTED', 'Host tidak bisa dimoderasi.');
  if (parsed.data.action === 'promote' && actor.role !== 'host') {
    return fail(res, 403, 'HOST_ONLY', 'Hanya host yang bisa menjadikan moderator.');
  }
  switch (parsed.data.action) {
    case 'kick':
      target.kicked = true;
      target.online = false;
      break;
    case 'mute':
      target.muted = true;
      break;
    case 'unmute':
      target.muted = false;
      break;
    case 'promote':
      target.role = 'moderator';
      break;
    case 'demote':
      target.role = 'member';
      break;
  }
  res.json({ room: roomDetail(room, store) });
});

api.post('/rooms/:code/report', requireAuth, (req: AuthedRequest, res) => {
  const room = getRoom(req, res);
  if (!room) return;
  const parsed = z.object({ targetUserId: z.string(), reason: z.string().min(3).max(300) }).safeParse(req.body);
  if (!parsed.success) return fail(res, 400, 'VALIDATION', 'Laporan tidak valid.');
  store.reports.push({
    id: randomUUID(),
    roomCode: room.code,
    reporterId: req.user!.id,
    ...parsed.data,
    createdAt: new Date().toISOString(),
  });
  res.status(201).json({ ok: true });
});
