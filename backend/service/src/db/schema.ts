import { sql } from 'drizzle-orm';
import {
  bigint,
  index,
  integer,
  jsonb,
  pgTable,
  primaryKey,
  real,
  serial,
  text,
  timestamp,
} from 'drizzle-orm/pg-core';

export const adminUser = pgTable('admin_user', {
  id: serial('id').primaryKey(),
  email: text('email').notNull().unique(),
  /** Shown in the admin instead of the email. */
  name: text('name').notNull().default(''),
  passwordHash: text('password_hash').notNull(),
  role: text('role', { enum: ['owner', 'editor'] })
    .notNull()
    .default('editor'),
  createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
});

/** Admin sign-ins. The id is a SHA-256 of the cookie's token. */
export const session = pgTable('session', {
  id: text('id').primaryKey(),
  userId: integer('user_id')
    .notNull()
    .references(() => adminUser.id, { onDelete: 'cascade' }),
  expiresAt: timestamp('expires_at', { withTimezone: true }).notNull(),
});

export const media = pgTable(
  'media',
  {
    /** The tus upload id, so the admin knows it as soon as the upload ends. */
    id: text('id').primaryKey(),
    kind: text('kind', { enum: ['video', 'audio'] }),
    status: text('status', { enum: ['processing', 'draft', 'published', 'failed'] })
      .notNull()
      .default('processing'),
    title: text('title').notNull(),
    description: text('description').notNull().default(''),
    /** Title, file name and tags folded by foldText, for search. */
    searchText: text('search_text').notNull().default(''),
    originalName: text('original_name').notNull(),
    /** The original's file name in the item's folder. */
    fileName: text('file_name').notNull(),
    mime: text('mime').notNull(),
    size: bigint('size', { mode: 'number' }).notNull(),
    sha256: text('sha256').notNull().default(''),
    durationMs: integer('duration_ms'),
    width: integer('width'),
    height: integer('height'),
    fps: real('fps'),
    videoCodec: text('video_codec'),
    audioCodec: text('audio_codec'),
    bitrate: integer('bitrate'),
    sampleRate: integer('sample_rate'),
    channels: integer('channels'),
    waveform: jsonb('waveform').$type<number[]>(),
    coverFrameId: integer('cover_frame_id'),
    /** Bumped on every new cover, so its URL changes and caches refresh. */
    coverVersion: integer('cover_version').notNull().default(0),
    error: text('error'),
    downloads: integer('downloads').notNull().default(0),
    createdBy: integer('created_by').references(() => adminUser.id, { onDelete: 'set null' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
    publishedAt: timestamp('published_at', { withTimezone: true }),
  },
  (t) => [
    index('media_status_created_idx').on(t.status, t.createdAt),
    index('media_search_trgm_idx').using('gin', sql`${t.searchText} gin_trgm_ops`),
  ],
);

/** Frames of a video offered as its cover. */
export const mediaFrame = pgTable('media_frame', {
  id: serial('id').primaryKey(),
  mediaId: text('media_id')
    .notNull()
    .references(() => media.id, { onDelete: 'cascade' }),
  atMs: integer('at_ms').notNull(),
  fileName: text('file_name').notNull(),
});

export const tag = pgTable('tag', {
  id: serial('id').primaryKey(),
  name: text('name').notNull().unique(),
  slug: text('slug').notNull().unique(),
  color: text('color'),
});

export const mediaTag = pgTable(
  'media_tag',
  {
    mediaId: text('media_id')
      .notNull()
      .references(() => media.id, { onDelete: 'cascade' }),
    tagId: integer('tag_id')
      .notNull()
      .references(() => tag.id, { onDelete: 'cascade' }),
  },
  (t) => [primaryKey({ columns: [t.mediaId, t.tagId] }), index('media_tag_tag_idx').on(t.tagId)],
);
