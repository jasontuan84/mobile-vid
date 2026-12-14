/** The admin's API: sign-in, managing media and tags. All but login need a session. */
import { createWriteStream } from 'node:fs';
import { rm } from 'node:fs/promises';
import { join } from 'node:path';
import { pipeline } from 'node:stream/promises';
import {
  type AdminUser,
  BulkAction,
  CoverFromFrame,
  Login,
  MediaUpdate,
  PasswordChange,
  ProfileUpdate,
  slugify,
  TagInput,
} from '@mobilevid/shared';
import { and, eq, inArray } from 'drizzle-orm';
import type { FastifyInstance } from 'fastify';
import { changePassword, requireAdmin, signIn, signOut, updateProfile } from '../auth.ts';
import { db } from '../db/client.ts';
import { media, mediaFrame, mediaTag, tag } from '../db/schema.ts';
import {
  addTags,
  listMedia,
  refreshSearch,
  setTags,
  tagCounts,
  toAdmin,
  toAdminPage,
} from '../media/catalog.ts';
import { coverFromFrame, coverFromImage, enqueue } from '../media/process.ts';
import { itemDir, removeItem } from '../storage.ts';

type IdParams = { Params: { id: string } };

export async function adminRoutes(app: FastifyInstance) {
  app.post(
    '/api/v1/admin/auth/login',
    { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } },
    async (req, reply) => {
      const { email, password } = Login.parse(req.body);
      const user = await signIn(email, password, req.ip, reply, (m) => req.log.warn(m));
      if (!user) return reply.code(401).send({ error: 'Wrong email or password' });
      return user;
    },
  );

  // Everything below needs a signed-in admin.
  await app.register(async (admin) => {
    admin.addHook('preHandler', requireAdmin);

    admin.post('/api/v1/admin/auth/logout', async (req, reply) => {
      await signOut(req, reply);
      return { ok: true };
    });

    admin.get('/api/v1/admin/auth/me', async (req) => req.admin);

    // Name and email. A new email needs the current password.
    admin.patch(
      '/api/v1/admin/auth/me',
      { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } },
      async (req) => {
        const body = ProfileUpdate.parse(req.body);
        return updateProfile(req, req.admin as AdminUser, body);
      },
    );

    // Checks the current password, so limited like sign-in.
    admin.post(
      '/api/v1/admin/auth/password',
      { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } },
      async (req) => {
        const { currentPassword, newPassword } = PasswordChange.parse(req.body);
        await changePassword(req, req.admin as AdminUser, currentPassword, newPassword);
        return { ok: true };
      },
    );

    admin.get('/api/v1/admin/media', async (req) =>
      toAdminPage(await listMedia(req.query, { admin: true })),
    );

    admin.get<IdParams>('/api/v1/admin/media/:id', async (req, reply) => {
      const [row] = await db.select().from(media).where(eq(media.id, req.params.id));
      if (!row) return reply.code(404).send({ error: 'Not found' });
      return toAdmin(row);
    });

    admin.patch<IdParams>('/api/v1/admin/media/:id', async (req, reply) => {
      const body = MediaUpdate.parse(req.body);
      const [row] = await db.select().from(media).where(eq(media.id, req.params.id));
      if (!row) return reply.code(404).send({ error: 'Not found' });
      if (body.status && row.status !== 'draft' && row.status !== 'published') {
        return reply.code(409).send({ error: 'This item is not ready yet' });
      }
      await db
        .update(media)
        .set({
          title: body.title,
          description: body.description,
          status: body.status,
          publishedAt: body.status === 'published' && !row.publishedAt ? new Date() : undefined,
          updatedAt: new Date(),
        })
        .where(eq(media.id, row.id));
      if (body.tags) await setTags(row.id, body.tags);
      await refreshSearch(row.id);
      const [fresh] = await db.select().from(media).where(eq(media.id, row.id));
      return toAdmin(fresh ?? row);
    });

    admin.delete<IdParams>('/api/v1/admin/media/:id', async (req, reply) => {
      const gone = await db
        .delete(media)
        .where(eq(media.id, req.params.id))
        .returning({ id: media.id });
      if (gone.length === 0) return reply.code(404).send({ error: 'Not found' });
      await Promise.all(gone.map((r) => removeItem(r.id)));
      return { ok: true };
    });

    admin.post<IdParams>('/api/v1/admin/media/:id/reprocess', async (req, reply) => {
      const [row] = await db
        .update(media)
        .set({ status: 'processing', error: null })
        .where(eq(media.id, req.params.id))
        .returning();
      if (!row) return reply.code(404).send({ error: 'Not found' });
      enqueue(row.id, (m, e) => req.log.error(e, m));
      return toAdmin(row);
    });

    // A frame of the video becomes its cover.
    admin.put<IdParams>('/api/v1/admin/media/:id/cover', async (req, reply) => {
      const { frameId } = CoverFromFrame.parse(req.body);
      const [frame] = await db
        .select()
        .from(mediaFrame)
        .where(and(eq(mediaFrame.id, frameId), eq(mediaFrame.mediaId, req.params.id)));
      if (!frame) return reply.code(404).send({ error: 'No such frame' });
      await coverFromFrame(req.params.id, frame.fileName);
      return bumpCover(req.params.id, frameId);
    });

    // A picture of the admin's own becomes the cover.
    admin.post<IdParams>('/api/v1/admin/media/:id/cover', async (req, reply) => {
      const [row] = await db
        .select({ id: media.id })
        .from(media)
        .where(eq(media.id, req.params.id));
      if (!row) return reply.code(404).send({ error: 'Not found' });
      const file = await req.file({ limits: { fileSize: 20 * 1024 * 1024 } });
      if (!file?.mimetype.startsWith('image/')) {
        return reply.code(400).send({ error: 'Send a picture' });
      }
      const dir = await itemDir(row.id);
      const tmp = join(dir, 'frames', '.upload');
      await pipeline(file.file, createWriteStream(tmp));
      try {
        await coverFromImage(row.id, tmp);
      } catch {
        return reply.code(400).send({ error: 'This picture could not be read' });
      } finally {
        await rm(tmp, { force: true });
      }
      return bumpCover(row.id, null);
    });

    admin.post('/api/v1/admin/media/bulk', async (req) => {
      const body = BulkAction.parse(req.body);
      const ids = body.ids;
      switch (body.action) {
        case 'publish': {
          const rows = await db
            .select({ id: media.id, status: media.status, publishedAt: media.publishedAt })
            .from(media)
            .where(inArray(media.id, ids));
          for (const r of rows) {
            if (r.status !== 'draft' && r.status !== 'published') continue;
            await db
              .update(media)
              .set({ status: 'published', publishedAt: r.publishedAt ?? new Date() })
              .where(eq(media.id, r.id));
          }
          break;
        }
        case 'unpublish':
          await db
            .update(media)
            .set({ status: 'draft' })
            .where(and(inArray(media.id, ids), eq(media.status, 'published')));
          break;
        case 'delete': {
          // Only folders of items that existed.
          const gone = await db
            .delete(media)
            .where(inArray(media.id, ids))
            .returning({ id: media.id });
          await Promise.all(gone.map((r) => removeItem(r.id)));
          break;
        }
        case 'addTags':
          await addTags(ids, body.tags);
          await Promise.all(ids.map(refreshSearch));
          break;
      }
      return { ok: true };
    });

    admin.get('/api/v1/admin/tags', async () => tagCounts({ admin: true }));

    admin.post('/api/v1/admin/tags', async (req, reply) => {
      const body = TagInput.parse(req.body);
      const [row] = await db
        .insert(tag)
        .values({ name: body.name, slug: slugify(body.name), color: body.color ?? null })
        .onConflictDoNothing()
        .returning();
      if (!row) return reply.code(409).send({ error: 'A tag of this name exists' });
      return row;
    });

    admin.patch<IdParams>('/api/v1/admin/tags/:id', async (req, reply) => {
      const body = TagInput.parse(req.body);
      const id = Number(req.params.id);
      try {
        const [row] = await db
          .update(tag)
          .set({ name: body.name, slug: slugify(body.name), color: body.color ?? null })
          .where(eq(tag.id, id))
          .returning();
        if (!row) return reply.code(404).send({ error: 'Not found' });
        await refreshTagged(id);
        return row;
      } catch {
        return reply.code(409).send({ error: 'A tag of this name exists' });
      }
    });

    admin.delete<IdParams>('/api/v1/admin/tags/:id', async (req) => {
      const id = Number(req.params.id);
      const tagged = await taggedWith(id);
      await db.delete(tag).where(eq(tag.id, id));
      await Promise.all(tagged.map(refreshSearch));
      return { ok: true };
    });
  });
}

async function bumpCover(id: string, frameId: number | null) {
  const [row] = await db.select().from(media).where(eq(media.id, id));
  if (!row) throw new Error('Not found');
  const [fresh] = await db
    .update(media)
    .set({ coverFrameId: frameId, coverVersion: row.coverVersion + 1, updatedAt: new Date() })
    .where(eq(media.id, id))
    .returning();
  return toAdmin(fresh ?? row);
}

async function taggedWith(tagId: number): Promise<string[]> {
  const rows = await db
    .select({ id: mediaTag.mediaId })
    .from(mediaTag)
    .where(eq(mediaTag.tagId, tagId));
  return rows.map((r) => r.id);
}

async function refreshTagged(tagId: number) {
  await Promise.all((await taggedWith(tagId)).map(refreshSearch));
}
