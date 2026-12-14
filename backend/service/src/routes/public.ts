import { and, eq, sql } from 'drizzle-orm';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import { currentAdmin } from '../auth.ts';
import { db } from '../db/client.ts';
import { media, mediaFrame } from '../db/schema.ts';
import { listMedia, tagCounts, tagsOf, toPublic, toPublicPage } from '../media/catalog.ts';
import { rel } from '../storage.ts';

type IdParams = { Params: { id: string } };

/** An item the request may see: published, or any for an admin. */
async function visible(req: FastifyRequest, id: string) {
  const [row] = await db.select().from(media).where(eq(media.id, id));
  if (!row) return null;
  if (row.status === 'published') return row;
  return (await currentAdmin(req)) ? row : null;
}

const notFound = (reply: FastifyReply) => reply.code(404).send({ error: 'Not found' });

/** For a "filename*" header part: keeps Vietnamese names intact. */
const contentDisposition = (kind: 'inline' | 'attachment', name: string) =>
  `${kind}; filename="${name.replace(/[^\x20-\x7e]|"/g, '_')}"; filename*=UTF-8''${encodeURIComponent(name)}`;

export async function publicRoutes(app: FastifyInstance) {
  app.get('/api/v1/health', async () => ({ ok: true }));

  app.get('/api/v1/media', async (req) =>
    toPublicPage(await listMedia(req.query, { admin: false })),
  );

  app.get<IdParams>('/api/v1/media/:id', async (req, reply) => {
    const row = await visible(req, req.params.id);
    if (row?.status !== 'published') return notFound(reply);
    const tags = await tagsOf([row.id]);
    return toPublic(row, tags.get(row.id) ?? []);
  });

  app.get<IdParams & { Querystring: { size?: string } }>(
    '/api/v1/media/:id/cover',
    async (req, reply) => {
      const row = await visible(req, req.params.id);
      if (!row || row.coverVersion === 0) return notFound(reply);
      const size = req.query.size === 'small' ? 'small' : 'large';
      // The URL carries the cover's version, so it can be cached for good.
      return reply.sendFile(rel.cover(row.id, size), { maxAge: '365d', immutable: true });
    },
  );

  app.get<IdParams & { Params: { frameId: string } }>(
    '/api/v1/media/:id/frames/:frameId',
    async (req, reply) => {
      const row = await visible(req, req.params.id);
      if (!row) return notFound(reply);
      const [frame] = await db
        .select()
        .from(mediaFrame)
        .where(
          and(eq(mediaFrame.mediaId, row.id), eq(mediaFrame.id, Number(req.params.frameId) || 0)),
        );
      if (!frame) return notFound(reply);
      return reply.sendFile(rel.frame(row.id, frame.fileName), { maxAge: '1d' });
    },
  );

  // Streams with Range support, for players to seek.
  app.get<IdParams>('/api/v1/media/:id/preview', async (req, reply) => {
    const row = await visible(req, req.params.id);
    if (!row) return notFound(reply);
    reply.header('content-disposition', contentDisposition('inline', row.originalName));
    reply.type(row.mime);
    return reply.sendFile(rel.original(row.id, row.fileName), { maxAge: '1h' });
  });

  app.get<IdParams>('/api/v1/media/:id/download', async (req, reply) => {
    const row = await visible(req, req.params.id);
    if (!row) return notFound(reply);
    // Count a download once, not for every resumed range.
    const range = req.headers.range;
    if (!range || /^bytes=0-/.test(range)) {
      await db
        .update(media)
        .set({ downloads: sql`${media.downloads} + 1` })
        .where(eq(media.id, row.id));
    }
    reply.header('content-disposition', contentDisposition('attachment', row.originalName));
    reply.header('x-content-sha256', row.sha256);
    reply.type(row.mime);
    return reply.sendFile(rel.original(row.id, row.fileName), { maxAge: '1h' });
  });

  app.get('/api/v1/tags', async () => tagCounts({ admin: false }));
}
