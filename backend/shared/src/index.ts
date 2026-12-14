/**
 * The shapes the service sends and accepts, shared by the service and the
 * admin so neither drifts from the other. The Flutter app mirrors the
 * public ones by hand.
 */
import { z } from 'zod';

/** A media id: the tus upload id. Also a folder name, so nothing else. */
export const MediaId = z.string().regex(/^[A-Za-z0-9_-]{1,64}$/);

export const mediaKinds = ['video', 'audio'] as const;
export const MediaKind = z.enum(mediaKinds);
export type MediaKind = z.infer<typeof MediaKind>;

/** processing: being probed. draft: ready, hidden from the app. */
export const mediaStatuses = ['processing', 'draft', 'published', 'failed'] as const;
export const MediaStatus = z.enum(mediaStatuses);
export type MediaStatus = z.infer<typeof MediaStatus>;

export const Tag = z.object({
  id: z.number().int(),
  name: z.string(),
  slug: z.string(),
  color: z.string().nullable(),
});
export type Tag = z.infer<typeof Tag>;

export const TagWithCount = Tag.extend({ count: z.number().int() });
export type TagWithCount = z.infer<typeof TagWithCount>;

/** What FFprobe found. Sizes are display sizes, rotation applied. */
export const MediaInfo = z.object({
  durationMs: z.number().int().nullable(),
  width: z.number().int().nullable(),
  height: z.number().int().nullable(),
  fps: z.number().nullable(),
  videoCodec: z.string().nullable(),
  audioCodec: z.string().nullable(),
  bitrate: z.number().int().nullable(),
  sampleRate: z.number().int().nullable(),
  channels: z.number().int().nullable(),
});
export type MediaInfo = z.infer<typeof MediaInfo>;

/** One item as the app sees it. URLs are relative to the service. */
export const PublicMedia = MediaInfo.extend({
  id: z.string(),
  kind: MediaKind,
  title: z.string(),
  description: z.string(),
  /** The uploaded file's name, for its extension when saved. */
  fileName: z.string(),
  mime: z.string(),
  size: z.number().int(),
  sha256: z.string(),
  tags: z.array(Tag),
  coverUrl: z.string().nullable(),
  coverSmallUrl: z.string().nullable(),
  previewUrl: z.string(),
  downloadUrl: z.string(),
  /** Peak levels 0-255 across the sound, for audio. */
  waveform: z.array(z.number().int()).nullable(),
  downloads: z.number().int(),
  publishedAt: z.string().nullable(),
});
export type PublicMedia = z.infer<typeof PublicMedia>;

export const Frame = z.object({
  id: z.number().int(),
  atMs: z.number().int(),
  url: z.string(),
});
export type Frame = z.infer<typeof Frame>;

export const AdminMedia = PublicMedia.extend({
  status: MediaStatus,
  originalName: z.string(),
  error: z.string().nullable(),
  coverFrameId: z.number().int().nullable(),
  frames: z.array(Frame),
  createdAt: z.string(),
  updatedAt: z.string(),
});
export type AdminMedia = z.infer<typeof AdminMedia>;

export const mediaSorts = ['newest', 'popular', 'title', 'duration'] as const;
export const MediaSort = z.enum(mediaSorts);
export type MediaSort = z.infer<typeof MediaSort>;

/** Comma-separated in the query string. */
const csv = z
  .string()
  .optional()
  .transform((s) => (s ? s.split(',').filter(Boolean) : []));

export const MediaListQuery = z.object({
  q: z.string().trim().max(200).optional(),
  kind: MediaKind.optional(),
  /** Tag slugs; an item must have all of them. */
  tags: csv,
  sort: MediaSort.default('newest'),
  cursor: z.string().optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});
export type MediaListQuery = z.input<typeof MediaListQuery>;

export const AdminMediaListQuery = MediaListQuery.extend({
  status: MediaStatus.optional(),
});
export type AdminMediaListQuery = z.input<typeof AdminMediaListQuery>;

export const Page = <T extends z.ZodType>(item: T) =>
  z.object({
    items: z.array(item),
    /** Pass back as cursor for the next page; null at the end. */
    nextCursor: z.string().nullable(),
    total: z.number().int(),
  });
export type Page<T> = { items: T[]; nextCursor: string | null; total: number };

export const MediaUpdate = z.object({
  title: z.string().trim().min(1).max(200).optional(),
  description: z.string().max(5000).optional(),
  status: z.enum(['draft', 'published']).optional(),
  /** Tag names; unknown ones are created. */
  tags: z.array(z.string().trim().min(1).max(40)).max(30).optional(),
});
export type MediaUpdate = z.infer<typeof MediaUpdate>;

export const CoverFromFrame = z.object({ frameId: z.number().int() });

export const BulkAction = z.discriminatedUnion('action', [
  z.object({ action: z.literal('publish'), ids: z.array(MediaId).min(1) }),
  z.object({ action: z.literal('unpublish'), ids: z.array(MediaId).min(1) }),
  z.object({ action: z.literal('delete'), ids: z.array(MediaId).min(1) }),
  z.object({
    action: z.literal('addTags'),
    ids: z.array(MediaId).min(1),
    tags: z.array(z.string().trim().min(1).max(40)).min(1),
  }),
]);
export type BulkAction = z.infer<typeof BulkAction>;

export const TagInput = z.object({
  name: z.string().trim().min(1).max(40),
  color: z
    .string()
    .regex(/^#[0-9a-fA-F]{6}$/)
    .nullable()
    .optional(),
});
export type TagInput = z.infer<typeof TagInput>;

export const Login = z.object({
  email: z.email(),
  password: z.string().min(1).max(200),
});
export type Login = z.infer<typeof Login>;

export const AdminUser = z.object({
  id: z.number().int(),
  email: z.string(),
  name: z.string(),
  role: z.enum(['owner', 'editor']),
});
export type AdminUser = z.infer<typeof AdminUser>;

/** Passwords of at least this many characters. */
export const minPasswordLength = 10;

/** A new email needs the current password, as it signs in. */
export const ProfileUpdate = z.object({
  name: z.string().trim().max(80),
  email: z.email().max(200),
  currentPassword: z.string().max(200).optional(),
});
export type ProfileUpdate = z.infer<typeof ProfileUpdate>;

export const PasswordChange = z.object({
  currentPassword: z.string().min(1).max(200),
  newPassword: z.string().min(minPasswordLength).max(200),
});
export type PasswordChange = z.infer<typeof PasswordChange>;

/**
 * Lower case, without Vietnamese or other diacritics, so "lac nhau"
 * finds "Lạc nhau".
 */
export function foldText(s: string): string {
  return s
    .normalize('NFD')
    .replace(/\p{Diacritic}/gu, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

/** A tag name as it goes in a URL: "Nhạc nền" to "nhac-nen". */
export function slugify(s: string): string {
  return foldText(s)
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '');
}
