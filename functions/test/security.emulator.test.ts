// Holes found in the December 2026 security check, each kept closed by a test.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { getAuth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import { doc, getDoc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';
import sharp from 'sharp';
import { tidyChats } from '../src/chats';
import { legalHoldOf, moveOldLegalHolds } from '../src/legal';
import { cleanOldPhotos } from '../src/photos';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
let env: RulesTestEnvironment;
before(async () => {
  db = admin().db;
  env = await initializeTestEnvironment({
    projectId: 'demo-nikah', firestore: { rules: readFileSync('../firebase/firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
  });
  await db.doc('config/app').set({ limits: { minPhotos: 0, requireIdProof: false, requireLivePhoto: false } });
});
after(() => env.cleanup());

const client = (uid: string, approved = true) => env.authenticatedContext(uid, { approved }).firestore();
const live = async (uid: string) => (await db.doc(`profiles/${uid}`).get()).data()?.live;
const claim = async (uid: string) => (await getAuth().getUser(uid)).customClaims?.approved;
const account = async (uid: string) => (await db.doc(`accounts/${uid}`).get()).data();

/** Sends a profile for [uid] and returns how to call as them, and the version in the queue. */
async function join(uid: string, draft: object = {}) {
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], fullName: `Member ${uid}`, ...draft }));
  const u = await user(uid, {});
  const res = await u('submitProfile');
  return { u, res };
}
/** An approved member whose sign-in says so, whatever the team decides next. */
async function approved(uid: string, gender: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, gender, extra));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], gender, fullName: `Member ${uid}` }));
  return user(uid, { approved: true });
}
const reviewer = () => user('sec-rev', { reviewer: true });

test('a profile the team rejected waits for the team when it is sent again', async () => {
  const { u, res } = await join('sc1');
  const rev = await reviewer();
  await rev('reviewProfile', { uid: 'sc1', decision: 'reject', version: res.version, reason: 'Fake profile.' });
  const again = await u('submitProfile');
  assert.equal(again.stage, 'submitted');
  assert.equal(await live('sc1'), false);
  assert.equal(await claim('sc1'), false);
  const item = (await rev('listReviewQueue')).items.find((i: { uid: string }) => i.uid === 'sc1');
  assert.deepEqual(item.holdReasons, ['Sent again after it was taken down']);

  await rev('reviewProfile', { uid: 'sc1', decision: 'approve', version: again.version });
  assert.equal(await live('sc1'), true, 'live once the team agrees');
  assert.equal(await claim('sc1'), true);
});

test('pausing and resuming does not bring back a held or rejected profile', async () => {
  const held = await approved('sc2', 'female');
  const rev = await reviewer();
  await rev('adminHoldProfile', { uid: 'sc2', reason: 'Reports.' });
  // Their sign-in still says approved.
  const stale = await user('sc2', { approved: true });
  for (const u of [held, stale]) {
    assert.equal(await code(u('setAccountPaused', { paused: false })), 'functions/permission-denied');
  }
  assert.equal(await live('sc2'), false);

  const { res } = await join('sc3');
  const old = await user('sc3', { approved: true });
  await rev('reviewProfile', { uid: 'sc3', decision: 'reject', version: res.version, reason: 'Fake.' });
  assert.equal(await code(old('setAccountPaused', { paused: false })), 'functions/permission-denied');
  assert.equal(await live('sc3'), false);
});

test('a member taken down cannot use their old sign-in to look around or reach anyone', async () => {
  const u = await approved('sc4', 'male');
  await approved('sc4f', 'female');
  await db.doc('accounts/sc4').set({ held: true }, { merge: true });
  for (const [name, data] of [
    ['fetchIntroductions', {}], ['getProfiles', { ids: ['sc4f'] }], ['sendProposal', { to: 'sc4f' }],
    ['requestContact', { to: 'sc4f' }], ['submitEdits', {}], ['listVisitors', {}],
  ] as const) {
    assert.equal(await code(u(name, data)), 'functions/permission-denied', name);
  }
  await db.doc('accounts/sc4').set({ held: false }, { merge: true });
  assert.equal(await code(u('fetchIntroductions')), 'ok');
});

