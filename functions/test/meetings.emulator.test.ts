// Meeting times: only matched members, only the person asked answers, nothing readable from outside.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { admin, code, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;

async function matched(a: string, b: string) {
  await db.doc(`profiles/${a}`).set(profile(a, 'male'));
  await db.doc(`profiles/${b}`).set(profile(b, 'female'));
  await db.doc(`matches/${[a, b].sort().join('_')}`).set({ users: [a, b].sort(), status: 'active' });
  return [await user(a, { approved: true }), await user(b, { approved: true })];
}
const meetings = async (a: string, b: string) =>
  (await db.collection(`matches/${[a, b].sort().join('_')}/meetings`).get()).docs.map((d) => ({ id: d.id, ...d.data() } as any));

before(() => { db = admin().db; });

test('a matched member proposes a time, and only the other can accept it', async () => {
  const [a, b] = await matched('mt1', 'mt2');
  const at = Date.now() + 3 * day;
  const { id } = await a('proposeMeeting', { other: 'mt2', at, mode: 'video', notes: 'With both families' });
  const [m] = await meetings('mt1', 'mt2');
  assert.equal(m.status, 'proposed');
  assert.equal(m.proposedBy, 'mt1', 'the proposer comes from the sign-in, not the request');
  assert.equal(m.at.toMillis(), at);

  assert.equal(await code(a('respondMeeting', { other: 'mt2', meetingId: id, action: 'accept' })), 'functions/failed-precondition');
  await b('respondMeeting', { other: 'mt1', meetingId: id, action: 'accept' });
  assert.equal((await meetings('mt1', 'mt2'))[0].status, 'accepted');
  assert.equal(await code(b('respondMeeting', { other: 'mt1', meetingId: id, action: 'decline' })), 'functions/failed-precondition');
  const notes = await db.collection('accounts/mt2/notifications').where('type', '==', 'meeting').get();
  assert.equal(notes.size, 1);
});

test('suggesting another time closes the first proposal and opens one from the other side', async () => {
  const [a, b] = await matched('mt3', 'mt4');
  const { id } = await a('proposeMeeting', { other: 'mt4', at: Date.now() + 2 * day, mode: 'audio' });
  const later = Date.now() + 5 * day;
  await b('respondMeeting', { other: 'mt3', meetingId: id, action: 'reschedule', at: later, mode: 'in_person' });
  const all = await meetings('mt3', 'mt4');
  assert.equal(all.find((m) => m.id === id).status, 'rescheduled');
  const fresh = all.find((m) => m.id !== id);
  assert.equal(fresh.proposedBy, 'mt4');
  assert.equal(fresh.replaces, id);
  assert.equal(fresh.at.toMillis(), later);
  // A bad new time leaves the proposal it answers untouched.
  assert.equal(await code(a('respondMeeting', { other: 'mt4', meetingId: fresh.id, action: 'reschedule', at: 5, mode: 'video' })), 'functions/invalid-argument');
  assert.equal((await meetings('mt3', 'mt4')).find((m) => m.id === fresh.id).status, 'proposed');
});

test('the notes of a meeting are no way around the chat: no numbers or links', async () => {
  const [a, b] = await matched('mt18', 'mt19');
  const at = Date.now() + 3 * day;
  for (const notes of ['Call me on 98765 43210', 'Join https://meet.example.com/x', 'I am @sara.khan']) {
    assert.equal(await code(a('proposeMeeting', { other: 'mt19', at, mode: 'video', notes })), 'functions/invalid-argument', notes);
  }
  const { id } = await a('proposeMeeting', { other: 'mt19', at, mode: 'video', notes: 'After Asr, with my father' });
  assert.equal(await code(b('respondMeeting', { other: 'mt18', meetingId: id, action: 'reschedule', at, mode: 'video', notes: '9876543210' })),
    'functions/invalid-argument');
  assert.equal((await meetings('mt18', 'mt19'))[0].status, 'proposed');
});

test('a video call brings its Google Meet link, but not before her wali is in the chat', async () => {
  const [a, b] = await matched('mt20', 'mt21');
  const slot = { at: Date.now() + 3 * day, mode: 'video', notes: 'https://meet.google.com/abc-defg-hij' };
  await db.doc('matches/mt20_mt21').update({ waliFor: 'mt21', waliIn: false });
  assert.equal(await code(a('proposeMeeting', { other: 'mt21', ...slot })), 'functions/failed-precondition');
  // The time itself may be agreed meanwhile.
  const { id } = await a('proposeMeeting', { other: 'mt21', ...slot, notes: 'After Asr' });
  assert.equal(await code(b('respondMeeting', { other: 'mt20', meetingId: id, action: 'reschedule', ...slot })), 'functions/failed-precondition');
  await db.doc('matches/mt20_mt21').update({ waliIn: true });
  await b('respondMeeting', { other: 'mt20', meetingId: id, action: 'reschedule', ...slot });
  assert.ok((await meetings('mt20', 'mt21')).some((m) => m.notes === slot.notes && m.status === 'proposed'));
});

test('a member the team stopped cannot write in a new time either, but can still say no', async () => {
  const [a, b] = await matched('mt22', 'mt23');
  const slot = { at: Date.now() + 3 * day, mode: 'video' };
  const { id } = await a('proposeMeeting', { other: 'mt23', ...slot });
  await db.doc('accounts/mt23').set({ held: true }, { merge: true });
  assert.equal(await code(b('respondMeeting', { other: 'mt22', meetingId: id, action: 'reschedule', ...slot, notes: 'Salam' })), 'functions/permission-denied');
  await b('respondMeeting', { other: 'mt22', meetingId: id, action: 'decline' });
});

test('meetings need an active match between the two people', async () => {
  const [a] = await matched('mt5', 'mt6');
  const slot = { at: Date.now() + day, mode: 'video' };
  const stranger = await user('mt7', { approved: true });
  assert.equal(await code(stranger('proposeMeeting', { other: 'mt5', ...slot })), 'functions/failed-precondition');
  assert.equal(await code(a('proposeMeeting', { other: 'mt7', ...slot })), 'functions/failed-precondition');
  assert.equal(await code(a('proposeMeeting', { other: 'mt6', at: Date.now() - day, mode: 'video' })), 'functions/invalid-argument');
  const unapproved = await user('mt6', {});
  assert.equal(await code(unapproved('proposeMeeting', { other: 'mt5', ...slot })), 'functions/permission-denied');

  await db.doc('matches/mt5_mt6').update({ status: 'closed' });
  assert.equal(await code(a('proposeMeeting', { other: 'mt6', ...slot })), 'functions/failed-precondition');
});

test('open proposals are limited, and the proposer can withdraw one', async () => {
  const [a] = await matched('mt8', 'mt9');
  const ids: string[] = [];
  for (let i = 1; i <= 3; i++) ids.push((await a('proposeMeeting', { other: 'mt9', at: Date.now() + i * day, mode: 'video' })).id);
  assert.equal(await code(a('proposeMeeting', { other: 'mt9', at: Date.now() + 9 * day, mode: 'video' })), 'functions/resource-exhausted');
  await a('respondMeeting', { other: 'mt9', meetingId: ids[0], action: 'cancel' });
  assert.equal(await code(a('proposeMeeting', { other: 'mt9', at: Date.now() + 9 * day, mode: 'video' })), 'ok');
});
