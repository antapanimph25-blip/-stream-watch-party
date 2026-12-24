import { Router } from 'express';
import { env } from '../../config/env.js';

export const healthRouter = Router();

healthRouter.get('/', (_req, res) => {
  res.status(200).json({
    status: 'ok',
    service: 'stream-watch-party-api',
    app: 'THRIDS PARTY',
    environment: env.NODE_ENV,
    timestamp: new Date().toISOString(),
    uptimeSeconds: Math.round(process.uptime() * 100) / 100,
    database: {
      engine: 'postgresql',
      provider: 'neon',
      orm: 'prisma',
      configured: env.isDatabaseConfigured,
      directUrlConfigured: env.isDirectDatabaseUrlConfigured,
      status: env.isDatabaseConfigured ? 'configured_not_connected' : 'in_memory_demo',
    },
  });
});