test('approving an edit never lifts a suspension, a hold or a pause', async () => {
  const rev = await reviewer();
  const adm = await user('sec-adm', { reviewer: true, admin: true });
  const edit = async (uid: string) => {
    const u = await approved(uid, 'female');
    await u('submitEdits');
    return { u, version: (await account(uid))?.submissionVersion as number };
  };

  const s = await edit('sc5');
  await adm('adminSetSuspended', { uid: 'sc5', suspended: true, reason: 'Fraud.' });
  await rev('reviewProfile', { uid: 'sc5', decision: 'approve', version: s.version });
  assert.equal(await live('sc5'), false);
  assert.equal(await claim('sc5'), false);
  await adm('adminSetSuspended', { uid: 'sc5', suspended: false, reason: 'Cleared.' });
  assert.equal(await live('sc5'), true, 'back once the suspension is lifted');

  const h = await edit('sc6');
  await rev('adminHoldProfile', { uid: 'sc6', reason: 'Reports.' });
  await rev('reviewProfile', { uid: 'sc6', decision: 'approve', version: h.version });
  assert.equal(await live('sc6'), false);
  assert.equal((await db.doc('profiles/sc6').get()).data()?.held, true, 'still in the list of holds');
  await rev('releaseHold', { uid: 'sc6' });
  assert.equal(await live('sc6'), true);
  assert.equal(await claim('sc6'), true);

  const p = await edit('sc7');
  await p.u('setAccountPaused', { paused: true });
  await rev('reviewProfile', { uid: 'sc7', decision: 'approve', version: p.version });
  assert.equal(await live('sc7'), false, 'they asked not to be shown');
  assert.equal(await claim('sc7'), true, 'and may still use the app');
  await p.u('setAccountPaused', { paused: false });
  assert.equal(await live('sc7'), true);
});

test('releasing a hold does not bring back a rejected or paused profile', async () => {
  const rev = await reviewer();
  const { res } = await join('sc8');
  await rev('adminHoldProfile', { uid: 'sc8', reason: 'x' });
  await rev('reviewProfile', { uid: 'sc8', decision: 'reject', version: res.version, reason: 'Fake.' });
  await rev('releaseHold', { uid: 'sc8' });
  assert.equal(await live('sc8'), false);
  assert.equal(await claim('sc8'), false);

  const u = await approved('sc9', 'female');
  await u('setAccountPaused', { paused: true });
  await rev('adminHoldProfile', { uid: 'sc9', reason: 'x' });
  await rev('releaseHold', { uid: 'sc9' });
  assert.equal(await live('sc9'), false);
  assert.equal(await claim('sc9'), true);
});

test('a suspended member cannot send a profile with their old sign-in', async () => {
  await db.doc('drafts/sc10').set(validDraft({ photos: [] }));
  const u = await user('sc10', {});
  const adm = await user('sec-adm', { reviewer: true, admin: true });
  await adm('adminSetSuspended', { uid: 'sc10', suspended: true, reason: 'Fraud.' });
  assert.equal(await code(u('submitProfile')), 'functions/permission-denied');
  assert.equal((await db.doc('profiles/sc10').get()).exists, false);
});

test('a draft with the wrong kind of value is refused, by the rules and by the server', async () => {
  const good = validDraft({ photos: [], fullName: 'Wrong kinds' });
  for (const bad of [{ profession: 5 }, { qualification: { a: 1 } }, { homeCity: ['x'] }, { practices: 'x' }, { caste: 'x'.repeat(5000) }]) {
    await assertFails(setDoc(doc(client('sc11', false), 'drafts/sc11'), { ...good, ...bad }));
  }
  // Rules cannot look inside a list, so the server does.
  const u = await user('sc11', {});
  for (const bad of [{ photos: [1] }, { almaMaters: [{}] }, { profession: 5 }, { profession: 'x'.repeat(300) }, { dateOfBirth: NaN }]) {
    await db.doc('drafts/sc11').set({ ...good, ...bad });
    assert.equal(await code(u('submitProfile')), 'functions/failed-precondition', JSON.stringify(bad).slice(0, 40));
  }
  assert.equal((await db.doc('submissions/sc11').get()).exists, false, 'nothing reached the queue');
});

