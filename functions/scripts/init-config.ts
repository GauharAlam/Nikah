// Writes the first config/app document for a new Firebase project.
//
// Usage, from functions/:
//   GOOGLE_APPLICATION_CREDENTIALS=<key outside the repo> npx ts-node scripts/init-config.ts <project-id> [--dry-run] [--force]
//
// The limits and products come from functions/src/rules.ts. Prices are never
// written here: they come from Play Console. An existing document is left alone
// unless --force is passed, so a rerun cannot undo decisions made since.
import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { initialAppConfig } from '../src/rules';

const APP_ID = 'com.gauharalam.nikah';

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const projectId = args.find((a) => !a.startsWith('--'));
  if (!projectId) throw new Error('Pass the Firebase project id, for example nikah-prod.');
  if (projectId.startsWith('demo-')) throw new Error('demo- projects are for the emulators only.');
  const config = initialAppConfig(APP_ID);

  if (args.includes('--dry-run')) {
    console.log(JSON.stringify(config, null, 2));
    return;
  }
  initializeApp({ projectId });
  const ref = getFirestore().doc('config/app');
  if ((await ref.get()).exists && !args.includes('--force')) {
    console.log('config/app already exists, so nothing was written. Pass --force to replace it.');
    return;
  }
  await ref.set(config);
  console.log(`config/app written to ${projectId}: ${Object.keys(config.products).length} products.`);
}

main().catch((e: unknown) => {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
});
