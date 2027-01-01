// Live at once, reviewed after: a submitted profile is visible straight away,
// stays in the queue marked live, and the team can still take it down. And the
// look someone gets before making a profile: no photos, a few profiles, no trace.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { getAuth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import sharp from 'sharp';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
before(() => { db = admin().db; });

const hash = (s: string) => [...s].reduce((a, c) => (a * 31 + c.charCodeAt(0)) | 0, 7);
const phoneOf = (uid: string) => `+9188${String(Math.abs(hash(uid))).padEnd(8, '0').slice(0, 8)}`;

async function submit(uid: string, limits: object = {}, draft: object = {}, withPhone = true) {
  await db.doc('config/app').set({ limits: { minPhotos: 0, ...limits } });
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], fullName: `Member ${uid}`, ...draft }));
  await db.doc(`accounts/${uid}/documents/name-proof`).set({ status: 'pending' });
  await db.doc(`accounts/${uid}/documents/live-photo`).set({ status: 'pending' });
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

/** A real photo, uploaded as the member's own. */
async function photo(uid: string): Promise<string> {
  const path = `photos/${uid}/1.jpg`;
  const jpeg = await sharp({ create: { width: 64, height: 64, channels: 3, background: '#c33' } }).jpeg().toBuffer();
  await admin().bucket.file(path).save(jpeg, { contentType: 'image/jpeg' });
  return path;
}

/** An approved man who was shown [id], so he may open their profile. */
async function viewerOf(id: string, uid: string) {
  await db.doc(`profiles/${uid}`).set(profile(uid, 'male'));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  await db.doc(`accounts/${uid}/viewed/${id}`).set({ target: id, at: Timestamp.now() });
  return user(uid, { approved: true });
}
const pathOf = (url: string) => decodeURIComponent(url.split('/o/')[1]?.split('?')[0] ?? '');

test('a masked profile shows only blurred photos until a match', async () => {
  await submit('gl-mask', {}, { photos: [await photo('gl-mask')], photoPrivacy: 'matches' });
  const p = (await db.doc('profiles/gl-mask').get()).data();
  assert.equal(p?.live, true);
  assert.equal(p?.blurPaths?.length, 1, 'a blurred copy for each photo');
  assert.match(p?.blurPaths[0], /^published\/gl-mask\/.*-blur\.jpg$/);
  assert.equal((await admin().bucket.file(p!.blurPaths[0]).exists())[0], true);

  const m = await viewerOf('gl-mask', 'gl-mask-m');
  const [stranger] = (await m('getProfiles', { ids: ['gl-mask'] })).profiles;
  assert.equal(stranger.photosMasked, true);
  assert.equal(stranger.photosHidden, false);
  assert.deepEqual(stranger.photos.map(pathOf), p!.blurPaths, 'only the blurred copy');
  assert.equal(JSON.stringify(stranger).includes('blurPaths'), false);

  await db.doc('matches/gl-mask_gl-mask-m').set({ users: ['gl-mask', 'gl-mask-m'], status: 'active' });
  const [match] = (await m('getProfiles', { ids: ['gl-mask'] })).profiles;
  assert.equal(match.photosMasked, false);
  assert.deepEqual(match.photos.map(pathOf), p!.photoPaths, 'a match sees the real photo');
});

test('turning the mask on later makes the blurred copies at once', async () => {
  await submit('gl-mask2', {}, { photos: [await photo('gl-mask2')] });
  assert.equal((await db.doc('profiles/gl-mask2').get()).data()?.blurPaths, undefined, 'none made while not masked');
  const owner = await user('gl-mask2', { approved: true });
  await owner('updatePrivacy', { photoPrivacy: 'matches' });
  const p = (await db.doc('profiles/gl-mask2').get()).data();
  assert.equal(p?.photoPrivacy, 'matches');
  assert.equal(p?.blurPaths?.length, 1);
  const m = await viewerOf('gl-mask2', 'gl-mask2-m');
  const [card] = (await m('getProfiles', { ids: ['gl-mask2'] })).profiles;
  assert.equal(card.photosMasked, true);
  assert.deepEqual(card.photos.map(pathOf), p!.blurPaths);
});