test('a complete draft still saves, with room to spare in the rules', async () => {
  const keys = /hasOnly\(\[([\s\S]*?)\]\)/.exec(readFileSync('../firebase/firestore.rules', 'utf8'))![1].match(/'(\w+)'/g)!.map((k) => k.slice(1, -1));
  const bools = ['workSameAsHome', 'qualificationGraduate', 'showCaste', 'allowFamilyShare', 'showOnline', 'intentConfirmed', 'dataConsent',
    'candidateConsent', 'nearbyOptIn', 'allowContactRequests', 'partnerCasteStrict', 'partnerStatesStrict', 'quickStart'];
  const lists = ['almaMaters', 'photos', 'practices', 'extraPractices', 'halalLifestyle', 'partnerMaritalStatuses', 'partnerSects',
    'partnerStates', 'interests'];
  const numbers: Record<string, number> = { dateOfBirth: 883612800000, step: 5, stepVersion: 2, partnerMinAge: 25, partnerMaxAge: 35 };
  const full = Object.fromEntries(keys.map((k) => [k, bools.includes(k) ? true : lists.includes(k) ? ['a'] : numbers[k] ?? 'text']));
  const ref = doc(client('sc12', false), 'drafts/sc12');
  await assertSucceeds(setDoc(ref, full));
  await assertSucceeds(setDoc(ref, { aboutMe: 'Changed' }, { merge: true }));
  // What an empty profile looks like when the app first saves it.
  await assertSucceeds(setDoc(doc(client('sc13', false), 'drafts/sc13'), {
    managedBy: 'self', fullName: '', maritalStatus: '', dateOfBirth: null, partnerMinAge: null, partnerSects: null, partnerCaste: '',
    partnerCasteStrict: null, almaMaters: [], photos: [], practices: [], step: 1, stepVersion: 2,
  }));
});

test('one unreadable profile is left out of the list, not the whole list', async () => {
  await db.doc('profiles/sc14bad').set(profile('sc14bad', 'female', { education: { a: 1 } }));
  await db.doc('profiles/sc14ok').set(profile('sc14ok', 'female'));
  const u = await approved('sc14', 'male');
  const ids = (await u('fetchIntroductions')).profiles.map((p: { id: string }) => p.id);
  assert.ok(ids.includes('sc14ok'));
  assert.ok(!ids.includes('sc14bad'));
  await db.doc('profiles/sc14bad').delete();
});

test('a phone number in any field members can read holds the profile back', async () => {
  for (const [uid, extra] of [['sc15', { profession: 'Doctor 98765 43210' }], ['sc16', { almaMaters: ['insta @someone'] }]] as const) {
    const { res } = await join(uid, extra);
    assert.equal(res.stage, 'submitted');
    assert.equal((await db.doc(`profiles/${uid}`).get()).exists, false);
  }
});

test('a legal hold and the number of reports are not readable by the member', async () => {
  const u = await approved('sc17', 'female', { reportCount: 2 });
  // As holds were kept before: on the account itself.
  await db.doc('accounts/sc17').set({ legalHold: { caseRef: 'Case 1', reason: 'Police', by: 'o', at: Timestamp.now() } }, { merge: true });
  assert.equal((await legalHoldOf('sc17'))?.caseRef, 'Case 1', 'an old hold still counts');
  const before = await u('exportMyData');
  assert.equal(JSON.stringify(before).includes('Case 1'), false);
  assert.equal(before.profile.reportCount, undefined);

  assert.ok(await moveOldLegalHolds() >= 1);
  assert.equal((await getDoc(doc(client('sc17'), 'accounts/sc17'))).data()?.legalHold, undefined);
  assert.equal((await legalHoldOf('sc17'))?.caseRef, 'Case 1');
  await assertFails(getDoc(doc(client('sc17'), 'legalHolds/sc17')));
  await assertFails(getDoc(doc(client('sc17'), 'profiles/sc17')));
});

