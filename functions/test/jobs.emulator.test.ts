// The one job of the morning, run directly against the emulators.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { runMorning } from '../src/jobs';
import * as server from '../src/index';
import { admin, profile } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;
before(() => { db = admin().db; });

/** The last Sunday, at 11 in the morning in India. */
function lastSunday(): Date {
  const d = new Date();
  d.setUTCHours(5, 30, 0, 0);
  while (d.getUTCDay() !== 0 || d.getTime() > Date.now()) d.setTime(d.getTime() - day);
  return d;
}
const status = async (path: string) => (await db.doc(path).get()).data()?.status;
const titles = async (uid: string) => (await db.collection(`accounts/${uid}/notifications`).get()).docs.map((d) => d.data().title);

test('only three jobs run by themselves: more than that costs money every month', () => {
  const jobs = Object.entries(server).filter(([, f]) => (f as { __endpoint?: { scheduleTrigger?: object } }).__endpoint?.scheduleTrigger).map(([name]) => name);
  assert.deepEqual(jobs.sort(), ['everyMorning', 'retryDeletions', 'sendProfileOfDay']);
});

test('the morning does everything, and one part that fails never stops the others', async () => {
  const sunday = lastSunday();
  const saturday = new Date(sunday.getTime() - day);
  const old = Timestamp.fromMillis(Date.now() - 100 * day);
  await db.doc('proposals/jm1_jf1').set({ from: 'jm1', to: 'jf1', status: 'pending', expiresAt: old });
  await db.doc('proposals/jm2_jf1').set({ from: 'jm2', to: 'jf1', status: 'pending', expiresAt: Timestamp.fromMillis(Date.now() + day) });
  await db.doc('contactRequests/jm1_jf1').set({ from: 'jm1', to: 'jf1', status: 'pending', createdAt: old });
  await db.doc('profiles/jm3').set(profile('jm3', 'male', { lastActiveAt: Timestamp.now() }));
  await db.doc('profiles/jf3').set(profile('jf3', 'female', { lastActiveAt: Timestamp.now() }));
  // No account can have such an id, so closing this one fails.
  await db.doc('contactRequests/broken').set({ from: 'no/body', to: 'jf1', status: 'pending', createdAt: old });

  try {
    assert.deepEqual(await runMorning(saturday), ['expireContactRequests'], 'it says what failed');
  } finally {
    await db.doc('contactRequests/broken').delete();
  }
  assert.equal(await status('proposals/jm1_jf1'), 'expired');
  assert.equal(await status('proposals/jm2_jf1'), 'pending');
  assert.equal(await status('contactRequests/jm1_jf1'), 'expired', 'the good requests are closed all the same');
  assert.ok(!(await titles('jm3')).includes('New members match your preferences'), 'the weekly note waits for Sunday');

  assert.deepEqual(await runMorning(sunday), []);
  assert.deepEqual(await runMorning(sunday), [], 'safe to run twice');
  assert.equal((await titles('jm3')).filter((t) => t === 'New members match your preferences').length, 1);

  await runMorning(new Date());
  assert.equal((await titles('jf1')).filter((t) => t === 'A proposal is waiting for your answer').length, 1, 'only for the one still open');
});
