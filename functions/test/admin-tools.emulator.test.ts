// Announcements, closing a chat, removing a photo or text, the funnel, products and universities.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, code, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
let bucket: ReturnType<typeof admin>['bucket'];
const boss = () => user('tooladmin', { admin: true, reviewer: true });
const reviewer = () => user('toolrev', { reviewer: true });
const pairId = (a: string, b: string) => [a, b].sort().join('_');
const notes = async (uid: string) => (await db.collection(`accounts/${uid}/notifications`).get()).docs.map((d) => d.data());

before(() => ({ db, bucket } = admin()));
after(async () => { await db.doc('config/app').delete(); await db.doc('config/universities').delete(); await db.doc('teamSettings/agentForm').delete(); });

async function member(uid: string, gender: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, gender, extra));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  return user(uid, { approved: true });
}

test('an announcement reaches only its audience, is counted first, and is limited per day', async () => {
  await member('ann1', 'female', { location: 'Lucknow, Uttar Pradesh' });
  await member('ann2', 'female', { location: 'Kanpur, Uttar Pradesh' });
  await member('ann3', 'male', { location: 'Lucknow, Uttar Pradesh' });
  const a = await boss();
  const audience = { gender: 'female', city: 'lucknow' };
  assert.equal((await a('adminAnnounce', { audience, dryRun: true, deepLink: '/notifications' })).count >= 1, true);
  const before = (await notes('ann1')).length;
  const { count } = await a('adminAnnounce', { audience, title: 'Ramadan Mubarak', body: 'Iftar timings are in the app.', deepLink: '/notifications' });
  assert.ok(count >= 1);
  const got = (await notes('ann1')).filter((n) => n.type === 'announcement');
  assert.equal((await notes('ann1')).length, before + 1);
  assert.equal(got[0].title, 'Ramadan Mubarak');
  assert.equal((await notes('ann2')).filter((n) => n.type === 'announcement').length, 0, 'another city');
  assert.equal((await notes('ann3')).filter((n) => n.type === 'announcement').length, 0, 'men were not asked');

  assert.equal(await code(a('adminAnnounce', { audience: {}, title: 'x', body: 'y', deepLink: 'https://evil.example' })), 'functions/invalid-argument');
  await a('adminAnnounce', { audience: { city: 'Nowhere' }, title: 'Two', body: 'Second today', deepLink: '/notifications' });
  assert.equal(await code(a('adminAnnounce', { audience: { city: 'Nowhere' }, title: 'Three', body: 'Too many', deepLink: '/notifications' })), 'functions/resource-exhausted');
  assert.equal(await code((await reviewer())('adminAnnounce', { audience: {}, dryRun: true, deepLink: '/notifications' })), 'functions/permission-denied');
  assert.equal((await a('adminAnnouncements')).announcements.length, 2);
});

test('the team can close a chat for safety without reading it', async () => {
  await member('cc1', 'male');
  await member('cc2', 'female');
  await db.doc(`matches/${pairId('cc1', 'cc2')}`).set({ users: ['cc1', 'cc2'], status: 'active', createdAt: Timestamp.now(), unread: {}, readAt: {} });
  const r = await reviewer();
  const file = await r('adminGetMember', { uid: 'cc1' });
  assert.deepEqual(file.chats.map((c: any) => c.other), ['cc2']);
  assert.equal(file.chats[0].otherName, 'cc2');
  await r('adminCloseChat', { uid: 'cc1', other: 'cc2', reason: 'Asked for money' });
  const m = (await db.doc(`matches/${pairId('cc1', 'cc2')}`).get()).data();
  assert.equal(m?.status, 'closed');
  assert.equal(m?.closedReason, 'team');
  for (const uid of ['cc1', 'cc2']) {
    assert.ok((await notes(uid)).some((n) => n.body === 'Our team closed this conversation to keep MyQalb safe.'));
  }
  assert.equal(await code(r('adminCloseChat', { uid: 'cc1', other: 'cc2', reason: 'again' })), 'functions/failed-precondition');
});

