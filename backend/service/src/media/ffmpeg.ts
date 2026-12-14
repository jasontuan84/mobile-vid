import { config } from '../config.ts';
import { run, safeImageInput, safeMediaInput } from './run.ts';

const seconds = (ms: number) => (ms / 1000).toFixed(3);

/** Writes the frame at [atMs] of [src] as a JPEG [width] wide. */
export function grabFrame(src: string, atMs: number, out: string, width: number) {
  return run(config.ffmpeg, [
    '-v',
    'error',
    '-y',
    '-ss',
    seconds(atMs),
    ...safeMediaInput,
    '-i',
    src,
    '-frames:v',
    '1',
    '-vf',
    `scale='min(${width},iw)':-2`,
    '-q:v',
    '3',
    out,
  ]);
}

/** Writes any picture [src] as a JPEG at most [width] wide. */
export function scaleImage(src: string, out: string, width: number) {
  return run(config.ffmpeg, [
    '-v',
    'error',
    '-y',
    ...safeImageInput,
    '-i',
    src,
    '-frames:v',
    '1',
    '-vf',
    `scale='min(${width},iw)':-2`,
    '-q:v',
    '3',
    out,
  ]);
}

/** Times for [count] frames spread evenly over [durationMs]. */
export function evenTimes(durationMs: number, count: number): number[] {
  if (durationMs <= 0) return [0];
  // No more than about one a second.
  const n = Math.max(1, Math.min(count, Math.ceil(durationMs / 1000)));
  return Array.from({ length: n }, (_, i) => Math.round((durationMs * (i + 0.5)) / n));
}

/** [bars] peak levels, 0-255, across the sound of [src]. */
export async function waveform(src: string, bars = 200): Promise<number[]> {
  const pcm = await run(config.ffmpeg, [
    '-v',
    'error',
    ...safeMediaInput,
    '-i',
    src,
    '-vn',
    '-ac',
    '1',
    '-ar',
    '8000',
    '-f',
    's16le',
    '-',
  ]);
  return peaks(new Int16Array(pcm.buffer, pcm.byteOffset, Math.floor(pcm.length / 2)), bars);
}

/** The loudest sample of each of [bars] equal spans of [samples], 0-255. */
export function peaks(samples: Int16Array, bars: number): number[] {
  if (samples.length === 0) return [];
  const per = samples.length / bars;
  const out: number[] = [];
  for (let i = 0; i < bars; i++) {
    let max = 0;
    const end = Math.min(samples.length, Math.ceil((i + 1) * per));
    for (let j = Math.floor(i * per); j < end; j++) {
      const v = Math.abs(samples[j] ?? 0);
      if (v > max) max = v;
    }
    out.push(Math.min(255, Math.round((max * 255) / 32768)));
  }
  return out;
}
