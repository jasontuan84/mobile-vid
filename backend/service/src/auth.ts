/**
 * Admin sign-in: a random token in a signed, httpOnly cookie; the
 * database keeps only its hash, so a leaked table signs nobody in.
 */
import { createHash, randomBytes } from 'node:crypto';
import type { AdminUser } from '@mobilevid/shared';
import { hash, verify } from '@node-rs/argon2';
import { and, eq, gt, ne } from 'drizzle-orm';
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

/**
 * Failures per email from any address. Past [slowAfter] every attempt on
 * that email waits a little longer, up to [maxDelayMs]: guessing from many
 * addresses gets slow, yet the right password still works, so nobody can
 * lock an admin out.
 */
const emailFailures = new Map<string, { count: number; until: number }>();
const slowAfter = 10;
const maxDelayMs = 10_000;
const alertEvery = 50;

function emailDelay(email: string): number {
  const f = emailFailures.get(email);
  if (!f || f.until <= Date.now() || f.count < slowAfter) return 0;
  return Math.min(maxDelayMs, (f.count - slowAfter + 1) * 1000);
}

function recordEmailFailure(email: string, log: (msg: string) => void) {
  const now = Date.now();
  const f = emailFailures.get(email);
  const count = f && f.until > now ? f.count + 1 : 1;
  emailFailures.set(email, { count, until: now + lockMs });
  if (count % alertEvery === 0) {
    log(`${count} failed sign-ins for ${email} in 15 minutes, from several addresses`);
  }
  if (emailFailures.size > 10_000) {
    for (const [k, v] of emailFailures) if (v.until <= now) emailFailures.delete(k);
  }
}

/** An address as a lock key: IPv6 by its /64, as one host holds the whole block. */
export function addressKey(ip: string): string {
  if (ip.startsWith('::ffff:')) return ip.slice(7);
  if (!ip.includes(':')) return ip;
  const [head = ''] = ip.split('%');
  const [l = '', r] = head.split('::');
  const left = l.split(':').filter(Boolean);
  const right = r === undefined ? [] : r.split(':').filter(Boolean);
  const zeros = Array<string>(Math.max(0, 8 - left.length - right.length)).fill('0');
  return `${[...left, ...zeros, ...right].slice(0, 4).join(':')}::/64`;
}

export async function signIn(
  rawEmail: string,
  password: string,
  ip: string,
  reply: FastifyReply,
  log: (msg: string) => void = console.warn,
) {
  const email = rawEmail.toLowerCase();
  const key = `${email}|${addressKey(ip)}`;
  if (!takeAttempt(key)) return null;
  const delay = emailDelay(email);
  if (delay > 0) await new Promise((r) => setTimeout(r, delay));
  const [user] = await db.select().from(adminUser).where(eq(adminUser.email, email));
  // Verify against something even for unknown emails, so timing tells nothing.
  const ok = await verify(user?.passwordHash ?? (await dummyHash), password).catch(() => false);
  if (!user || !ok) {
    recordEmailFailure(email, log);
    return null;
  }
  attempts.delete(key);
  emailFailures.delete(email);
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
  return { id: user.id, email: user.email, name: user.name, role: user.role } satisfies AdminUser;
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
    .select({
      id: adminUser.id,
      email: adminUser.email,
      name: adminUser.name,
      role: adminUser.role,
    })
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

/**
 * Whether [password] is the admin's, for changes that ask for it again.
 * Counted per session like sign-in: whoever holds a stolen cookie gets 5
 * guesses per 15 minutes, while the admin's own sessions stay usable.
 */
async function passwordMatches(
  req: FastifyRequest,
  userId: number,
  password: string,
): Promise<boolean> {
  const token = readToken(req);
  const key = `reauth|${token ? tokenHash(token) : req.ip}`;
  if (!takeAttempt(key)) throw new AuthError(429, 'Too many wrong passwords; try again later');
  const [row] = await db
    .select({ hash: adminUser.passwordHash })
    .from(adminUser)
    .where(eq(adminUser.id, userId));
  const ok = row ? await verify(row.hash, password).catch(() => false) : false;
  if (ok) attempts.delete(key);
  return ok;
}

/** Signs out every session of [userId] but the one [req] uses. */
async function endOtherSessions(req: FastifyRequest, userId: number) {
  const token = readToken(req);
  await db
    .delete(session)
    .where(
      token
        ? and(eq(session.userId, userId), ne(session.id, tokenHash(token)))
        : eq(session.userId, userId),
    );
}

export class AuthError extends Error {
  constructor(
    readonly statusCode: number,
    message: string,
  ) {
    super(message);
  }
}

/** Sets the admin's name and email. A new email needs the current password. */
export async function updateProfile(
  req: FastifyRequest,
  admin: AdminUser,
  input: { name: string; email: string; currentPassword?: string },
): Promise<AdminUser> {
  const email = input.email.toLowerCase();
  if (email !== admin.email) {
    if (!input.currentPassword || !(await passwordMatches(req, admin.id, input.currentPassword))) {
      throw new AuthError(403, 'Current password is wrong');
    }
    const [taken] = await db
      .select({ id: adminUser.id })
      .from(adminUser)
      .where(and(eq(adminUser.email, email), ne(adminUser.id, admin.id)));
    if (taken) throw new AuthError(409, 'Another admin uses this email');
  }
  const [row] = await db
    .update(adminUser)
    .set({ name: input.name, email })
    .where(eq(adminUser.id, admin.id))
    .returning({
      id: adminUser.id,
      email: adminUser.email,
      name: adminUser.name,
      role: adminUser.role,
    });
  if (!row) throw new AuthError(404, 'Not found');
  // A new sign-in name, like a new password, shuts out other sessions.
  if (email !== admin.email) await endOtherSessions(req, admin.id);
  return row;
}

/**
 * Sets a new password after checking the current one, and signs out every
 * other session of the admin: a changed password should shut out whoever
 * may have known the old one.
 */
export async function changePassword(
  req: FastifyRequest,
  admin: AdminUser,
  currentPassword: string,
  newPassword: string,
) {
  if (!(await passwordMatches(req, admin.id, currentPassword))) {
    throw new AuthError(403, 'Current password is wrong');
  }
  if (currentPassword === newPassword) {
    throw new AuthError(400, 'Choose a password different from the current one');
  }
  await db
    .update(adminUser)
    .set({ passwordHash: await hash(newPassword) })
    .where(eq(adminUser.id, admin.id));
  await endOtherSessions(req, admin.id);
}
