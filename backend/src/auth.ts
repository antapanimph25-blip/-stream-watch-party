import { createHmac, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import type { NextFunction, Request, Response } from 'express';
import { env } from './config/env.js';
import { store, type User } from './store.js';

// Hash password dengan scrypt (bawaan Node, tanpa dependensi tambahan).
export function hashPassword(password: string): string {
  const salt = randomBytes(16).toString('hex');
  const hash = scryptSync(password, salt, 64).toString('hex');
  return `scrypt:${salt}:${hash}`;
}

export function verifyPassword(password: string, stored: string | null): boolean {
  if (!stored?.startsWith('scrypt:')) return false;
  const [, salt, hash] = stored.split(':');
  const candidate = scryptSync(password, salt, 64);
  const expected = Buffer.from(hash, 'hex');
  return candidate.length === expected.length && timingSafeEqual(candidate, expected);
}

function b64url(data: string | Buffer): string {
  return Buffer.from(data).toString('base64url');
}

// JWT HS256 sederhana. JWT_SECRET wajib diisi di produksi; mode demo memakai
// secret pengembangan yang jelas ditandai di /health dan dokumentasi.
const secret = () => env.JWT_SECRET || 'thrids-dev-only-secret-ganti-di-produksi';

export function signToken(user: User): string {
  const header = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const payload = b64url(
    JSON.stringify({
      sub: user.id,
      username: user.username,
      exp: Math.floor(Date.now() / 1000) + 7 * 24 * 3600,
    }),
  );
  const sig = createHmac('sha256', secret()).update(`${header}.${payload}`).digest('base64url');
  return `${header}.${payload}.${sig}`;
}

export function verifyToken(token: string): User | null {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  const [header, payload, sig] = parts;
  const expected = createHmac('sha256', secret()).update(`${header}.${payload}`).digest('base64url');
  const a = Buffer.from(sig);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !timingSafeEqual(a, b)) return null;
  try {
    const data = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')) as {
      sub: string;
      exp: number;
    };
    if (data.exp < Math.floor(Date.now() / 1000)) return null;
    return store.users.get(data.sub) ?? null;
  } catch {
    return null;
  }
}

export interface AuthedRequest extends Request {
  user?: User;
}

export function requireAuth(req: AuthedRequest, res: Response, next: NextFunction) {
  const header = req.headers.authorization ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  const user = token ? verifyToken(token) : null;
  if (!user) {
    res.status(401).json({ error: { code: 'UNAUTHORIZED', message: 'Silakan masuk terlebih dahulu.' } });
    return;
  }
  req.user = user;
  next();
}

// Rate limit sederhana per IP untuk endpoint auth (anti brute-force dasar).
const hits = new Map<string, number[]>();
export function authRateLimit(req: Request, res: Response, next: NextFunction) {
  const key = req.ip ?? 'unknown';
  const now = Date.now();
  const recent = (hits.get(key) ?? []).filter((t) => now - t < 60_000);
  if (recent.length >= 30) {
    res.status(429).json({ error: { code: 'RATE_LIMITED', message: 'Terlalu banyak percobaan. Tunggu sebentar.' } });
    return;
  }
  recent.push(now);
  hits.set(key, recent);
  next();
}
