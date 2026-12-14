import { existsSync } from 'node:fs';
import { join } from 'node:path';
import cookie from '@fastify/cookie';
import multipart from '@fastify/multipart';
import rateLimit from '@fastify/rate-limit';
import fastifyStatic from '@fastify/static';
import Fastify from 'fastify';
import { ZodError } from 'zod';
import { config } from './config.ts';
import { adminRoutes } from './routes/admin.ts';
import { publicRoutes } from './routes/public.ts';
import { uploadRoutes } from './routes/uploads.ts';
import { mediaRoot } from './storage.ts';

export async function buildApp() {
  const app = Fastify({
    logger: config.production ? true : { level: 'info' },
    trustProxy: config.trustProxy,
    bodyLimit: 1024 * 1024,
  });

  app.setErrorHandler((err, req, reply) => {
    if (err instanceof ZodError) {
      return reply.code(400).send({ error: 'Invalid request', issues: err.issues });
    }
    const e = err as Error & { statusCode?: number };
    const status = e.statusCode ?? 500;
    if (status >= 500) req.log.error(e);
    return reply.code(status).send({ error: status >= 500 ? 'Server error' : e.message });
  });

  await app.register(cookie, { secret: config.cookieSecret });
  await app.register(multipart);
  // The app's catalog is public for now: a generous limit per address.
  await app.register(rateLimit, { max: 300, timeWindow: '1 minute' });

  // Media files, sent with Range support. Not served by path: routes check
  // each item may be seen first.
  await app.register(fastifyStatic, { root: mediaRoot, serve: false });

  await app.register(publicRoutes);
  await app.register(adminRoutes);
  await app.register(uploadRoutes);

  // The admin's single-page app.
  if (existsSync(join(config.adminDist, 'index.html'))) {
    await app.register(fastifyStatic, {
      root: config.adminDist,
      prefix: '/admin/',
      decorateReply: false,
    });
    app.get('/', (_req, reply) => reply.redirect('/admin/'));
    app.setNotFoundHandler((req, reply) => {
      if (req.method === 'GET' && req.url.startsWith('/admin/')) {
        return reply.sendFile('index.html', config.adminDist);
      }
      return reply.code(404).send({ error: 'Not found' });
    });
  }

  return app;
}
