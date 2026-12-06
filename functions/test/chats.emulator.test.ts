// The chat limit: a few serious conversations at a time, never a dating app.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { tidyChats } from '../src/chats';
import { admin, code, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;
const pairId = (a: string, b: string) => [a, b].sort().join('_');

before(() => { db = admin().db; });
after(async () => { await db.doc('config/app').delete(); });

async function chatLimit(n: number) {
  await db.doc('config/app').set({ limits: { activeChatLimit: n } });
}

async function member(uid: string, gender: string) {
  await db.doc(`profiles/${uid}`).set(profile(uid, gender));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved', phone: '+91' + uid });
  return user(uid, { approved: true });
}

async function match(a: string, b: string, extra: object = {}) {
  await db.doc(`matches/${pairId(a, b)}`).set({
    users: [a, b].sort(), status: 'active', createdAt: Timestamp.now(), unread: {}, readAt: {}, ...extra,
  });
}

const status = async (a: string, b: string) => (await db.doc(`matches/${pairId(a, b)}`).get()).data()?.status;
const notes = async (uid: string) =>
  (await db.collection(`accounts/${uid}/notifications`).where('type', '==', 'match').get()).docs.map((d) => d.data());

test('a full set of conversations must make room before proposing or accepting', async () => {
  await chatLimit(2);
  const ca = await member('ca', 'male');
  const cd = await member('cd', 'female');
  await member('cb', 'female');
  await member('cc', 'female');
  await match('ca', 'cb');
  await match('ca', 'cc');

  assert.equal(await code(ca('sendProposal', { to: 'cd' })), 'functions/failed-precondition');
  assert.equal((await db.doc('proposals/ca_cd').get()).exists, false, 'nothing sent, nothing counted');

  await cd('sendProposal', { to: 'ca' });
  assert.equal(await code(ca('respondProposal', { from: 'cd', accept: true })), 'functions/failed-precondition');
  assert.equal((await db.doc('proposals/cd_ca').get()).data()?.status, 'pending', 'still theirs to answer later');

  // A closed chat does not count.
  await db.doc(`matches/${pairId('ca', 'cc')}`).update({ status: 'closed' });
  await ca('respondProposal', { from: 'cd', accept: true });
  assert.equal(await status('ca', 'cd'), 'active');
});

test('a proposer who filled up meanwhile gets a waiting match that opens when they make room', async () => {
  await chatLimit(1);
  const ma = await member('ma', 'male');
  const mb = await member('mb', 'female');
  await member('mc', 'female');
  await ma('sendProposal', { to: 'mb' });
  await match('ma', 'mc');

  await mb('respondProposal', { from: 'ma', accept: true });
  const waiting = (await db.doc(`matches/${pairId('ma', 'mb')}`).get()).data();
  assert.equal(waiting?.status, 'waiting');
  assert.equal(waiting?.waitingFor, 'ma');
  assert.ok(waiting?.waitUntil.toMillis() > Date.now() + 6 * day, 'a week to make room');
  assert.ok((await notes('ma')).some((n) => n.title === 'Your proposal was accepted'));
  assert.ok((await notes('mb')).some((n) => n.body === 'The chat opens once they make room. We will tell you.'));
  // It keeps mb's place, so mb is full too.
  await member('md', 'male');
  assert.equal(await code(mb('sendProposal', { to: 'md' })), 'functions/failed-precondition');

  await ma('unmatch', { other: 'mc' });
  assert.equal(await status('ma', 'mc'), 'closed');
  assert.equal(await status('ma', 'mb'), 'active', 'the waiting chat opens');
  const ended = (await notes('mc')).find((n) => n.title === 'A conversation has ended');
  assert.ok(ended, 'mc is told kindly');
  assert.ok(!JSON.stringify(ended).includes('mb'), 'never who took the place');
  assert.ok((await notes('mb')).some((n) => n.body === 'Interest is mutual. Chat is now open.'));
});

test('quiet chats close, unless numbers were shared; a match that waited too long lapses', async () => {
  await chatLimit(1);
  const old = Timestamp.fromMillis(Date.now() - 40 * day);
  await match('q1', 'q2', { lastMessageAt: old, createdAt: old });
  await match('q3', 'q4', { lastMessageAt: old, createdAt: old });
  await db.doc(`contactShares/${pairId('q3', 'q4')}`).set({ users: ['q3', 'q4'] });
  await match('q5', 'q6', { lastMessageAt: Timestamp.fromMillis(Date.now() - day), createdAt: old });
  await match('q7', 'q8', { createdAt: Timestamp.fromMillis(Date.now() - 2 * day) });
  await match('q9', 'q10', { status: 'waiting', waitingFor: 'q9', waitUntil: Timestamp.fromMillis(Date.now() - day) });
  // q11 waits for q12, whose only chat has gone quiet.
  await match('q11', 'q12', { status: 'waiting', waitingFor: 'q12', waitUntil: Timestamp.fromMillis(Date.now() + 3 * day) });
  await match('q12', 'q13', { createdAt: old });

  await tidyChats(Date.now());

  assert.equal(await status('q1', 'q2'), 'closed');
  assert.equal((await db.doc(`matches/${pairId('q1', 'q2')}`).get()).data()?.closedReason, 'idle');
  assert.ok((await notes('q1')).some((n) => n.title === 'A quiet conversation was closed'));
  assert.equal(await status('q3', 'q4'), 'active', 'they moved to the phone');
  assert.equal(await status('q5', 'q6'), 'active', 'talking recently');
  assert.equal(await status('q7', 'q8'), 'active', 'new, not quiet');
  assert.equal(await status('q9', 'q10'), 'lapsed');
  assert.ok((await notes('q10')).some((n) => n.title === 'A match could not start'));
  assert.equal(await status('q12', 'q13'), 'closed');
  assert.equal(await status('q11', 'q12'), 'active', 'the freed place goes to the waiting match');
});