test('every new profile and every edit needs a school of thought', async () => {
  await db.doc('config/app').set({ limits: { minPhotos: 0 } });
  const { madhab: _left, ...noMadhab } = validDraft({ photos: [] });
  await db.doc('drafts/gl-md').set(noMadhab);
  await db.doc('accounts/gl-md/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/gl-md/documents/live-photo').set({ status: 'pending' });
  const u = await user('gl-md', {}, phoneOf('gl-md'));
  await assert.rejects(u('submitProfile'), /School of thought is required/);
  await db.doc('drafts/gl-md').set({ madhab: 'Sufi' }, { merge: true });
  await assert.rejects(u('submitProfile'), /Choose a school of thought from the list/);
  await db.doc('drafts/gl-md').set({ madhab: 'None' }, { merge: true });
  assert.equal((await u('submitProfile')).stage, 'approved', '"None" is an answer');
  assert.equal((await db.doc('profiles/gl-md').get()).data()?.madhab, 'None', 'shown on the profile');

  // A member from before the question is asked when they next send an edit.
  await db.doc('drafts/gl-md').update({ madhab: '' });
  const live = await user('gl-md', { approved: true });
  await assert.rejects(live('submitEdits'), /School of thought is required/);
});

test('a Premium member\'s card says so, and keeps the end date private', async () => {
  await db.doc('profiles/gl-prem').set(profile('gl-prem', 'female', { premiumUntil: Timestamp.fromMillis(Date.now() + 86400000) }));
  await db.doc('profiles/gl-free').set(profile('gl-free', 'female', { premiumUntil: Timestamp.fromMillis(Date.now() - 1000) }));
  const m = await viewerOf('gl-prem', 'gl-prem-m');
  await db.doc('accounts/gl-prem-m/viewed/gl-free').set({ target: 'gl-free', at: Timestamp.now() });
  const cards = (await m('getProfiles', { ids: ['gl-prem', 'gl-free'] })).profiles;
  assert.equal(cards.find((c: any) => c.id === 'gl-prem').premium, true);
  assert.equal(cards.find((c: any) => c.id === 'gl-free').premium, false, 'a lapsed Premium shows no badge');
  assert.equal(JSON.stringify(cards).includes('premiumUntil'), false);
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

  // Too young to marry: nobody is shown, and a profile cannot be sent.
  const born = (age: number) => Date.UTC(new Date().getUTCFullYear() - age, 0, 1);
  await db.doc('drafts/pv-me').set({ dateOfBirth: born(20) }, { merge: true });
  assert.equal(await code(u('previewIntroductions')), 'functions/failed-precondition', 'a groom of 20');
  await db.doc('drafts/pv-me').set({ dateOfBirth: born(21) }, { merge: true });
  assert.ok((await u('previewIntroductions')).profiles.length > 0, 'a groom of 21');
});

test('the personality quiz result shows on the profile; the answers stay private', async () => {
  const a = await user('gl-pq1', { approved: true });
  const viewer = await viewerOf('gl-pq1', 'gl-pq2');
  await db.doc('profiles/gl-pq1').set(profile('gl-pq1', 'female'));
  await db.doc('accounts/gl-pq1').set({ stage: 'approved' }, { merge: true });
  assert.equal(await code(a('savePersonality', { answers: [0, 0, 0] })), 'functions/invalid-argument');
  const result: any = await a('savePersonality', { answers: [3, 0, 3, 0, 3, 0, 3, 0] });
  assert.deepEqual(result, { type: 'planner', e: -8, p: 8 });
  const acc = (await db.doc('accounts/gl-pq1').get()).data();
  assert.deepEqual(acc?.personality.answers, [3, 0, 3, 0, 3, 0, 3, 0]);
  const card = (await viewer('getProfiles', { ids: ['gl-pq1'] }) as any).profiles[0];
  assert.deepEqual(card.personality, { type: 'planner', e: -8, p: 8 });
  assert.equal(JSON.stringify(card).includes('answers'), false, 'answers never leave the account');
});