test('a read marker is a time, and answers are texts to the real questions', async () => {
  const pair = 'sc18a_sc18b';
  await db.doc(`matches/${pair}`).set({ users: ['sc18a', 'sc18b'], status: 'active', readAt: {}, unread: { sc18a: 2, sc18b: 0 } });
  await db.doc('accounts/sc18a').set({ stage: 'approved' });
  const a = client('sc18a');
  await assertFails(updateDoc(doc(a, `matches/${pair}`), { 'readAt.sc18a': 'not a time' }));
  await assertSucceeds(updateDoc(doc(a, `matches/${pair}`), { 'readAt.sc18a': serverTimestamp(), 'unread.sc18a': 0 }));
  await assertSucceeds(updateDoc(doc(a, `matches/${pair}`), { 'unread.sc18a': 0, 'readAt.sc18a': serverTimestamp() }));
  const mine = doc(a, `matches/${pair}/answers/sc18a`);
  await assertFails(setDoc(mine, { answers: { deen1: 5 } }));
  await assertFails(setDoc(mine, { answers: { deen1: 'x'.repeat(2000) } }));
  await assertFails(setDoc(mine, { answers: { other: 'x' } }));
  const ids = [...readFileSync('../lib/models/nikah_journey.dart', 'utf8').matchAll(/JourneyQuestion\('(\w+)'/g)].map((m) => m[1]);
  assert.ok(ids.length >= 12);
  await assertSucceeds(setDoc(mine, { answers: Object.fromEntries(ids.map((q) => [q, 'x'.repeat(500)])), updatedAt: serverTimestamp() }));
});

test('the Verified badge stays after an edit, and an edit does not make a profile new', async () => {
  const joined = Timestamp.fromMillis(Date.now() - 60 * 86400000);
  const u = await approved('sc19', 'female', { verified: true, verifiedDocs: ['education-proof', 'name-proof'], approvedAt: joined });
  for (const type of ['name-proof', 'education-proof']) await db.doc(`accounts/sc19/documents/${type}`).set({ status: 'approved' });
  await u('submitEdits');
  const rev = await reviewer();
  await rev('reviewProfile', { uid: 'sc19', decision: 'approve', version: (await account('sc19'))?.submissionVersion });
  const p = (await db.doc('profiles/sc19').get()).data();
  assert.equal(p?.verified, true);
  assert.equal(p?.approvedAt.toMillis(), joined.toMillis());

  // Documents checked before the profile first goes live count too.
  for (const type of ['name-proof', 'education-proof']) await db.doc(`accounts/sc20/documents/${type}`).set({ status: 'approved' });
  await join('sc20');
  assert.equal((await db.doc('profiles/sc20').get()).data()?.verified, true);
});

test('blocking needs a profile or a connection, so nobody learns a name from an id', async () => {
  await db.doc('profiles/sc21v').set(profile('sc21v', 'female', { name: 'Ayesha Siddiqui' }));
  const u = await user('sc21', {});
  assert.equal(await code(u('blockProfile', { target: 'sc21v' })), 'functions/not-found');
  assert.deepEqual((await u('listBlocks')).blocks, []);
  // A member on hold can still end and block a conversation they have.
  await db.doc('matches/sc21_sc21v').set({ users: ['sc21', 'sc21v'], status: 'active' });
  assert.equal(await code(u('blockProfile', { target: 'sc21v' })), 'ok');
  assert.equal((await db.doc('matches/sc21_sc21v').get()).data()?.status, 'closed');
});

test('an email is shared only when there is no number', async () => {
  const a = await approved('sc22a', 'male');
  const b = await approved('sc22b', 'female');
  await db.doc('accounts/sc22a').set({ phone: '+919800000001', email: 'a@example.com' }, { merge: true });
  await db.doc('accounts/sc22b').set({ email: 'b@example.com' }, { merge: true });
  await db.doc('matches/sc22a_sc22b').set({ users: ['sc22a', 'sc22b'], status: 'active' });
  await a('requestContact', { to: 'sc22b' });
  await b('respondContact', { from: 'sc22a', accept: true });
  const shared = (await db.doc('contactShares/sc22a_sc22b').get()).data();
  assert.deepEqual(shared?.emails, { sc22a: '', sc22b: 'b@example.com' });
});

test('removing someone who is not in the circle changes nobody', async () => {
  const u = await approved('sc23', 'male');
  assert.equal(await code(u('removeGuardian', { guardian: 'sc23-stranger' })), 'ok');
  assert.equal((await db.doc('accounts/sc23-stranger').get()).exists, false);
});

// ─── 29 December 2026 ────────────────────────────────────────────────────────

/** A photo as a phone takes it, with the place and the camera hidden inside. */
const withPlace = () => sharp({ create: { width: 3000, height: 2000, channels: 3, background: '#836' } }).jpeg()
  .withExif({ IFD0: { Make: 'Phone', Model: 'Camera' }, IFD3: { GPSLatitudeRef: 'N', GPSLatitude: '28/1 36/1 0/1', GPSLongitudeRef: 'E', GPSLongitude: '77/1 12/1 0/1' } })
  .toBuffer();
const metadataOf = async (path: string) => sharp((await admin().bucket.file(path).download())[0]).metadata();

test('a shown photo never says where it was taken', async () => {
  const bytes = await withPlace();
  assert.ok((await sharp(bytes).metadata()).exif, 'the upload does say it');
  await admin().bucket.file('photos/sg1/1.jpg').save(bytes, { contentType: 'image/jpeg' });
  await join('sg1', { photos: ['photos/sg1/1.jpg'], photoPrivacy: 'matches' });
  const p = (await db.doc('profiles/sg1').get()).data()!;
  for (const path of [p.photoPaths[0], p.blurPaths[0]]) {
    const m = await metadataOf(path);
    assert.equal(m.exif, undefined, path);
    assert.ok(Math.max(m.width!, m.height!) <= 1440, 'and is no larger than a phone needs');
  }
});

test('a photo that cannot be opened is never shown as it is', async () => {
  await admin().bucket.file('photos/sg2/1.jpg').save(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]), { contentType: 'image/jpeg' });
  const { u, res } = await join('sg2', { photos: ['photos/sg2/1.jpg'] });
  assert.equal(res.live, undefined, 'it waits for the team');
  assert.equal((await admin().bucket.file('published/sg2/1-0.jpg').exists())[0], false);
  const rev = await user('sg-rev', { reviewer: true });
  assert.equal(await code(rev('reviewProfile', { uid: 'sg2', decision: 'approve', version: res.version })), 'functions/failed-precondition');
  void u;
});

