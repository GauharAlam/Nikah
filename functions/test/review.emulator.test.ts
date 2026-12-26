// Review integrity, with review before going live: what a reviewer saw is what
// gets published, and nobody reviews themselves.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { admin, code, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;

async function submitted(uid: string, draft: object = {}) {
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], ...draft }));
  await db.doc(`accounts/${uid}/documents/name-proof`).set({ status: 'pending' });
  await db.doc(`accounts/${uid}/documents/live-photo`).set({ status: 'pending' });
  const u = await user(uid, {}, `+9199${String(Math.abs(hash(uid))).padEnd(8, '0').slice(0, 8)}`);
  await db.doc('config/app').set({ limits: { minPhotos: 0, reviewBeforeLive: true } });
  const res = await u('submitProfile');
  return { u, version: res.version as number };
}

const hash = (s: string) => [...s].reduce((a, c) => (a * 31 + c.charCodeAt(0)) | 0, 7);

before(() => { db = admin().db; });

test('SEC-03: a reviewer cannot approve their own profile', async () => {
  const { version } = await submitted('selfrev');
  const r = await user('selfrev', { reviewer: true });
  assert.equal(await code(r('reviewProfile', { uid: 'selfrev', decision: 'approve', version })), 'functions/permission-denied');
  assert.equal((await db.doc('profiles/selfrev').get()).exists, false);
});

test('SEC-03: a reviewer cannot approve their own document', async () => {
  const r = await user('selfdoc', { reviewer: true });
  await db.doc('accounts/selfdoc/documents/name-proof').set({ status: 'pending', paths: [] });
  assert.equal(await code(r('reviewDocument', { uid: 'selfdoc', type: 'name-proof', decision: 'approve' })), 'functions/permission-denied');
});

test('SEC-03: nothing can be approved unless it is waiting', async () => {
  const r = await user('rev1', { reviewer: true });
  await db.doc('drafts/never').set(validDraft({ photos: [] }));
  await db.doc('accounts/never').set({ stage: 'draft' });
  assert.equal(await code(r('reviewProfile', { uid: 'never', decision: 'approve', version: 1 })), 'functions/failed-precondition');
  assert.equal((await db.doc('profiles/never').get()).exists, false);
});

test('SEC-03: an unknown document type is refused', async () => {
  const r = await user('rev1', { reviewer: true });
  assert.equal(await code(r('reviewDocument', { uid: 'someone', type: 'anything', decision: 'approve' })), 'functions/invalid-argument');
  assert.equal((await db.doc('accounts/someone/documents/anything').get()).exists, false);
});

test('SEC-04: edits made after submission never reach the published card', async () => {
  const { version } = await submitted('toctou', { fullName: 'Reviewed Name' });
  await db.doc('drafts/toctou').set({ fullName: 'Swapped Name' }, { merge: true });
  const r = await user('rev1', { reviewer: true });
  await r('reviewProfile', { uid: 'toctou', decision: 'approve', version });
  assert.equal((await db.doc('profiles/toctou').get()).data()?.name, 'Reviewed Name');
});

test('SEC-04: an under-18 date of birth set after submission is not published', async () => {
  const { version } = await submitted('minor');
  await db.doc('drafts/minor').set({ dateOfBirth: Date.now() - 15 * 365 * 86400000 }, { merge: true });
  const r = await user('rev1', { reviewer: true });
  await r('reviewProfile', { uid: 'minor', decision: 'approve', version });
  const age = (Date.now() - (await db.doc('profiles/minor').get()).data()?.dateOfBirth) / (365.25 * 86400000);
  assert.ok(age >= 18);
});

test('SEC-04: a decision on an older version is refused', async () => {
  const { u, version } = await submitted('stale');
  await db.doc('accounts/stale').set({ stage: 'draft' }, { merge: true });
  const second = (await u('submitProfile')).version;
  assert.equal(second, version + 1);
  const r = await user('rev1', { reviewer: true });
  assert.equal(await code(r('reviewProfile', { uid: 'stale', decision: 'approve', version })), 'functions/failed-precondition');
});

