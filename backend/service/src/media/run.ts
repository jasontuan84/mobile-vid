import { spawn } from 'node:child_process';

/**
 * Input options that keep FFmpeg to plain local files of known formats.
 * Uploads are untrusted: a playlist (HLS, concat) or similar could make
 * FFmpeg read other files on the server or fetch URLs.
 */
export const safeMediaInput = [
  '-protocol_whitelist',
  'file',
  '-format_whitelist',
  'mov,mp4,m4a,3gp,3g2,mj2,matroska,webm,avi,mp3,wav,flac,ogg,aac,mpegts,asf,flv',
];

/** The same for pictures: an uploaded cover or a frame of our own. */
export const safeImageInput = [
  '-protocol_whitelist',
  'file',
  '-format_whitelist',
  'image2,jpeg_pipe,png_pipe,webp_pipe,bmp_pipe,gif',
];

/** Runs [cmd] and gives its stdout; rejects with the end of stderr. */
export function run(cmd: string, args: string[]): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { stdio: ['ignore', 'pipe', 'pipe'] });
    const out: Buffer[] = [];
    let err = '';
    child.stdout.on('data', (d: Buffer) => out.push(d));
    child.stderr.on('data', (d: Buffer) => {
      err = (err + d.toString()).slice(-2000);
    });
    child.on('error', reject);
    child.on('close', (code) => {
      if (code === 0) resolve(Buffer.concat(out));
      else reject(new Error(`${cmd} exited with ${code}: ${err.trim().slice(-600)}`));
    });
  });
}
