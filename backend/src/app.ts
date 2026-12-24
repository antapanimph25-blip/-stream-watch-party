import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import http from 'node:http';
import { env } from './config/env.js';
import { errorHandler, notFoundHandler } from './middleware/error.middleware.js';
import { healthRouter } from './modules/health/health.routes.js';
import { attachRealtime } from './realtime.js';
import { api } from './routes.js';

export function createApp() {
  const app = express();
  app.use(helmet());
  app.use(cors({ origin: env.corsOrigins }));
  app.use(express.json({ limit: '1mb' }));
  app.get('/', (_req, res) => {
    res.status(200).json({
      app: 'THRIDS PARTY',
      message: 'THRIDS PARTY API aktif.',
      health: '/health',
      api: '/api',
    });
  });
  app.use('/health', healthRouter);
  app.use('/api', api);
  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}

/** Server HTTP + Socket.IO realtime (chat, presence, sync, signaling WebRTC). */
export function createHttpServer() {
  const server = http.createServer(createApp());
  attachRealtime(server);
  return server;
}
