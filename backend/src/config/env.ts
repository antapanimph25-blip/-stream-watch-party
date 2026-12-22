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
  corsOrigins:
    parsed.data.CORS_ORIGIN.trim() === '*'
      ? '*'
      : parsed.data.CORS_ORIGIN.split(',')
          .map((origin) => origin.trim())
          .filter(Boolean),
};
