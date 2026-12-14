import { resolve } from 'node:path';

const env = process.env;
const production = env.NODE_ENV === 'production';

function required(name: string, devDefault: string): string {
  const v = env[name];
  if (v) return v;
  if (production) throw new Error(`${name} must be set in production`);
  return devDefault;
}

export const config = {
  production,
  host: env.HOST ?? '0.0.0.0',
  port: Number(env.PORT ?? 8080),
  databaseUrl: required('DATABASE_URL', 'postgres://mobilevid:mobilevid@localhost:5432/mobilevid'),
  /** Uploads in progress and every media file, its frames and covers. */
  dataDir: resolve(env.DATA_DIR ?? './data'),
  /** Signs the admin session cookie. */
  cookieSecret: required('COOKIE_SECRET', 'dev-only-cookie-secret-change-me-please'),
  /** The admin's static build, served at /admin. */
  adminDist: resolve(env.ADMIN_DIST ?? resolve(import.meta.dirname, '../../admin/dist')),
  maxUploadBytes: Number(env.MAX_UPLOAD_MB ?? 4096) * 1024 * 1024,
  ffmpeg: env.FFMPEG_PATH ?? 'ffmpeg',
  ffprobe: env.FFPROBE_PATH ?? 'ffprobe',
  /** Uploads probed and framed at once; FFmpeg is CPU heavy. */
  processConcurrency: Number(env.PROCESS_CONCURRENCY ?? 2),
  sessionDays: 30,
  /**
   * Proxies whose X-Forwarded-For is believed, so rate limits see the
   * real address. The port is bound to the host only, so by default the
   * proxy is on the host or the Docker network.
   */
  trustProxy: env.TRUST_PROXY ?? 'loopback,linklocal,uniquelocal',
};
