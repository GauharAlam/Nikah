// Legal records and legal holds (owner only), and the owner reviewing their own profile.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { getAuth } from 'firebase-admin/auth';
import { createHash } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
let bucket: ReturnType<typeof admin>['bucket'];
const pairId = (a: string, b: string) => [a, b].sort().join('_');
const OWNER_EMAIL = 'owner@nikah.test';

before(() => ({ db, bucket } = admin()));
after(async () => { await db.doc('config/app').delete(); });

/** The owner named in ADMIN_EMAILS, whichever test made the account first. */
async function owner() {
  const auth = getAuth();
  const found = await auth.getUserByEmail(OWNER_EMAIL).catch(() => null);
  const uid = found?.uid ?? 'owner1';
  if (!found) await auth.createUser({ uid, email: OWNER_EMAIL, emailVerified: true });
  return { uid, call: await user(uid, { admin: true, reviewer: true }) };
}

async function chat(a: string, b: string, texts: string[]) {
  for (const uid of [a, b]) {
    await db.doc(`profiles/${uid}`).set(profile(uid, uid === a ? 'male' : 'female'));
    await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  }
  const ref = db.doc(`matches/${pairId(a, b)}`);
  await ref.set({ users: [a, b].sort(), status: 'active', createdAt: Timestamp.now(), unread: {}, readAt: {} });
  for (const [i, text] of texts.entries()) {
    await ref.collection('messages').add({ sender: i % 2 ? b : a, text, sentAt: Timestamp.fromMillis(Date.UTC(2026, 11, 1, 10, i)) });
  }
  return ref;
}

test('only the owner can make a legal record, and it holds every message with a fingerprint', async () => {
  await chat('lg1', 'lg2', ['Assalamu alaikum', 'Send me 50,000 first', 'No']);
  const { uid, call } = await owner();
  const admin2 = await user('lgadmin', { admin: true, reviewer: true });
  for (const name of ['adminLegalChats', 'adminLegalRecordChat', 'adminLegalRecords', 'adminLegalRecord', 'adminLegalHold']) {
    assert.equal(await code(admin2(name, { uid: 'lg1', chatId: pairId('lg1', 'lg2'), id: 'x', reason: 'r', caseRef: 'c', on: true })),
      'functions/permission-denied', name);
  }

  const list = await call('adminLegalChats', { uid: 'lg1' });
  assert.deepEqual(list.chats.map((c: any) => [c.other, c.messages]), [['lg2', 3]]);
  assert.equal(await code(call('adminLegalRecordChat', { chatId: pairId('lg1', 'lg2'), reason: '  ', caseRef: 'FIR 12/2026' })), 'functions/invalid-argument');

  const made = await call('adminLegalRecordChat', { chatId: pairId('lg1', 'lg2'), reason: 'Police asked about a money demand', caseRef: 'FIR 12/2026' });
  assert.equal(made.messages, 3);
  const record = await call('adminLegalRecord', { id: made.id });
  assert.equal(record.intact, true);
  assert.equal(record.fingerprint, made.fingerprint);
  assert.deepEqual(record.content.messages.map((m: any) => [m.sender, m.text]),
    [['lg1', 'Assalamu alaikum'], ['lg2', 'Send me 50,000 first'], ['lg1', 'No']]);
  assert.deepEqual(record.content.members.map((m: any) => m.uid), ['lg1', 'lg2']);

  // The stored file itself hashes to the fingerprint, so it can be checked outside MyQalb.
  const meta = (await db.doc(`legalRecords/${made.id}`).get()).data()!;
  const [stored] = await bucket.file(meta.path).download();
  assert.equal(createHash('sha256').update(stored).digest('hex'), made.fingerprint);

  // A changed copy no longer matches its fingerprint.
  const changed = { ...record.content, messages: record.content.messages.slice(1) };
  await bucket.file(meta.path).save(JSON.stringify(changed));
  assert.equal((await call('adminLegalRecord', { id: made.id })).intact, false);

  const actions = (await db.collection('auditLogs').where('actor', '==', uid).get()).docs.map((d) => d.data().action);
  assert.ok(actions.includes('legal_record_made'));
  assert.ok(actions.includes('legal_record_viewed'));

  await call('adminLegalRecordDelete', { id: made.id, reason: 'Case closed' });
  assert.equal((await db.doc(`legalRecords/${made.id}`).get()).exists, false);
  assert.equal((await bucket.file(meta.path).exists())[0], false);
});

test('a legal hold keeps the conversations when the member, or the other person, is deleted', async () => {
  await chat('lh1', 'lh2', ['Hello', 'Threat']);
  await chat('lh3', 'lh4', ['Unrelated']);
  const { call } = await owner();
  await call('adminLegalHold', { uid: 'lh1', on: true, reason: 'Harassment complaint', caseRef: 'Case 7' });
  assert.equal((await db.doc('legalHolds/lh1').get()).data()?.caseRef, 'Case 7');
  assert.equal((await db.doc('accounts/lh1').get()).data()?.legalHold, undefined, 'the member can read their account');

  // The other person leaves: the shared conversation is copied before it goes.
  await call('adminDeleteMember', { uid: 'lh2', confirm: 'lh2', reason: 'Asked to leave' });
  assert.equal((await db.doc(`matches/${pairId('lh1', 'lh2')}`).get()).exists, false);
  const kept = (await db.collection('legalRecords').where('chatId', '==', pairId('lh1', 'lh2')).get()).docs;
  assert.equal(kept.length, 1);
  assert.equal(kept[0].data().caseRef, 'Case 7');
  assert.equal(kept[0].data().messages, 2);

  await call('adminDeleteMember', { uid: 'lh3', confirm: 'lh3', reason: 'Asked to leave' });
  assert.equal((await db.collection('legalRecords').where('chatId', '==', pairId('lh3', 'lh4')).get()).size, 0, 'no hold, nothing kept');

  await call('adminLegalHold', { uid: 'lh1', on: false, reason: 'Complaint withdrawn' });
  assert.equal((await db.doc('legalHolds/lh1').get()).exists, false);
});

test('the owner may review their own profile, and the audit says so; other staff may not', async () => {
  await db.doc('config/app').set({ limits: { minPhotos: 0, reviewBeforeLive: true } });
  const { uid, call } = await owner();
  await getAuth().updateUser(uid, { phoneNumber: '+919900000101' }).catch(() => undefined);
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [] }));
  await db.doc(`accounts/${uid}/documents/name-proof`).set({ status: 'pending' });
  await db.doc(`accounts/${uid}/documents/live-photo`).set({ status: 'pending' });
  const { version } = await call('submitProfile');
  assert.ok((await call('listReviewQueue')).items.some((i: any) => i.uid === uid));
  await call('reviewProfile', { uid, decision: 'approve', version });
  const entry = (await db.collection('auditLogs').where('target', '==', uid).where('action', '==', 'profile_approve').get()).docs[0];
  assert.match(entry.data().detail, /owner, own profile/);

  const rev = await user('selfrev', { reviewer: true }, '+919900000102');
  await db.doc('drafts/selfrev').set(validDraft({ photos: [] }));
  await db.doc('accounts/selfrev/documents/name-proof').set({ status: 'pending' });
  await db.doc('accounts/selfrev/documents/live-photo').set({ status: 'pending' });
  const mine = (await rev('submitProfile')).version;
  assert.equal((await rev('listReviewQueue')).items.some((i: any) => i.uid === 'selfrev'), false);
  assert.equal(await code(rev('reviewProfile', { uid: 'selfrev', decision: 'approve', version: mine })), 'functions/permission-denied');
});
