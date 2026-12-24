import { createHttpServer } from './app.js';
import { env } from './config/env.js';
import { logger } from './config/logger.js';
import { disconnectPrisma } from './config/prisma.js';

const server = createHttpServer();

server.listen(env.PORT, '0.0.0.0', () => {
  logger.info('Server THRIDS PARTY berjalan', {
    port: env.PORT,
    environment: env.NODE_ENV,
    dataMode: env.isDatabaseConfigured ? 'database-configured' : 'in-memory-demo',
    googleLogin: env.isGoogleConfigured,
    turn: env.isTurnConfigured,
  });
  if (!env.isJwtConfigured) {
    logger.warn('JWT_SECRET belum diisi: memakai secret pengembangan. Wajib diganti sebelum publik.');
  }
});

function shutdown(signal: string): void {
  logger.info('Menerima sinyal berhenti, menutup server...', { signal });
  server.close(async () => {
    await disconnectPrisma();
    logger.info('Server berhasil ditutup.');
    process.exit(0);
  });
}

process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));
