/**
 * Where files live on disk. Every item has a folder of its own:
 *   media/<id>/original.<ext>, frames/<n>.jpg, cover-960.jpg, cover-320.jpg
 * Paths handed out are relative to mediaRoot, for reply.sendFile.
 */
import { mkdir, rm } from 'node:fs/promises';
import { join, relative, resolve } from 'node:path';
import { MediaId } from '@mobilevid/shared';
import { config } from './config.ts';

export const uploadsDir = join(config.dataDir, 'uploads');
export const mediaRoot = join(config.dataDir, 'media');

export const coverSizes = { large: 960, small: 320 } as const;

export const rel = {
  original: (id: string, fileName: string) => `${id}/${fileName}`,
  frame: (id: string, fileName: string) => `${id}/frames/${fileName}`,
  cover: (id: string, size: keyof typeof coverSizes) => `${id}/cover-${coverSizes[size]}.jpg`,
};

/** The absolute path of [rel], refusing any that would leave mediaRoot. */
export function abs(rel: string): string {
  const path = resolve(mediaRoot, rel);
  const inside = relative(mediaRoot, path);
  if (!inside || inside.startsWith('..') || resolve(inside) === inside) {
    throw new Error('Path outside the media folder');
  }
  return path;
}

/** An item's folder; throws for an id that is not a plain name. */
function itemPath(id: string): string {
  return abs(MediaId.parse(id));
}

export async function ensureDirs() {
  await mkdir(uploadsDir, { recursive: true });
  await mkdir(mediaRoot, { recursive: true });
}

export async function itemDir(id: string) {
  const dir = itemPath(id);
  await mkdir(join(dir, 'frames'), { recursive: true });
  return dir;
}

export async function removeItem(id: string) {
  await rm(itemPath(id), { recursive: true, force: true });
}

/** "Lofi beat.MP3" to "mp3"; "bin" when there is none. */
export function extensionOf(name: string): string {
  const dot = name.lastIndexOf('.');
  const ext = dot < 0 ? '' : name.slice(dot + 1).toLowerCase();
  return /^[a-z0-9]{1,5}$/.test(ext) ? ext : 'bin';
}
