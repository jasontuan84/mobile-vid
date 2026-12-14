/**
 * Resumable uploads with the tus protocol: a dropped connection picks up
 * where it stopped. A finished upload becomes a media item named by the
 * upload's id, then is processed in the background.
 */
import { rename, rm } from 'node:fs/promises';
import { join } from 'node:path';
import { FileStore } from '@tus/file-store';
import { Server } from '@tus/server';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { requireAdmin } from '../auth.ts';
import { config } from '../config.ts';
import { db } from '../db/client.ts';
import { media } from '../db/schema.ts';
import { refreshSearch } from '../media/catalog.ts';
import { enqueue } from '../media/process.ts';
import { abs, extensionOf, itemDir, rel, uploadsDir } from '../storage.ts';

const path = '/api/v1/admin/uploads';

const reject = (body: string) => ({ status_code: 400, body });

export async function uploadRoutes(app: FastifyInstance) {
  const tus = new Server({
    path,
    datastore: new FileStore({ directory: uploadsDir }),
    maxSize: config.maxUploadBytes,
    respectForwardedHeaders: true,
    relativeLocation: true,
    async onUploadCreate(_req, upload) {
      const type = upload.metadata?.filetype ?? '';
      if (!upload.metadata?.filename) throw reject('Missing file name');
      if (!type.startsWith('video/') && !type.startsWith('audio/')) {
        throw reject('Only videos and sounds can be uploaded');
      }
      return {};
    },
    async onUploadFinish(_req, upload) {
      const name = upload.metadata?.filename ?? 'upload';
      const fileName = `original.${extensionOf(name)}`;
      await itemDir(upload.id);
      await rename(join(uploadsDir, upload.id), abs(rel.original(upload.id, fileName)));
      await rm(join(uploadsDir, `${upload.id}.json`), { force: true });
      const dot = name.lastIndexOf('.');
      await db.insert(media).values({
        id: upload.id,
        title: (dot > 0 ? name.slice(0, dot) : name).slice(0, 200),
        originalName: name,
        fileName,
        mime: upload.metadata?.filetype ?? 'application/octet-stream',
        size: upload.size ?? upload.offset,
      });
      await refreshSearch(upload.id);
      enqueue(upload.id, (m, e) => app.log.error(e, m));
      return {};
    },
  });

  // tus reads the body itself.
  app.addContentTypeParser('application/offset+octet-stream', (_req, _payload, done) => done(null));

  await app.register(async (scope) => {
    scope.addHook('preHandler', requireAdmin);
    const handle = async (req: FastifyRequest, reply: FastifyReply) => {
      reply.hijack();
      await tus.handle(req.raw, reply.raw);
    };
    scope.all(path, handle);
    scope.all(`${path}/*`, handle);
  });
}
