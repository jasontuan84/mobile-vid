import { drizzle } from 'drizzle-orm/postgres-js';
import { migrate } from 'drizzle-orm/postgres-js/migrator';
import postgres from 'postgres';
import { config } from '../config.ts';
import * as schema from './schema.ts';

export const sqlClient = postgres(config.databaseUrl, { max: 10 });
export const db = drizzle(sqlClient, { schema });
export type Db = typeof db;

/** Brings the database up to the schema in ./drizzle. */
export function migrateDb() {
  return migrate(db, { migrationsFolder: new URL('../../drizzle', import.meta.url).pathname });
}
