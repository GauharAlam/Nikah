// The scheduled suggestions, run directly against the emulators.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { nudgeIfUnfinished, offerProfileOfDay, remindClosingProposals, sendDigestTo } from '../src/suggestions';
import { admin, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;
before(() => { db = admin().db; });

const active = { lastActiveAt: Timestamp.now() };
const notes = async (uid: string, type: string) =>
  (await db.collection(`accounts/${uid}/notifications`).where('type', '==', type).get()).docs.map((d) => d.data());

test('profile of the day: the best fit, free, first on Today, and never twice', async () => {
  // Only the two in Testpur fit this member well; everyone else scores too low.
  const me = profile('pm1', 'male', { ...active, location: 'Testpur', maritalStatus: 'Divorced', dateOfBirth: Date.UTC(1980, 0, 1) });
  await db.doc('profiles/pm1').set(me);
  await db.doc('profiles/pf1').set(profile('pf1', 'female', { ...active, location: 'Testpur', dateOfBirth: Date.UTC(1982, 0, 1) }));
  await db.doc('profiles/pf2').set(profile('pf2', 'female', { ...active, location: 'Testpur' }));
  const now = new Date();

  assert.equal(await offerProfileOfDay('pm1', me, now), 'pf1', 'the best fit');
  assert.equal(await offerProfileOfDay('pm1', me, now), null, 'one a day');
  assert.equal((await notes('pm1', 'suggestion')).length, 1);
  assert.equal((await notes('pm1', 'suggestion'))[0].title, 'Your profile of the day is ready');
  assert.ok(!JSON.stringify(await notes('pm1', 'suggestion')).includes('pf1'), 'no name or id in the notification');
  assert.equal((await db.doc('accounts/pm1/viewed/pf1').get()).exists, true, 'free to view');

  // On Today it comes first, marked.
  const him = await user('pm1', { approved: true });
  const page = await him('fetchIntroductions', {});
  assert.equal(page.profiles[0].id, 'pf1');
  assert.equal(page.profiles[0].profileOfDay, true);
  assert.equal(page.profiles.filter((p: { id: string }) => p.id === 'pf1').length, 1, 'shown once');

  // Tomorrow: pf2 was already seen on Today, so only someone new can be picked.
  assert.equal(await offerProfileOfDay('pm1', me, new Date(now.getTime() + day)), null, 'nothing new and good: nothing sent');
  await db.doc('profiles/pf5').set(profile('pf5', 'female', { ...active, location: 'Testpur', dateOfBirth: Date.UTC(1983, 0, 1) }));
  assert.equal(await offerProfileOfDay('pm1', me, new Date(now.getTime() + 2 * day)), 'pf5');
  assert.equal((await db.doc('accounts/pm1/potd/pf1').get()).exists, true, 'past picks are remembered, so never repeated');
});

test('profile of the day skips inactive members and anyone blocked or proposed to', async () => {
  const idle = profile('pm2', 'male', { lastActiveAt: Timestamp.fromMillis(Date.now() - 40 * day), location: 'Idlepur' });
  assert.equal(await offerProfileOfDay('pm2', idle, new Date()), null);

  const me = profile('pm3', 'male', { ...active, location: 'Blockpur', maritalStatus: 'Divorced', dateOfBirth: Date.UTC(1980, 0, 1) });
  await db.doc('profiles/pm3').set(me);
  await db.doc('profiles/pf3').set(profile('pf3', 'female', { ...active, location: 'Blockpur', dateOfBirth: Date.UTC(1982, 0, 1) }));
  await db.doc('profiles/pf4').set(profile('pf4', 'female', { ...active, location: 'Blockpur', dateOfBirth: Date.UTC(1981, 0, 1) }));
  await db.doc('accounts/pm3/blocks/pf3').set({ target: 'pf3' });
  await db.doc('proposals/pm3_pf4').set({ from: 'pm3', to: 'pf4', status: 'pending' });
  assert.equal(await offerProfileOfDay('pm3', me, new Date()), null);
});

test('the weekly digest tells a member once a week when newcomers fit', async () => {
  const me = profile('dm1', 'male', { ...active });
  await db.doc('profiles/dm1').set(me);
  await db.doc('profiles/df1').set(profile('df1', 'female', { ...active }));
  const now = new Date();
  assert.ok(await sendDigestTo('dm1', me, now) >= 1);
  assert.equal(await sendDigestTo('dm1', me, now), 0, 'once a week');
  const sent = await notes('dm1', 'suggestion');
  assert.equal(sent.length, 1);
  assert.equal(sent[0].title, 'New members match your preferences');
});

test('a proposal about to close is remembered once', async () => {
  const now = Date.now();
  await db.doc('proposals/rm1_rf1').set({ from: 'rm1', to: 'rf1', status: 'pending', expiresAt: Timestamp.fromMillis(now + day) });
  await db.doc('proposals/rm2_rf1').set({ from: 'rm2', to: 'rf1', status: 'pending', expiresAt: Timestamp.fromMillis(now + 6 * day) });
  assert.ok(await remindClosingProposals(new Date(now)) >= 1);
  await remindClosingProposals(new Date(now));
  const sent = (await notes('rf1', 'proposal')).filter((n) => n.title === 'A proposal is waiting for your answer');
  assert.equal(sent.length, 1, 'once, and only for the one closing soon');
  assert.equal((await db.doc('proposals/rm2_rf1').get()).data()?.reminded, undefined);
});

test('an unfinished profile gets one nudge, a sent one gets none', async () => {
  const now = new Date();
  const createdAt = now.getTime() - 2.5 * day;
  assert.equal(await nudgeIfUnfinished({ uid: 'nu1', createdAt }, now), true);
  assert.equal(await nudgeIfUnfinished({ uid: 'nu1', createdAt }, now), false, 'once');
  assert.equal((await notes('nu1', 'nudge'))[0].title, 'Finish your profile');

  await db.doc('submissions/nu2').set({ kind: 'new' });
  assert.equal(await nudgeIfUnfinished({ uid: 'nu2', createdAt }, now), false);
  assert.equal(await nudgeIfUnfinished({ uid: 'nu3', createdAt: now.getTime() - day }, now), false, 'too soon');
  assert.equal(await nudgeIfUnfinished({ uid: 'nu4', createdAt, customClaims: { approved: true } }, now), false);
});
