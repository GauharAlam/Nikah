// Chat with the team: the member writes, an admin answers, and nobody else reads it.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { admin, code, user } from './helpers';

let db: FirebaseFirestore.Firestore;
before(() => ({ db } = admin()));

test('a member writes to the team, an admin answers, and the member never learns who', async () => {
  // No approved profile: people need help before that too.
  const member = await user('su1', {});
  const team = await user('suadmin', { admin: true, reviewer: true });
  await db.doc('drafts/su1').set({ fullName: 'Sara Khan' });

  assert.equal(await code(member('supportSend', { text: '   ' })), 'functions/invalid-argument');
  assert.equal(await code(member('supportSend', { text: 'x'.repeat(2001) })), 'functions/invalid-argument');
  await member('supportSend', { text: 'My photo is not uploading.' });
  const first = (await db.doc('support/su1').get()).data()!;
  await member('supportSend', { text: 'It stops at half.' });
  const thread = (await db.doc('support/su1').get()).data()!;
  assert.deepEqual([thread.waiting, thread.lastFrom, thread.lastText, thread.unreadMember], [true, 'member', 'It stops at half.', 0]);
  assert.ok(thread.waitingSince.isEqual(first.waitingSince), 'the wait is counted from the first message');

  const list = await team('adminSupportList');
  assert.deepEqual(list.items.filter((i: any) => i.uid === 'su1').map((i: any) => [i.name, i.waiting]), [['Sara Khan', true]]);
  assert.ok((await team('adminStats')).support >= 1);
  const open = await team('adminSupportThread', { uid: 'su1' });
  assert.deepEqual(open.messages.map((m: any) => [m.from, m.text]), [['member', 'My photo is not uploading.'], ['member', 'It stops at half.']]);

  await team('adminSupportReply', { uid: 'su1', text: 'Please try again on Wi-Fi.' });
  const after = (await db.doc('support/su1').get()).data()!;
  assert.deepEqual([after.waiting, after.lastFrom, after.unreadMember, after.waitingSince], [false, 'team', 1, undefined]);
  const messages = await db.collection('support/su1/messages').get();
  assert.equal(JSON.stringify([after, messages.docs.map((d) => d.data())]).includes('suadmin'), false, 'no staff id where the member can read');
  const note = (await db.collection('accounts/su1/notifications').where('type', '==', 'support').get()).docs[0].data();
  assert.equal(note.deepLink, '/support');
  const log = await db.collection('auditLogs').where('action', '==', 'support_reply').where('target', '==', 'su1').get();
  assert.equal(log.docs[0].data().actor, 'suadmin');

  // "Thank you" needs no answer.
  await member('supportSend', { text: 'Thank you!' });
  await team('adminSupportDone', { uid: 'su1' });
  assert.equal((await db.doc('support/su1').get()).data()?.waiting, false);
});

test('only admins read the conversations, and deleting the account deletes it', async () => {
  const member = await user('su2', { approved: true });
  const reviewer = await user('surev', { reviewer: true });
  const team = await user('suadmin2', { admin: true, reviewer: true });
  await member('supportSend', { text: 'Please help me.' });
  for (const [name, data] of [
    ['adminSupportList', {}], ['adminSupportThread', { uid: 'su2' }], ['adminSupportReply', { uid: 'su2', text: 'Hi' }], ['adminSupportDone', { uid: 'su2' }],
  ] as const) {
    assert.equal(await code(reviewer(name, data)), 'functions/permission-denied', name);
    assert.equal(await code(member(name, data)), 'functions/permission-denied', name);
  }
  assert.equal(await code(team('adminSupportReply', { uid: 'nobody', text: 'Hello' })), 'functions/not-found', 'the team answers, it does not start');

  assert.deepEqual((await member('exportMyData')).chatWithTheTeam.map((m: any) => m.text), ['Please help me.']);
  await team('adminDeleteMember', { uid: 'su2', confirm: 'su2', reason: 'Asked to leave' });
  assert.equal((await db.doc('support/su2').get()).exists, false);
  assert.equal((await db.collection('support/su2/messages').get()).size, 0);
});
