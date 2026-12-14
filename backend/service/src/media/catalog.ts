/**
 * Listing and shaping media for the app and the admin: search without
 * diacritics, tag filters, sorting and paging.
 */
import {
  type AdminMedia,
  AdminMediaListQuery,
  foldText,
  MediaListQuery,
  type Page,
  type PublicMedia,
  slugify,
  type Tag,
} from '@mobilevid/shared';
import { and, asc, count, desc, eq, ilike, inArray, type SQL, sql } from 'drizzle-orm';
import { db } from '../db/client.ts';
import { media, mediaFrame, mediaTag, tag } from '../db/schema.ts';

type Row = typeof media.$inferSelect;

/** The offset of a page, opaque to clients. */
export const encodeCursor = (offset: number) => Buffer.from(`o:${offset}`).toString('base64url');
export function decodeCursor(cursor: string | undefined): number {
  if (!cursor) return 0;
  const m = /^o:(\d+)$/.exec(Buffer.from(cursor, 'base64url').toString());
  return m ? Number(m[1]) : 0;
}

/** "%" and "_" match themselves in ILIKE. */
const likeEscape = (s: string) => s.replace(/[\\%_]/g, (c) => `\\${c}`);

export async function listMedia(
  raw: unknown,
  opts: { admin: boolean },
): Promise<{ rows: Row[]; nextCursor: string | null; total: number }> {
  // The app sees published items only; admins may filter by status.
  const q = opts.admin
    ? AdminMediaListQuery.parse(raw)
    : { ...MediaListQuery.parse(raw), status: 'published' as const };
  const where: SQL[] = [];
  if (q.status) where.push(eq(media.status, q.status));
  if (q.kind) where.push(eq(media.kind, q.kind));
  for (const word of foldText(q.q ?? '')
    .split(' ')
    .filter(Boolean)) {
    where.push(ilike(media.searchText, `%${likeEscape(word)}%`));
  }
  if (q.tags.length > 0) {
    const slugs = q.tags.map(slugify);
    where.push(
      inArray(
        media.id,
        db
          .select({ id: mediaTag.mediaId })
          .from(mediaTag)
          .innerJoin(tag, eq(tag.id, mediaTag.tagId))
          .where(inArray(tag.slug, slugs))
          .groupBy(mediaTag.mediaId)
          .having(sql`count(distinct ${mediaTag.tagId}) = ${slugs.length}`),
      ),
    );
  }
  const order = {
    newest: [desc(opts.admin ? media.createdAt : media.publishedAt), desc(media.id)],
    popular: [desc(media.downloads), desc(media.publishedAt)],
    title: [asc(media.title), asc(media.id)],
    duration: [asc(media.durationMs), asc(media.id)],
  }[q.sort];
  const filter = where.length > 0 ? and(...where) : undefined;
  const offset = decodeCursor(q.cursor);
  const [rows, [totalRow]] = await Promise.all([
    db
      .select()
      .from(media)
      .where(filter)
      .orderBy(...order)
      .limit(q.limit)
      .offset(offset),
    db.select({ n: count() }).from(media).where(filter),
  ]);
  const total = totalRow?.n ?? 0;
  const next = offset + rows.length;
  return { rows, total, nextCursor: next < total ? encodeCursor(next) : null };
}

export async function tagsOf(ids: string[]): Promise<Map<string, Tag[]>> {
  const out = new Map<string, Tag[]>();
  if (ids.length === 0) return out;
  const rows = await db
    .select({
      mediaId: mediaTag.mediaId,
      id: tag.id,
      name: tag.name,
      slug: tag.slug,
      color: tag.color,
    })
    .from(mediaTag)
    .innerJoin(tag, eq(tag.id, mediaTag.tagId))
    .where(inArray(mediaTag.mediaId, ids))
    .orderBy(asc(tag.name));
  for (const { mediaId, ...t } of rows) {
    const list = out.get(mediaId) ?? [];
    list.push(t);
    out.set(mediaId, list);
  }
  return out;
}

const base = (id: string) => `/api/v1/media/${id}`;

export function toPublic(row: Row, tags: Tag[]): PublicMedia {
  const hasCover = row.coverVersion > 0;
  return {
    id: row.id,
    kind: row.kind ?? 'video',
    title: row.title,
    description: row.description,
    fileName: row.originalName,
    mime: row.mime,
    size: row.size,
    sha256: row.sha256,
    durationMs: row.durationMs,
    width: row.width,
    height: row.height,
    fps: row.fps,
    videoCodec: row.videoCodec,
    audioCodec: row.audioCodec,
    bitrate: row.bitrate,
    sampleRate: row.sampleRate,
    channels: row.channels,
    tags,
    coverUrl: hasCover ? `${base(row.id)}/cover?v=${row.coverVersion}` : null,
    coverSmallUrl: hasCover ? `${base(row.id)}/cover?size=small&v=${row.coverVersion}` : null,
    previewUrl: `${base(row.id)}/preview`,
    downloadUrl: `${base(row.id)}/download`,
    waveform: row.waveform ?? null,
    downloads: row.downloads,
    publishedAt: row.publishedAt?.toISOString() ?? null,
  };
}

