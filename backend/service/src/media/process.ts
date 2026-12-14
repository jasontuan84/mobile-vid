/**
 * After an upload: probe the file, keep its details, and make what the
 * app and admin show: cover candidates and a cover for videos, a
 * waveform for sounds. Runs a few at a time, in the background.
 */
import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { copyFile } from 'node:fs/promises';
import { eq } from 'drizzle-orm';
import PQueue from 'p-queue';
import { config } from '../config.ts';
import { db } from '../db/client.ts';
import { media, mediaFrame } from '../db/schema.ts';
import { abs, coverSizes, itemDir, rel } from '../storage.ts';
import { evenTimes, grabFrame, scaleImage, waveform } from './ffmpeg.ts';
import { probe } from './probe.ts';

const queue = new PQueue({ concurrency: config.processConcurrency });

/** Cover candidates made for each video. */
const frameCount = 12;

export function enqueue(id: string, log: (msg: string, err?: unknown) => void) {
  void queue.add(async () => {
    try {
      await processMedia(id);
    } catch (e) {
      log(`processing ${id} failed`, e);
      await db
        .update(media)
        .set({ status: 'failed', error: String((e as Error).message ?? e).slice(0, 500) })
        .where(eq(media.id, id));
    }
  });
}

/** Picks up items left half done by a restart. */
export async function resumePending(log: (msg: string, err?: unknown) => void) {
  const rows = await db.select({ id: media.id }).from(media).where(eq(media.status, 'processing'));
  for (const r of rows) enqueue(r.id, log);
}

function sha256Of(path: string): Promise<string> {
  return new Promise((resolve, reject) => {
    const hash = createHash('sha256');
    createReadStream(path)
      .on('data', (d) => hash.update(d))
      .on('error', reject)
      .on('end', () => resolve(hash.digest('hex')));
  });
}

async function processMedia(id: string) {
  const [item] = await db.select().from(media).where(eq(media.id, id));
  if (!item) return;
  await itemDir(id);
  const src = abs(rel.original(id, item.fileName));
  const info = await probe(src);
  if (!info.kind) throw new Error('No sound or picture found in this file');
  const sha256 = await sha256Of(src);
  const { kind, ...details } = info;
  await db.delete(mediaFrame).where(eq(mediaFrame.mediaId, id));
  let coverFrameId: number | null = null;
  let coverVersion = item.coverVersion;
  let wave: number[] | null = null;
  if (kind === 'video') {
    const frames = [];
    for (const [i, at] of evenTimes(info.durationMs ?? 0, frameCount).entries()) {
      const fileName = `${i}.jpg`;
      try {
        await grabFrame(src, at, abs(rel.frame(id, fileName)), coverSizes.large);
        frames.push({ mediaId: id, atMs: at, fileName });
      } catch {
        // Past the end, or an unreadable spot: offer fewer.
      }
    }
    if (frames.length > 0) {
      const rows = await db.insert(mediaFrame).values(frames).returning({ id: mediaFrame.id });
      const first = rows[0];
      const firstFrame = frames[0];
      if (first && firstFrame) {
        await coverFromImage(id, abs(rel.frame(id, firstFrame.fileName)));
        coverFrameId = first.id;
        coverVersion++;
      }
    }
  }
  if (info.audioCodec) wave = await waveform(src).catch(() => null);
  await db
    .update(media)
    .set({
      ...details,
      kind,
      sha256,
      waveform: kind === 'audio' ? wave : null,
      coverFrameId,
      coverVersion,
      status: 'draft',
      error: null,
      updatedAt: new Date(),
    })
    .where(eq(media.id, id));
}

/** Makes both cover sizes of [id] from the picture at [src]. */
export async function coverFromImage(id: string, src: string) {
  await itemDir(id);
  const large = abs(rel.cover(id, 'large'));
  await scaleImage(src, large, coverSizes.large);
  await scaleImage(large, abs(rel.cover(id, 'small')), coverSizes.small);
}

/** Copies a frame file to a scratch path first when it is also the output. */
export async function coverFromFrame(id: string, frameFile: string) {
  const tmp = abs(`${id}/frames/.cover-src.jpg`);
  await copyFile(abs(rel.frame(id, frameFile)), tmp);
  await coverFromImage(id, tmp);
}
