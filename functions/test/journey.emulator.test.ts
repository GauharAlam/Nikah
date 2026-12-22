// The five steps after a match: what ticks by itself, and that one person's yes stays theirs.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { tidyChats } from '../src/chats';
import { admin, code, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;
const pair = (a: string, b: string) => `matches/${a}_${b}`;

async function matched(a: string, b: string, extra: object = {}) {
  await db.doc(`profiles/${a}`).set(profile(a, 'male'));
  await db.doc(`profiles/${b}`).set(profile(b, 'female'));
  for (const u of [a, b]) await db.doc(`accounts/${u}`).set({ stage: 'approved' });
  await db.doc(pair(a, b)).set({ users: [a, b], status: 'active', unread: {}, readAt: {}, createdAt: Timestamp.now(), ...extra });
  return [await user(a, { approved: true }), await user(b, { approved: true })];
}
const match = async (a: string, b: string) => (await db.doc(pair(a, b)).get()).data()!;
const own = async (uid: string, other: string) => (await db.doc(`accounts/${uid}/journeys/${other}`).get()).data();
const news = async (uid: string) =>
  (await db.collection(`accounts/${uid}/notifications`).where('title', '==', 'Good news in your journey').get()).docs.map((d) => d.data());

/** Triggers answer on their own time. */
async function until(what: string, check: () => Promise<boolean>) {
  for (let i = 0; i < 60; i++) {
    if (await check()) return;
    await new Promise((r) => setTimeout(r, 250));
  }
  assert.fail(what);
}

before(() => { db = admin().db; });

test('talking is done once both have written, and a guardian does not count', async () => {
  await matched('ja1', 'ja2');
  const say = (sender: string, extra: object = {}) =>
    db.collection(`${pair('ja1', 'ja2')}/messages`).add({ sender, text: 'Salam', sentAt: Timestamp.now(), ...extra });
  await say('ja1');
  await until('the first message is counted', async () => (await match('ja1', 'ja2')).unread.ja2 === 1);
  await say('abu', { waliOf: 'ja2' });
  await until('the guardian is counted', async () => (await match('ja1', 'ja2')).unread.ja2 === 2);
  await say('ja1');
  await until('the third message is counted', async () => (await match('ja1', 'ja2')).unread.ja2 === 3);
  assert.equal((await match('ja1', 'ja2')).talkedAt, undefined);
  await say('ja2');
  await until('both have written', async () => (await match('ja1', 'ja2')).talkedAt !== undefined);
});

test('answering the questions is marked for the pair, without the answers', async () => {
  await matched('jb1', 'jb2');
  await db.doc(`${pair('jb1', 'jb2')}/answers/jb1`).set({ answers: { deen1: 'Five prayers' } });
  await until('marked', async () => (await match('jb1', 'jb2')).answered?.jb1 === true);
  const m = await match('jb1', 'jb2');
  assert.equal(m.answered.jb2, undefined);
  assert.equal(JSON.stringify(m).includes('Five prayers'), false);
});

test('an agreed meeting is kept on the match, and goes when it is cancelled', async () => {
  const [a, b] = await matched('jc1', 'jc2');
  const near = Date.now() + 2 * day;
  const far = Date.now() + 5 * day;
  const first = (await a('proposeMeeting', { other: 'jc2', at: far, mode: 'video' })).id;
  const second = (await a('proposeMeeting', { other: 'jc2', at: near, mode: 'audio' })).id;
  assert.equal((await match('jc1', 'jc2')).meetingAt, undefined, 'only suggested');
  await b('respondMeeting', { other: 'jc1', meetingId: first, action: 'accept' });
  assert.equal((await match('jc1', 'jc2')).meetingAt.toMillis(), far);
  await b('respondMeeting', { other: 'jc1', meetingId: second, action: 'accept' });
  assert.equal((await match('jc1', 'jc2')).meetingAt.toMillis(), near, 'the earlier one');
  await a('respondMeeting', { other: 'jc2', meetingId: second, action: 'cancel' });
  assert.equal((await match('jc1', 'jc2')).meetingAt.toMillis(), far);
  await b('respondMeeting', { other: 'jc1', meetingId: first, action: 'cancel' });
  assert.equal((await match('jc1', 'jc2')).meetingAt, undefined);
});

test('one yes tells the other nothing; a yes from both tells both', async () => {
  const [a, b] = await matched('jd1', 'jd2');
  const before = JSON.stringify(await match('jd1', 'jd2'));
  assert.deepEqual(await a('saveJourney', { other: 'jd2', istikhara: true }), { ok: true });
  const afterYes = await a('saveJourney', { other: 'jd2', decision: 'yes' });
  assert.deepEqual([(await own('jd1', 'jd2'))?.istikhara, (await own('jd1', 'jd2'))?.decision], [true, 'yes']);
  assert.equal(JSON.stringify(await match('jd1', 'jd2')), before, 'the shared match does not change');
  assert.equal((await db.collection('accounts/jd2/notifications').get()).size, 0);

  // A no looks the same from the other side, and either can change their mind.
  assert.deepEqual(await b('saveJourney', { other: 'jd1', decision: 'no' }), afterYes);
  assert.equal(JSON.stringify(await match('jd1', 'jd2')), before);
  assert.equal((await db.collection('accounts/jd1/notifications').get()).size, 0);
  assert.deepEqual(await a('saveJourney', { other: 'jd2', decision: 'yes' }), afterYes);
  await a('saveJourney', { other: 'jd2', decision: null });
  assert.equal((await own('jd1', 'jd2'))?.decision, undefined);
  assert.equal((await own('jd1', 'jd2'))?.istikhara, true, 'the rest stays');

  await b('saveJourney', { other: 'jd1', decision: 'yes' });
  assert.equal((await match('jd1', 'jd2')).agreedAt, undefined, 'the first took theirs back');
  await a('saveJourney', { other: 'jd2', decision: 'yes' });
  assert.ok((await match('jd1', 'jd2')).agreedAt);
  assert.deepEqual((await news('jd2')).map((n) => n.deepLink), ['/journey/jd1']);
  assert.equal((await news('jd1')).length, 0, 'who completed it sees it on the page');
  assert.equal(await code(b('saveJourney', { other: 'jd1', decision: 'no' })), 'functions/failed-precondition');
});

test('two yes at the same moment still meet', async () => {
  const [a, b] = await matched('je1', 'je2');
  await Promise.all([a('saveJourney', { other: 'je2', decision: 'yes' }), b('saveJourney', { other: 'je1', decision: 'yes' })]);
  assert.ok((await match('je1', 'je2')).agreedAt);
  assert.equal((await news('je1')).length + (await news('je2')).length, 1);
});

test('only the two people of an open match decide, and a wrong step is refused', async () => {
  const [a] = await matched('jf1', 'jf2');
  const stranger = await user('jf3', { approved: true });
  assert.equal(await code(stranger('saveJourney', { other: 'jf1', decision: 'yes' })), 'functions/failed-precondition');
  assert.equal(await code(a('saveJourney', { other: 'jf2', decision: 'maybe' })), 'functions/invalid-argument');
  assert.equal(await code(a('saveJourney', { other: 'jf2' })), 'functions/invalid-argument');
  await db.doc(pair('jf1', 'jf2')).update({ status: 'closed' });
  assert.equal(await code(a('saveJourney', { other: 'jf2', decision: 'yes' })), 'functions/failed-precondition');
});

test('ending the conversation forgets both decisions, so an old yes never counts again', async () => {
  const [a, b] = await matched('jg1', 'jg2');
  await a('saveJourney', { other: 'jg2', decision: 'yes' });
  await b('saveJourney', { other: 'jg1', decision: 'no' });
  await b('unmatch', { other: 'jg1' });
  assert.deepEqual([await own('jg1', 'jg2'), await own('jg2', 'jg1')], [undefined, undefined]);
});

test('a quiet chat closes and forgets, but not when both said yes', async () => {
  const old = Timestamp.fromMillis(Date.now() - 200 * day);
  const [a] = await matched('jh1', 'jh2', { createdAt: old, lastMessageAt: old });
  await matched('ji1', 'ji2', { createdAt: old, lastMessageAt: old, agreedAt: old });
  await a('saveJourney', { other: 'jh2', decision: 'yes' });
  await tidyChats(Date.now());
  assert.equal((await match('jh1', 'jh2')).status, 'closed');
  assert.equal(await own('jh1', 'jh2'), undefined);
  assert.equal((await match('ji1', 'ji2')).status, 'active');
});

test('the export holds your own decision, and deleting the other account removes it', async () => {
  const [a, b] = await matched('jk1', 'jk2');
  await a('saveJourney', { other: 'jk2', decision: 'yes' });
  assert.deepEqual((await a('exportMyData')).journeys, [{ istikhara: false, decision: 'yes' }]);
  assert.deepEqual((await b('exportMyData')).journeys, []);
  assert.equal((await b('requestAccountDeletion')).status, 'done');
  assert.equal(await own('jk1', 'jk2'), undefined);
});
