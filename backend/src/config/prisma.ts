import { PrismaClient } from '@prisma/client';
import { env } from './env.js';
import { AppError } from '../utils/app-error.js';

let prismaInstance: PrismaClient | null = null;

/**
 * Mengambil instance Prisma Client secara lazy.
 * Belum membuka koneksi database selama endpoint yang membutuhkan DB belum dipanggil.
 */
export function getPrismaClient(): PrismaClient {
  if (!env.isDatabaseConfigured || !env.DATABASE_URL) {
    throw new AppError(
      'Database PostgreSQL Neon belum dikonfigurasi. Isi DATABASE_URL di file backend/.env terlebih dahulu.',
      503,
      'DATABASE_NOT_CONFIGURED',
    );
  }

  if (!prismaInstance) {
    prismaInstance = new PrismaClient({
      log: env.NODE_ENV === 'development' ? ['warn', 'error'] : ['error'],
    });
  }

  return prismaInstance;
}

/**
 * Menutup koneksi Prisma dengan aman saat server dimatikan.
 */
export async function disconnectPrisma(): Promise<void> {
  if (!prismaInstance) return;
  await prismaInstance.$disconnect();
  prismaInstance = null;
}
