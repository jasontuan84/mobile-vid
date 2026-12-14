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

/**
 * Sign-in attempts per email and address. Keyed on both, so a stranger
 * guessing at an admin's email locks out only themselves, not the admin;
 * the per-address rate limit on the route caps the rest.
 */
const attempts = new Map<string, { count: number; until: number }>();
const maxFailures = 5;
const lockMs = 15 * 60_000;

/**
 * Counts an attempt before the password is checked, so parallel requests
 * cannot all slip in under the limit. False when this email and address
 * are locked; the lock is not extended by tries made while locked.
 */
function takeAttempt(key: string): boolean {
  const now = Date.now();
  const a = attempts.get(key);
  if (!a || a.until <= now) {
    attempts.set(key, { count: 1, until: now + lockMs });
  } else if (a.count >= maxFailures) {
    return false;
  } else {
    a.count++;
  }
  if (attempts.size > 10_000) {
    for (const [k, v] of attempts) if (v.until <= now) attempts.delete(k);
  }
  return true;
}

export async function signIn(email: string, password: string, ip: string, reply: FastifyReply) {
  const key = `${email.toLowerCase()}|${ip}`;
  if (!takeAttempt(key)) return null;
  const [user] = await db.select().from(adminUser).where(eq(adminUser.email, email.toLowerCase()));
  // Verify against something even for unknown emails, so timing tells nothing.
  const ok = await verify(user?.passwordHash ?? (await dummyHash), password).catch(() => false);
  if (!user || !ok) return null;
  attempts.delete(key);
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