test('SEC-06: with requirePhone on, submitting needs a verified phone, and only that number is stored', async () => {
  await db.doc('drafts/nophone').set(validDraft({ photos: [], phone: '+910000000000' }));
  await db.doc('accounts/nophone/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/nophone/documents/live-photo').set({ status: 'pending' });
  await db.doc('config/app').set({ limits: { minPhotos: 0, reviewBeforeLive: true, requirePhone: true } });
  const u = await user('nophone', {});
  assert.equal(await code(u('submitProfile')), 'functions/failed-precondition');

  // Off, the profile goes in, but a typed number is still never stored.
  await db.doc('config/app').set({ limits: { minPhotos: 0, reviewBeforeLive: true } });
  await u('submitProfile');
  assert.equal((await db.doc('accounts/nophone').get()).data()?.phone, undefined);
  await db.doc('config/app').set({ limits: { minPhotos: 0, reviewBeforeLive: true, requirePhone: true } });

  await db.doc('drafts/hasphone').set(validDraft({ photos: [], phone: '+910000000000' }));
  await db.doc('accounts/hasphone/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/hasphone/documents/live-photo').set({ status: 'pending' });
  const v = await user('hasphone', {}, '+919876500001');
  const { version } = await v('submitProfile');
  const r = await user('rev1', { reviewer: true });
  await r('reviewProfile', { uid: 'hasphone', decision: 'approve', version });
  assert.equal((await db.doc('accounts/hasphone').get()).data()?.phone, '+919876500001');
});

test('a reviewer can ask for changes, naming the photos, and the member can resubmit', async () => {
  const { u, version } = await submitted('changes');
  const r = await user('rev1', { reviewer: true });
  await r('reviewProfile', { uid: 'changes', decision: 'changes', reason: 'Add a clearer photo', version, rejectedPhotos: ['photos/changes/1.jpg'] });
  const acc = (await db.doc('accounts/changes').get()).data();
  assert.equal(acc?.stage, 'changes_requested');
  assert.equal(acc?.rejectionReason, 'Add a clearer photo');
  assert.deepEqual(acc?.rejectedPhotos, ['photos/changes/1.jpg']);
  assert.equal((await u('submitProfile')).stage, 'submitted');
  assert.equal((await db.doc('submissions/changes').get()).exists, true);
});

test('an approved member cannot resubmit over their live profile', async () => {
  const { u, version } = await submitted('live');
  const r = await user('rev1', { reviewer: true });
  await r('reviewProfile', { uid: 'live', decision: 'approve', version });
  assert.equal(await code(u('submitProfile')), 'functions/failed-precondition');
  assert.equal((await db.doc('accounts/live').get()).data()?.stage, 'approved');
});

test('submitting records consent with the policy version', async () => {
  await submitted('consent');
  const c = (await db.doc('accounts/consent/consents/data_processing').get()).data();
  assert.equal(typeof c?.policyVersion, 'string');
  assert.ok(c?.acceptedAt);
  assert.ok(c?.purpose);
});

test('document decisions follow the six states and viewing marks it under review', async () => {
  const u = await user('docs', {});
  const { bucket } = admin();
  const path = 'verification/docs/name-proof/1.jpg';
  await bucket.file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]), { contentType: 'image/jpeg' });
  assert.equal((await u('submitDocument', { type: 'name-proof', paths: [path] })).status, 'pending');
  const r = await user('rev1', { reviewer: true });
  await r('getDocumentUrl', { uid: 'docs', type: 'name-proof' });
  assert.equal((await db.doc('accounts/docs/documents/name-proof').get()).data()?.status, 'under_review');
  await r('reviewDocument', { uid: 'docs', type: 'name-proof', decision: 'resubmit', reason: 'Too dark' });
  assert.equal((await db.doc('accounts/docs/documents/name-proof').get()).data()?.status, 'resubmission_required');
  assert.equal(await code(r('reviewDocument', { uid: 'docs', type: 'name-proof', decision: 'approve' })), 'functions/failed-precondition');
});