test('one photo or one piece of text can be removed, and the member is told why', async () => {
  const path = 'published/rp1/a.jpg';
  await bucket.file(path).save(Buffer.from([0xff, 0xd8, 0xff]));
  await bucket.file('published/rp1/a-blur.jpg').save(Buffer.from([0xff, 0xd8, 0xff]));
  await member('rp1', 'female', { photoPaths: [path, 'published/rp1/b.jpg'], blurPaths: ['published/rp1/a-blur.jpg', 'published/rp1/b-blur.jpg'], aboutMe: 'Call me on 98765 43210' });
  await db.doc('drafts/rp1').set({ photos: ['photos/rp1/c.jpg'], aboutMe: 'Call me on 98765 43210' });
  const r = await reviewer();
  assert.equal(await code(r('adminRemovePhoto', { uid: 'rp1', path: 'published/other/a.jpg', reason: 'x' })), 'functions/invalid-argument');
  await r('adminRemovePhoto', { uid: 'rp1', path, reason: 'Shows contact details' });
  assert.deepEqual((await db.doc('profiles/rp1').get()).data()?.photoPaths, ['published/rp1/b.jpg']);
  assert.equal((await bucket.file(path).exists())[0], false);
  // Its blurred copy too, so the other photos of a masked profile keep showing.
  assert.deepEqual((await db.doc('profiles/rp1').get()).data()?.blurPaths, ['published/rp1/b-blur.jpg']);
  assert.equal((await bucket.file('published/rp1/a-blur.jpg').exists())[0], false);
  assert.ok((await notes('rp1')).some((n) => n.title === 'Our team removed a photo' && n.body === 'Shows contact details'));

  assert.equal(await code(r('adminClearField', { uid: 'rp1', field: 'name', reason: 'x' })), 'functions/invalid-argument');
  await r('adminClearField', { uid: 'rp1', field: 'aboutMe', reason: 'Has a phone number' });
  assert.equal((await db.doc('profiles/rp1').get()).data()?.aboutMe, '');
  assert.equal((await db.doc('drafts/rp1').get()).data()?.aboutMe, '');
});

test('the funnel counts members per step from the history', async () => {
  const at = Timestamp.now();
  await db.collection('events').add({ uid: 'fx1', type: 'proposal_sent', other: 'fx2', at });
  await db.collection('events').add({ uid: 'fx1', type: 'proposal_sent', other: 'fx3', at });
  await db.collection('events').add({ uid: 'fx4', type: 'proposal_sent', other: 'fx2', at });
  const f = await (await reviewer())('adminFunnel', { days: 7 });
  const proposed = f.steps.find((s: any) => s.key === 'proposed');
  assert.ok(proposed.members >= 2);
  assert.equal(f.steps[0].key, 'joined');
  assert.ok(f.proposals.sent >= 3);
});

test('products and universities change without a new app', async () => {
  const a = await boss();
  await a('adminUpdateProducts', { products: { nikah_credits_large: { kind: 'credits', credits: 10 }, nikah_monthly: { kind: 'subscription', active: false } } });
  const products = (await db.doc('config/app').get()).data()?.products;
  assert.deepEqual(Object.keys(products).sort(), ['nikah_credits_large', 'nikah_monthly'], 'the table is replaced as a whole');
  assert.equal((await a('adminGetConfig')).products.nikah_monthly.active, false);
  assert.equal(await code(a('adminUpdateProducts', { products: { 'Bad Id': { kind: 'credits', credits: 1 } } })), 'functions/invalid-argument');

  await a('adminUpdateUniversities', { added: [{ name: 'Noorbagh University', code: 'NBU' }], hidden: ['Tezpur University'] });
  const u = await a('adminGetUniversities');
  assert.deepEqual(u.added, [{ name: 'Noorbagh University', code: 'NBU', group: 'More universities' }]);
  assert.deepEqual(u.hidden, ['Tezpur University']);
  assert.equal(await code((await reviewer())('adminUpdateUniversities', { added: [], hidden: [] })), 'functions/permission-denied');
});

test('the form for agents is kept for admins alone', async () => {
  const a = await boss();
  assert.deepEqual(await a('adminAgentForm'), { formUrl: '', answersUrl: '' });
  const form = { formUrl: 'https://forms.gle/AbC12', answersUrl: 'https://docs.google.com/spreadsheets/d/abc/edit' };
  await a('adminSaveAgentForm', form);
  assert.deepEqual(await a('adminAgentForm'), form);
  assert.equal(await code(a('adminSaveAgentForm', { formUrl: 'https://example.com' })), 'functions/invalid-argument');
  const rev = await reviewer();
  assert.equal(await code(rev('adminAgentForm')), 'functions/permission-denied');
  assert.equal(await code(rev('adminSaveAgentForm', form)), 'functions/permission-denied');
});
