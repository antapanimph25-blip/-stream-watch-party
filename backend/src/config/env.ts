import 'dotenv/config';
import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  CORS_ORIGIN: z.string().default('*'),
  DATABASE_URL: z.string().optional(),
  DIRECT_URL: z.string().optional(),
  JWT_SECRET: z.string().optional(),
  JWT_EXPIRES_IN: z.string().default('7d'),
  // Login Google: isi OAuth Web Client ID untuk mengaktifkan verifikasi ID token.
  GOOGLE_CLIENT_ID: z.string().optional(),
  // WebRTC: STUN gratis bawaan; TURN opsional (isi bila punya server TURN).
  TURN_URL: z.string().optional(),
  TURN_USERNAME: z.string().optional(),
  TURN_CREDENTIAL: z.string().optional(),
  REFERRAL_REWARD_COINS: z.coerce.number().int().min(0).default(50),
  SEED_DEMO_ROOMS: z.string().default('true'),
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  console.error('Konfigurasi environment tidak valid:', parsed.error.flatten().fieldErrors);
  process.exit(1);
}

const placeholderMarkers = [
  'USER_NEON',
  'PASSWORD_NEON',
  'HOST_POOLED',
  'HOST_DIRECT',
  'NAMA_DATABASE',
  'GANTI_USER_DB',
  'GANTI_PASSWORD_DB',
  'GANTI_DENGAN_STRING_ACAK',
];

function isRealValue(value: string | undefined): boolean {
  if (!value || value.trim().length === 0) return false;
  return !placeholderMarkers.some((marker) => value.includes(marker));
}

export const env = {
  ...parsed.data,
  isDatabaseConfigured: isRealValue(parsed.data.DATABASE_URL),
  isDirectDatabaseUrlConfigured: isRealValue(parsed.data.DIRECT_URL),
  isJwtConfigured: isRealValue(parsed.data.JWT_SECRET),
  isGoogleConfigured: isRealValue(parsed.data.GOOGLE_CLIENT_ID),
  isTurnConfigured:
    isRealValue(parsed.data.TURN_URL) &&
    isRealValue(parsed.data.TURN_USERNAME) &&
    isRealValue(parsed.data.TURN_CREDENTIAL),
  corsOrigins:
    parsed.data.CORS_ORIGIN.trim() === '*'
      ? '*'
      : parsed.data.CORS_ORIGIN.split(',')
          .map((origin) => origin.trim())
          .filter(Boolean),
};
