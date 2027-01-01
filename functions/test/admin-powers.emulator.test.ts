// Bulk actions, bans, feature switches and the update and maintenance settings.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
const boss = () => user('powadmin', { admin: true, reviewer: true });
const reviewer = () => user('powrev', { reviewer: true });

before(() => { db = admin().db; });
after(async () => { await db.doc('config/app').delete(); await db.doc('config/status').delete(); });

async function member(uid: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, 'female'));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved', ...extra });
  return user(uid, { approved: true });
}

test('test profiles are listed together and deleted in one go, with the count typed', async () => {
  await member('test-f-91', { testData: true });
  await member('test-f-92', { testData: true });
  await member('realone');
  const r = await reviewer();
  const ids = (await r('adminTestMembers')).members.map((m: any) => m.uid);
  assert.ok(ids.includes('test-f-91') && ids.includes('test-f-92'));
  assert.ok(!ids.includes('realone'));

  // Reviewers cannot act in bulk, and deleting needs the exact words.
  assert.equal(await code(r('adminBulk', { action: 'hold', uids: ['test-f-91'], reason: 'x' })), 'functions/permission-denied');
  const a = await boss();
  const uids = ['test-f-91', 'test-f-92'];
  assert.equal(await code(a('adminBulk', { action: 'delete', uids, reason: 'Test data', confirm: 'DELETE 3' })), 'functions/invalid-argument');
  const { results } = await a('adminBulk', { action: 'delete', uids, reason: 'Test data before launch', confirm: 'DELETE 2' });
  assert.deepEqual(results.map((x: any) => x.ok), [true, true]);
  for (const uid of uids) assert.equal((await db.doc(`profiles/${uid}`).get()).exists, false);
  assert.equal((await db.doc('profiles/realone').get()).exists, true);
  const log = await db.collection('auditLogs').where('action', '==', 'bulk_delete').get();
  assert.equal(log.size, 1);
});

test('one failure never stops the rest of a bulk action', async () => {
  await member('bulk1');
  await member('bulk2');
  const a = await boss();
  const { results } = await a('adminBulk', { action: 'hold', uids: ['bulk1', 'powadmin', 'bulk2'], reason: 'Check photos' });
  assert.deepEqual(results.map((x: any) => x.ok), [true, false, true]);
  assert.match(results[1].error, /own account/);
  assert.equal((await db.doc('profiles/bulk2').get()).data()?.held, true);

  const grant = await a('adminBulk', { action: 'grant', uids: ['bulk1', 'bulk2'], reason: 'Sorry', credits: 3 });
  assert.ok(grant.results.every((x: any) => x.ok));
  assert.equal((await db.doc('accounts/bulk1').get()).data()?.purchasedCredits, 3);
});

test('a banned number or email cannot join again, until the ban is lifted', async () => {
  await member('banme', { phone: '+919811100001', email: 'Bad.Actor@example.com' });
  const a = await boss();
  await a('adminSetSuspended', { uid: 'banme', suspended: true, reason: 'Asked for money', ban: true });
  const { bans } = await a('adminListBans');
  const mine = bans.filter((b: any) => b.reason === 'Asked for money');
  assert.deepEqual(mine.map((b: any) => b.hint).sort(), ['+91•••••001', 'ba•••@example.com']);
  const stored = JSON.stringify((await db.collection('bans').get()).docs.map((d) => d.data()));
  assert.ok(!stored.includes('9811100001') && !stored.includes('bad.actor'), 'only hashes and hints are kept');

  // The same number on a new account.
  const again = await user('banme2', {}, '+919811100001');
  await db.doc('drafts/banme2').set(validDraft());
  await db.doc('accounts/banme2/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/banme2/documents/live-photo').set({ status: 'pending' });
  assert.equal(await code(again('submitProfile')), 'functions/permission-denied');
  // The same email, typed into a new draft.
  const third = await user('banme3', {});
  await db.doc('drafts/banme3').set(validDraft({ email: 'bad.actor@EXAMPLE.com' }));
  await db.doc('accounts/banme3/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/banme3/documents/live-photo').set({ status: 'pending' });
  assert.equal(await code(third('submitProfile')), 'functions/permission-denied');

  for (const b of mine) await a('adminUnban', { id: b.id, reason: 'Appeal accepted' });
  assert.equal((await again('submitProfile')).stage !== undefined, true);
});

test('switching a feature off hides it at the server too', async () => {
  const m = await member('feat1');
  await db.doc('profiles/feat1').update({ nearbyOptIn: true });
  const a = await boss();
  await a('adminUpdateLimits', { limits: { featureNearby: false, featureInvites: false } });
  assert.equal(await code(m('fetchIntroductions', { mode: 'nearby' })), 'functions/failed-precondition');
  assert.equal(await code(m('getInviteCode')), 'functions/failed-precondition');
  await a('adminUpdateLimits', { limits: { featureNearby: true, featureInvites: true } });
  assert.equal(await code(m('fetchIntroductions', { mode: 'nearby' })), 'ok');
  assert.equal(await code(m('getInviteCode')), 'ok');
});

test('the update and maintenance switches are copied where the app can read them before sign-in', async () => {
  const a = await boss();
  await a('adminUpdateLimits', { limits: { minAppBuild: 12 } });
  assert.deepEqual(
    (({ minAppBuild, maintenance }) => ({ minAppBuild, maintenance }))((await db.doc('config/status').get()).data() ?? {}),
    { minAppBuild: 12, maintenance: false },
  );
  await a('adminUpdateLimits', { limits: { maintenance: true } });
  assert.equal((await db.doc('config/status').get()).data()?.maintenance, true);
  assert.equal((await db.doc('config/status').get()).data()?.minAppBuild, 12);
  await a('adminUpdateLimits', { limits: { maintenance: false, minAppBuild: 0 } });
  assert.equal((await db.doc('config/status').get()).data()?.maintenance, false);
});
