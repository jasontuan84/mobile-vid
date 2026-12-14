import { buildApp } from './app.ts';
import { config } from './config.ts';
import { migrateDb, sqlClient } from './db/client.ts';
import { resumePending } from './media/process.ts';
import { ensureDirs } from './storage.ts';

await ensureDirs();
await migrateDb();
const app = await buildApp();
await resumePending((m, e) => app.log.error(e, m));
await app.listen({ host: config.host, port: config.port });

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.once(signal, async () => {
    await app.close();
    await sqlClient.end();
    process.exit(0);
  });
}
