/**
 * Where files live on disk. Every item has a folder of its own:
 *   media/<id>/original.<ext>, frames/<n>.jpg, cover-960.jpg, cover-320.jpg
 * Paths handed out are relative to mediaRoot, for reply.sendFile.
 */
import { mkdir, rm } from 'node:fs/promises';
import { join } from 'node:path';
import { config } from './config.ts';

export const uploadsDir = join(config.dataDir, 'uploads');
export const mediaRoot = join(config.dataDir, 'media');

export const coverSizes = { large: 960, small: 320 } as const;

export const rel = {
  original: (id: string, fileName: string) => `${id}/${fileName}`,
  frame: (id: string, fileName: string) => `${id}/frames/${fileName}`,
  cover: (id: string, size: keyof typeof coverSizes) => `${id}/cover-${coverSizes[size]}.jpg`,
};

export const abs = (relative: string) => join(mediaRoot, relative);

export async function ensureDirs() {
  await mkdir(uploadsDir, { recursive: true });
  await mkdir(mediaRoot, { recursive: true });
}

export async function itemDir(id: string) {
  const dir = join(mediaRoot, id);
  await mkdir(join(dir, 'frames'), { recursive: true });
  return dir;
}

export const removeItem = (id: string) => rm(join(mediaRoot, id), { recursive: true, force: true });

/** "Lofi beat.MP3" to "mp3"; "bin" when there is none. */
export function extensionOf(name: string): string {
  const dot = name.lastIndexOf('.');
  const ext = dot < 0 ? '' : name.slice(dot + 1).toLowerCase();
  return /^[a-z0-9]{1,5}$/.test(ext) ? ext : 'bin';
}
