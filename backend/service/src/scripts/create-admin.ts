/**
 * Creates an admin, or sets a new password for one:
 *   pnpm create-admin <email> <password> [owner|editor]
 */
import { minPasswordLength } from '@mobilevid/shared';
import { hashPassword } from '../auth.ts';
import { db, migrateDb, sqlClient } from '../db/client.ts';
import { adminUser } from '../db/schema.ts';

const [email, password, role = 'owner'] = process.argv.slice(2);
if (!email || !password || (role !== 'owner' && role !== 'editor')) {
  console.error('Usage: create-admin <email> <password> [owner|editor]');
  process.exit(1);
}
if (password.length < minPasswordLength) {
  console.error(`Use a password of at least ${minPasswordLength} characters.`);
  process.exit(1);
}
await migrateDb();
const passwordHash = await hashPassword(password);
await db
  .insert(adminUser)
  .values({ email: email.toLowerCase(), passwordHash, role })
  .onConflictDoUpdate({ target: adminUser.email, set: { passwordHash, role } });
console.log(`Admin ${email} is ready.`);
await sqlClient.end();