export async function toPublicPage(
  page: Awaited<ReturnType<typeof listMedia>>,
): Promise<Page<PublicMedia>> {
  const tags = await tagsOf(page.rows.map((r) => r.id));
  return {
    items: page.rows.map((r) => toPublic(r, tags.get(r.id) ?? [])),
    nextCursor: page.nextCursor,
    total: page.total,
  };
}

export async function toAdmin(row: Row, withFrames = true): Promise<AdminMedia> {
  const [tags, frames] = await Promise.all([
    tagsOf([row.id]),
    withFrames
      ? db
          .select()
          .from(mediaFrame)
          .where(eq(mediaFrame.mediaId, row.id))
          .orderBy(asc(mediaFrame.atMs))
      : Promise.resolve([]),
  ]);
  return {
    ...toPublic(row, tags.get(row.id) ?? []),
    status: row.status,
    originalName: row.originalName,
    error: row.error,
    coverFrameId: row.coverFrameId,
    frames: frames.map((f) => ({
      id: f.id,
      atMs: f.atMs,
      url: `${base(row.id)}/frames/${f.id}`,
    })),
    createdAt: row.createdAt.toISOString(),
    updatedAt: row.updatedAt.toISOString(),
  };
}

export async function toAdminPage(
  page: Awaited<ReturnType<typeof listMedia>>,
): Promise<Page<AdminMedia>> {
  const tags = await tagsOf(page.rows.map((r) => r.id));
  return {
    items: page.rows.map((r) => ({
      ...toPublic(r, tags.get(r.id) ?? []),
      status: r.status,
      originalName: r.originalName,
      error: r.error,
      coverFrameId: r.coverFrameId,
      frames: [],
      createdAt: r.createdAt.toISOString(),
      updatedAt: r.updatedAt.toISOString(),
    })),
    nextCursor: page.nextCursor,
    total: page.total,
  };
}

/** Refreshes the search text of [id] from its title, file name and tags. */
export async function refreshSearch(id: string) {
  const [row] = await db.select().from(media).where(eq(media.id, id));
  if (!row) return;
  const tags = (await tagsOf([id])).get(id) ?? [];
  const text = foldText(
    [row.title, row.originalName, row.description.slice(0, 500), ...tags.map((t) => t.name)].join(
      ' ',
    ),
  );
  await db.update(media).set({ searchText: text }).where(eq(media.id, id));
}

/** Sets the tags of [id] to [names], creating unknown ones. */
export async function setTags(id: string, names: string[]) {
  const ids = await ensureTags(names);
  await db.delete(mediaTag).where(eq(mediaTag.mediaId, id));
  if (ids.length > 0) {
    await db
      .insert(mediaTag)
      .values(ids.map((tagId) => ({ mediaId: id, tagId })))
      .onConflictDoNothing();
  }
}

export async function addTags(mediaIds: string[], names: string[]) {
  const ids = await ensureTags(names);
  const values = mediaIds.flatMap((mediaId) => ids.map((tagId) => ({ mediaId, tagId })));
  if (values.length > 0) await db.insert(mediaTag).values(values).onConflictDoNothing();
}

async function ensureTags(names: string[]): Promise<number[]> {
  const bySlug = new Map<string, string>();
  for (const n of names) {
    const slug = slugify(n);
    if (slug && !bySlug.has(slug)) bySlug.set(slug, n.trim());
  }
  if (bySlug.size === 0) return [];
  await db
    .insert(tag)
    .values([...bySlug].map(([slug, name]) => ({ slug, name })))
    .onConflictDoNothing();
  const rows = await db
    .select({ id: tag.id })
    .from(tag)
    .where(inArray(tag.slug, [...bySlug.keys()]));
  return rows.map((r) => r.id);
}

/** Tags with how many items have each; published ones only for the app. */
export async function tagCounts(opts: { admin: boolean }) {
  const n = opts.admin
    ? count(mediaTag.mediaId)
    : sql<number>`count(${media.id}) filter (where ${media.status} = 'published')`.mapWith(Number);
  const rows = await db
    .select({ id: tag.id, name: tag.name, slug: tag.slug, color: tag.color, count: n })
    .from(tag)
    .leftJoin(mediaTag, eq(mediaTag.tagId, tag.id))
    .leftJoin(media, eq(media.id, mediaTag.mediaId))
    .groupBy(tag.id)
    .orderBy(asc(tag.name));
  return opts.admin ? rows : rows.filter((r) => r.count > 0);
}
