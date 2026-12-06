// Live at once, reviewed after: a submitted profile is visible straight away,
// stays in the queue marked live, and the team can still take it down. And the
// look someone gets before making a profile: no photos, a few profiles, no trace.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { getAuth } from 'firebase-admin/auth';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
before(() => { db = admin().db; });

const hash = (s: string) => [...s].reduce((a, c) => (a * 31 + c.charCodeAt(0)) | 0, 7);
const phoneOf = (uid: string) => `+9188${String(Math.abs(hash(uid))).padEnd(8, '0').slice(0, 8)}`;

async function submit(uid: string, limits: object = {}, draft: object = {}, withPhone = true) {
  await db.doc('config/app').set({ limits: { minPhotos: 0, ...limits } });
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], fullName: `Member ${uid}`, ...draft }));
  await db.doc(`accounts/${uid}/documents/name-proof`).set({ status: 'pending' });
  const u = await user(uid, {}, withPhone ? phoneOf(uid) : undefined);
  return { u, res: await u('submitProfile') };
}

test('without a verified number a profile is still submitted, and its email is kept for contact', async () => {
  const { res } = await submit('gl-np', {}, { email: 'Sara@Example.com' }, false);
  assert.equal(res.stage, 'approved');
  const acc = (await db.doc('accounts/gl-np').get()).data();
  assert.equal(acc?.phone, undefined);
  assert.equal(acc?.email, 'sara@example.com');
});

test('a verified number is needed again once requirePhone is on', async () => {
  await assert.rejects(submit('gl-np2', { requirePhone: true }, {}, false), /Verify your phone number first/);
  const { res } = await submit('gl-np3', { requirePhone: true });
  assert.equal(res.stage, 'approved');
  assert.match((await db.doc('accounts/gl-np3').get()).data()?.phone, /^\+9188/);
});

test('a submitted profile goes live at once, and the team is told', async () => {
  await db.doc('staff/gl-staff').set({ email: 'staff@nikah.test', role: 'reviewer' });
  const { res } = await submit('gl1');
  assert.equal(res.stage, 'approved');
  assert.equal(res.live, true);
  assert.equal((await db.doc('profiles/gl1').get()).data()?.live, true, 'visible to members');
  const acc = (await db.doc('accounts/gl1').get()).data();
  assert.equal(acc?.stage, 'approved');
  assert.equal(acc?.reviewPending, true, 'still to be checked');
  assert.equal((await getAuth().getUser('gl1')).customClaims?.approved, true, 'can use the app');
  assert.equal((await db.doc('submissions/gl1').get()).data()?.live, true, 'stays in the queue, marked live');
  const mine = await db.collection('accounts/gl1/notifications').where('title', '==', 'Your profile is live').get();
  assert.equal(mine.size, 1);
  const staff = await db.collection('accounts/gl-staff/notifications').where('title', '==', 'New profile to check').get();
  assert.equal(staff.size, 1);

  const r = await user('gl-rev', { reviewer: true });
  const queue = await r('listReviewQueue');
  assert.equal(queue.items.find((i: { uid: string }) => i.uid === 'gl1')?.live, true);
});

test('approving a live profile only marks it checked', async () => {
  const { res } = await submit('gl2');
  const r = await user('gl-rev', { reviewer: true });
  await r('reviewProfile', { uid: 'gl2', decision: 'approve', version: res.version });
  const acc = (await db.doc('accounts/gl2').get()).data();
  assert.equal(acc?.reviewPending, undefined);
  assert.equal(acc?.stage, 'approved');
  assert.equal((await db.doc('submissions/gl2').get()).exists, false);
  const note = await db.collection('accounts/gl2/notifications').where('title', '==', 'Your profile was checked').get();
  assert.equal(note.size, 1);
});

test('the team can still take a live profile down', async () => {
  const { res } = await submit('gl3');
  const r = await user('gl-rev', { reviewer: true });
  await r('reviewProfile', { uid: 'gl3', decision: 'reject', version: res.version, reason: 'Not genuine.' });
  assert.equal((await db.doc('profiles/gl3').get()).data()?.live, false, 'hidden from members');
  assert.equal((await db.doc('accounts/gl3').get()).data()?.stage, 'rejected');
  assert.equal((await getAuth().getUser('gl3')).customClaims?.approved, false, 'member features close');
});

test('with review first switched on, nothing is visible until approved', async () => {
  const { res } = await submit('gl4', { reviewBeforeLive: true });
  assert.equal(res.stage, 'submitted');
  assert.equal((await db.doc('profiles/gl4').get()).exists, false);
  assert.equal((await db.doc('accounts/gl4').get()).data()?.stage, 'submitted');
});

test('a profile with warning signs stays hidden until the team checks it', async () => {
  await db.doc('staff/gl-staff').set({ email: 'staff@nikah.test', role: 'reviewer' });
  const { res } = await submit('gl5', {}, { aboutMe: 'Call me on 98765 43210 or message on WhatsApp.' });
  assert.equal(res.stage, 'submitted');
  assert.notEqual(res.live, true);
  assert.equal((await db.doc('profiles/gl5').get()).exists, false, 'not visible to members');
  assert.equal((await db.doc('accounts/gl5').get()).data()?.stage, 'submitted');
  const sub = (await db.doc('submissions/gl5').get()).data();
  assert.ok((sub?.holdReasons as string[]).length >= 2, 'the team sees why');
  const staff = await db.collection('accounts/gl-staff/notifications').where('title', '==', 'Profile held for your check').get();
  assert.ok(staff.size >= 1);

  const r = await user('gl-rev', { reviewer: true });
  const item = (await r('listReviewQueue')).items.find((i: { uid: string }) => i.uid === 'gl5');
  assert.ok(item.holdReasons.includes('A phone number in their text'));
  await r('reviewProfile', { uid: 'gl5', decision: 'approve', version: res.version });
  assert.equal((await db.doc('profiles/gl5').get()).data()?.live, true, 'live once approved');
});

test('before a profile: a few profiles of the right side, no photos, no trace', async () => {
  await db.doc('profiles/pv-f1').set(profile('pv-f1', 'female', { photoPaths: ['published/pv-f1/1.jpg'] }));
  await db.doc('profiles/pv-m1').set(profile('pv-m1', 'male'));
  const u = await user('pv-me', {});
  assert.equal(await code(u('previewIntroductions')), 'functions/failed-precondition', 'needs to know who they look for');

  await db.doc('drafts/pv-me').set({ gender: 'male', fullName: 'Visitor', email: 'v@example.com', quickStart: true });
  const page = await u('previewIntroductions');
  const ids = page.profiles.map((p: { id: string }) => p.id);
  assert.ok(ids.includes('pv-f1'));
  assert.ok(!ids.includes('pv-m1'), 'only the side they are looking for');
  assert.ok(page.profiles.length <= 15);
  for (const p of page.profiles) {
    assert.deepEqual(p.photos, [], 'no photos before a profile');
    assert.equal(p.photosHidden, true);
    assert.equal(p.family, undefined);
  }
  assert.equal((await db.collection('accounts/pv-me/viewed').get()).size, 0, 'no free view used');
  assert.equal((await db.doc('accounts/pv-f1/visitors/pv-me').get()).exists, false, 'no visit recorded');

  // Member-only lists stay closed.
  assert.equal(await code(u('fetchIntroductions')), 'functions/permission-denied');
});