test('photos shown before this are cleaned once, a few at a time', async () => {
  const bucket = admin().bucket;
  await db.doc('config/upkeep').delete();
  const old = ['published/sg3/1-0.jpg', 'published/sg3/1-1.jpg', 'published/sg4/1-0.jpg'];
  for (const path of old) await bucket.file(path).save(await withPlace(), { contentType: 'image/jpeg' });
  for (let i = 0; i < 200 && (await db.doc('config/upkeep').get()).data()?.photosClean !== true; i++) await cleanOldPhotos(5);
  for (const path of old) assert.equal((await metadataOf(path)).exif, undefined, path);
  // Done for good: a later run reads one document and stops.
  await bucket.file(old[0]).save(await withPlace(), { contentType: 'image/jpeg' });
  assert.equal(await cleanOldPhotos(5), 0);
  assert.ok((await metadataOf(old[0])).exif);
});

test('somebody who is blocked cannot find out', async () => {
  const her = await approved('sb1', 'female');
  const him = await approved('sb2', 'male');
  await db.doc('matches/sb1_sb2').set({ users: ['sb1', 'sb2'], status: 'active' });
  await her('blockProfile', { target: 'sb2' });
  // He can read this document himself.
  const m = (await db.doc('matches/sb1_sb2').get()).data()!;
  assert.deepEqual([m.status, m.endedBy], ['closed', 'sb1'], 'exactly what unmatching writes');
  await db.collection('events').add({ uid: 'sb2', other: 'sb1', type: 'chat_closed', reason: 'blocked', at: Timestamp.now() });
  assert.equal(/block/i.test(JSON.stringify(await him('exportMyData'))), false, 'nor from the data he downloads');

  // One closed the old way is put right by the daily run.
  await db.doc('matches/sb3_sb4').set({ users: ['sb3', 'sb4'], status: 'blocked' });
  await tidyChats(Date.now());
  assert.equal((await db.doc('matches/sb3_sb4').get()).data()?.status, 'closed');
});

test('a member never learns who on the team decided', async () => {
  const { res } = await join('sr1');
  const rev = await user('sr-rev', { reviewer: true });
  await rev('reviewProfile', { uid: 'sr1', decision: 'changes', reason: 'Please add a photo', version: res.version });
  assert.equal(JSON.stringify(await account('sr1')).includes('sr-rev'), false);
  assert.equal((await db.collection('auditLogs').where('target', '==', 'sr1').where('actor', '==', 'sr-rev').get()).empty, false, 'the audit log does');
});

test('a deletion is only resumed for a real id', async () => {
  const rev = await user('sd-rev', { reviewer: true });
  for (const uid of ['', 'a/b', undefined, 7]) assert.equal(await code(rev('resumeDeletion', { uid })), 'functions/invalid-argument');
});
