/**
 * Admin sign-in: a random token in a signed, httpOnly cookie; the
 * database keeps only its hash, so a leaked table signs nobody in.
 */
import { createHash, randomBytes } from 'node:crypto';
import type { AdminUser } from '@mobilevid/shared';
import { hash, verify } from '@node-rs/argon2';
import { and, eq, gt } from 'drizzle-orm';
import type { FastifyReply, FastifyRequest } from 'fastify';
import { config } from './config.ts';
import { db } from './db/client.ts';
import { adminUser, session } from './db/schema.ts';

export const cookieName = 'mv_session';

declare module 'fastify' {
  interface FastifyRequest {
    admin?: AdminUser;
  }
}

const tokenHash = (token: string) => createHash('sha256').update(token).digest('hex');

export const hashPassword = (password: string) => hash(password);

/** Failed sign-ins per email, so one account cannot be guessed at from many addresses. */
const failures = new Map<string, { count: number; until: number }>();
const maxFailures = 5;
const lockMs = 15 * 60_000;

/** Whether [email] is locked after too many wrong passwords. */
export function isLocked(email: string): boolean {
  const f = failures.get(email.toLowerCase());
  return f != null && f.count >= maxFailures && f.until > Date.now();
}

function recordFailure(email: string) {
  const key = email.toLowerCase();
  const now = Date.now();
  const f = failures.get(key);
  const count = f && f.until > now ? f.count + 1 : 1;
  failures.set(key, { count, until: now + lockMs });
  if (failures.size > 10_000) {
    for (const [k, v] of failures) if (v.until <= now) failures.delete(k);
  }
}

export async function signIn(email: string, password: string, reply: FastifyReply) {
  if (isLocked(email)) return null;
  const [user] = await db.select().from(adminUser).where(eq(adminUser.email, email.toLowerCase()));
  // Verify against something even for unknown emails, so timing tells nothing.
  const ok = await verify(user?.passwordHash ?? (await dummyHash), password).catch(() => false);
  if (!user || !ok) {
    recordFailure(email);
    return null;
  }
  failures.delete(email.toLowerCase());
  const token = randomBytes(32).toString('base64url');
  const expiresAt = new Date(Date.now() + config.sessionDays * 86_400_000);
  await db.insert(session).values({ id: tokenHash(token), userId: user.id, expiresAt });
  reply.setCookie(cookieName, token, {
    httpOnly: true,
    sameSite: 'lax',
    secure: config.production,
    signed: true,
    path: '/',
    expires: expiresAt,
  });
  return { id: user.id, email: user.email, role: user.role } satisfies AdminUser;
}

const dummyHash = hash('not-a-real-password');

export async function signOut(req: FastifyRequest, reply: FastifyReply) {
  const token = readToken(req);
  if (token) await db.delete(session).where(eq(session.id, tokenHash(token)));
  reply.clearCookie(cookieName, { path: '/' });
}

function readToken(req: FastifyRequest): string | null {
  const raw = req.cookies[cookieName];
  if (!raw) return null;
  const { valid, value } = req.unsignCookie(raw);
  return valid ? value : null;
}

/** The signed-in admin of [req], or null. */
export async function currentAdmin(req: FastifyRequest): Promise<AdminUser | null> {
  if (req.admin) return req.admin;
  const token = readToken(req);
  if (!token) return null;
  const [row] = await db
    .select({ id: adminUser.id, email: adminUser.email, role: adminUser.role })
    .from(session)
    .innerJoin(adminUser, eq(adminUser.id, session.userId))
    .where(and(eq(session.id, tokenHash(token)), gt(session.expiresAt, new Date())));
  if (row) req.admin = row;
  return row ?? null;
}

/** preHandler: 401 unless an admin is signed in. */
export async function requireAdmin(req: FastifyRequest, reply: FastifyReply) {
  if (!(await currentAdmin(req))) {
    return reply.code(401).send({ error: 'Sign in first' });
  }
}