test('a live photo is kept with its time and place, for staff only', async () => {
  const u = await user('selfie', {});
  const { bucket } = admin();
  const ref = db.doc('accounts/selfie/documents/live-photo');
  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);
  const put = async (name: string, bytes = jpeg, contentType = 'image/jpeg') => {
    const path = `verification/selfie/live-photo/${name}`;
    await bucket.file(path).save(bytes, { contentType });
    return path;
  };
  const capture = (place: string) => ({ at: Date.now(), lat: 28.61, lng: 77.2, accuracy: 1500, place, mocked: false });
  const send = (paths: string[], more: object = {}) => u('submitDocument', { type: 'live-photo', paths, ...more });

  const one = await put('1.jpg');
  assert.equal(await code(send([one])), 'functions/failed-precondition', 'no place or time');
  assert.equal(await code(send([one], { capture: { ...capture('Delhi'), at: Date.now() - 3600000 } })), 'functions/failed-precondition', 'an old photo');
  assert.equal(await code(send([one, await put('2.jpg')], { capture: capture('Delhi') })), 'functions/invalid-argument', 'one photo only');
  const pdf = await put('3.pdf', Buffer.from('%PDF-1.4 test'), 'application/pdf');
  assert.equal(await code(send([pdf], { capture: capture('Delhi') })), 'functions/invalid-argument', 'a photo, not a PDF');
  assert.equal((await ref.get()).exists, false);

  await send([one], { capture: capture('Delhi') });
  const consent = (await db.doc('accounts/selfie/consents/live_photo').get()).data();
  assert.ok(consent?.acceptedAt);
  assert.match(consent?.purpose, /never shown on a profile/);

  await send([await put('4.jpg')], { capture: capture('Patna') });
  const r = await user('rev4', { reviewer: true });
  const waiting = (await r('adminListDocuments')).documents.find((d: any) => d.uid === 'selfie');
  assert.equal(waiting.capture.place, 'Patna');
  assert.equal(waiting.previous[0].capture.place, 'Delhi');

  // Approving the earlier one brings back its own place, and it earns no tag on the profile.
  await db.doc('profiles/selfie').set({ name: 'Selfie', verifiedDocs: [], verified: false });
  await db.doc('accounts/selfie').set({ stage: 'approved' }, { merge: true });
  const a = await user('adm4', { reviewer: true, admin: true });
  await a('reviewDocument', { uid: 'selfie', type: 'live-photo', decision: 'approve', upload: '1.jpg' });
  assert.equal((await ref.get()).data()?.capture.place, 'Delhi');
  const card = (await db.doc('profiles/selfie').get()).data()!;
  assert.deepEqual([card.verifiedDocs, card.verified], [[], false]);
  assert.equal(/Delhi|live-photo/.test(JSON.stringify(card)), false);
});

test('a document still needs no time or place', async () => {
  const u = await user('plain', {});
  const path = 'verification/plain/education-proof/1.jpg';
  await admin().bucket.file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]), { contentType: 'image/jpeg' });
  await u('submitDocument', { type: 'education-proof', paths: [path], capture: { at: 1, lat: 1, lng: 1, accuracy: 1 } });
  const d = (await db.doc('accounts/plain/documents/education-proof').get()).data()!;
  assert.equal(d.capture, undefined);
  assert.equal((await db.doc('accounts/plain/consents/live_photo').get()).exists, false);
});

test('an earlier upload stays, and an admin may approve it after a new one came', async () => {
  const u = await user('twice', {});
  const { bucket } = admin();
  const ref = db.doc('accounts/twice/documents/name-proof');
  const send = async (name: string) => {
    const path = `verification/twice/name-proof/${name}`;
    await bucket.file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]), { contentType: 'image/jpeg' });
    await u('submitDocument', { type: 'name-proof', paths: [path] });
  };
  const of = { uid: 'twice', type: 'name-proof' };
  const r = await user('rev2', { reviewer: true });
  const a = await user('adm2', { reviewer: true, admin: true });

  await send('1.jpg');
  await r('reviewDocument', { ...of, decision: 'resubmit', reason: 'Too dark', upload: '1.jpg' });
  await send('2.jpg');
  const waiting = (await r('adminListDocuments')).documents.find((d: any) => d.uid === 'twice');
  assert.equal(waiting.upload, '2.jpg');
  assert.deepEqual(waiting.previous.map((p: any) => [p.upload, p.status, p.reason, p.count]), [['1.jpg', 'resubmission_required', 'Too dark', 1]]);
  assert.equal(JSON.stringify(waiting).includes('verification/'), false, 'no path leaves the server');

  // Looking at the earlier one leaves the new one waiting, and is logged as what it is.
  const link = await r('getDocumentUrl', { ...of, upload: '1.jpg' });
  assert.match(decodeURIComponent(link.urls[0]), /name-proof\/1\.jpg/);
  assert.equal((await ref.get()).data()?.status, 'pending');
  const views = await db.collection('auditLogs').where('target', '==', 'twice').where('action', '==', 'document_viewed').get();
  assert.deepEqual(views.docs.map((x) => x.data().detail), ['name-proof (earlier upload)']);

  // A file sent after the page was opened is never decided unseen.
  assert.equal(await code(r('getDocumentUrl', { ...of, upload: '9.jpg' })), 'functions/failed-precondition');
  assert.equal(await code(a('reviewDocument', { ...of, decision: 'approve', upload: '9.jpg' })), 'functions/failed-precondition');
  // Only an admin, and only to approve.
  assert.equal(await code(r('reviewDocument', { ...of, decision: 'approve', upload: '1.jpg' })), 'functions/permission-denied');
  assert.equal(await code(a('reviewDocument', { ...of, decision: 'reject', reason: 'No', upload: '1.jpg' })), 'functions/failed-precondition');

  await a('reviewDocument', { ...of, decision: 'approve', upload: '1.jpg' });
  const d = (await ref.get()).data()!;
  assert.equal(d.status, 'approved');
  assert.deepEqual(d.paths, ['verification/twice/name-proof/1.jpg']);
  assert.equal(d.rejectionReason, undefined);
  assert.deepEqual(d.previous.map((p: any) => [p.paths[0].split('/').pop(), p.status]), [['2.jpg', 'replaced']]);
  assert.equal(await code(a('reviewDocument', { ...of, decision: 'approve', upload: '2.jpg' })), 'functions/failed-precondition');
  const told = await db.collection('accounts/twice/notifications').where('title', '==', 'Document approved').get();
  assert.equal(told.size, 1);
});

