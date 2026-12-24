import { env } from './env.js';
import { AppError } from '../utils/app-error.js';

// Prisma Client dimuat dinamis agar mode demo in-memory (biaya nol) tetap
// bisa build/jalan tanpa `prisma generate` dan tanpa database. Saat
// DATABASE_URL asli tersedia, jalankan `npm run prisma:generate` lalu
// adapter store Prisma dapat memakai client ini.
type PrismaLike = { $disconnect: () => Promise<void> };
let prismaInstance: PrismaLike | null = null;

export async function getPrismaClient(): Promise<PrismaLike> {
  if (!env.isDatabaseConfigured || !env.DATABASE_URL) {
    throw new AppError(
      'Database PostgreSQL belum dikonfigurasi. Isi DATABASE_URL di file backend/.env terlebih dahulu.',
      503,
      'DATABASE_NOT_CONFIGURED',
    );
  }
  if (!prismaInstance) {
    const mod = (await import('@prisma/client')) as unknown as {
      PrismaClient: new (opts?: unknown) => PrismaLike;
    };
    prismaInstance = new mod.PrismaClient({
      log: env.NODE_ENV === 'development' ? ['warn', 'error'] : ['error'],
    });
  }
  return prismaInstance;
}

export async function disconnectPrisma(): Promise<void> {
  if (!prismaInstance) return;
  await prismaInstance.$disconnect();
  prismaInstance = null;
}
