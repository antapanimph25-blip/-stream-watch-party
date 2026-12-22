import http from 'node:http';
import { createApp } from './app.js';
import { env } from './config/env.js';
import { logger } from './config/logger.js';
import { disconnectPrisma } from './config/prisma.js';

const app = createApp();
const server = http.createServer(app);

server.listen(env.PORT, () => {
  logger.info('Server backend Stream & Watch Party berjalan', {
    port: env.PORT,
    environment: env.NODE_ENV,
    databaseProvider: 'neon',
    databaseConfigured: env.isDatabaseConfigured,
  });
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