test('an admin may approve a document that was turned down, a reviewer may not', async () => {
  const ref = db.doc('accounts/mind/documents/name-proof');
  await ref.set({ status: 'resubmission_required', paths: ['verification/mind/name-proof/1.jpg'], rejectionReason: 'Too dark' });
  const of = { uid: 'mind', type: 'name-proof', decision: 'approve', upload: '1.jpg' };
  const r = await user('rev3', { reviewer: true });
  assert.equal(await code(r('reviewDocument', of)), 'functions/permission-denied');
  const a = await user('adm3', { reviewer: true, admin: true });
  assert.equal(await code(a('reviewDocument', { ...of, upload: undefined })), 'functions/failed-precondition', 'the file must be named');
  await a('reviewDocument', of);
  assert.equal((await ref.get()).data()?.status, 'approved');
});

test('SEC-15: a file whose bytes do not match its type is refused and removed', async () => {
  const u = await user('badfile', {});
  const { bucket } = admin();
  const path = 'verification/badfile/name-proof/1.jpg';
  await bucket.file(path).save(Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"></svg>'), { contentType: 'image/jpeg' });
  assert.equal(await code(u('submitDocument', { type: 'name-proof', paths: [path] })), 'functions/invalid-argument');
  assert.equal((await bucket.file(path).exists())[0], false);
});

test('an approved friend pays both: the inviter and the friend', async () => {
  const inviter = await user('refInviter', { approved: true });
  const before = await inviter('getInviteCode');
  assert.match(before.code, /^[A-Z0-9]{6}$/);
  assert.equal(before.link, `https://demo-nikah.web.app/ref/${before.code}`);
  assert.deepEqual([before.invited, before.earned, before.waiting], [0, 0, 0]);
  assert.deepEqual([before.perInvite, before.friendGets, before.cap], [2, 2, 10]);

  const { version } = await submitted('refFriend', { inviteCode: before.code });
  await db.doc('drafts/refSlow').set({ quickStart: true, inviteCode: before.code });
  assert.equal((await inviter('getInviteCode')).waiting, 2, 'both entered the code; neither approved yet');

  const r = await user('refReviewer', { reviewer: true });
  await r('reviewProfile', { uid: 'refFriend', decision: 'approve', version });

  const after = await inviter('getInviteCode');
  assert.deepEqual([after.code, after.invited, after.earned, after.waiting], [before.code, 1, 2, 1]);
  assert.equal((await db.doc('accounts/refInviter').get()).data()?.purchasedCredits, 2);
  const friend = (await db.doc('accounts/refFriend').get()).data();
  assert.equal(friend?.purchasedCredits, 2, 'the friend gets credits too');
  assert.equal((await db.doc('inviteClaims/refFriend').get()).data()?.welcome, 2);
});
