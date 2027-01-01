import { onSchedule } from 'firebase-functions/v2/scheduler';
import * as R from './rules';

const BASE = 'https://asia-south1-nikah-prod.cloudfunctions.net';

/**
 * Pings the functions members and reviewers wait on, so they are already
 * running when someone opens the app or the admin site. Each ping has no
 * sign-in, so the function refuses it straight away. Only in production: the
 * emulators and other projects have nothing to keep awake.
 */
export const keepWarm = onSchedule({ schedule: 'every 5 minutes', retryCount: 0, memory: '256MiB' }, async () => {
  if (process.env.GCLOUD_PROJECT !== 'nikah-prod') return;
  await Promise.allSettled(R.WARM_FUNCTIONS.map((name) => fetch(`${BASE}/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ data: null }),
    signal: AbortSignal.timeout(15000),
  })));
});
