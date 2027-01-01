// Profile visitors: a visit is recorded once, a free member learns only when,
// a Premium member learns who, and browsing privately leaves no trace.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
before(() => { db = admin().db; });

const premium = (uid: string) => db.doc(`accounts/${uid}`).set({ premiumUntil: Timestamp.fromMillis(Date.now() + 86400000) }, { merge: true });

test('a visit is recorded once, notifies once, and a free member sees when but not who', async () => {
  await db.doc('profiles/vf1').set(profile('vf1', 'female'));
  await db.doc('profiles/vm1').set(profile('vm1', 'male'));
  const her = await user('vf1', { approved: true });
  const him = await user('vm1', { approved: true });

  assert.equal((await him('recordVisit', { target: 'vf1' })).recorded, true);
  assert.equal((await him('recordVisit', { target: 'vf1' })).recorded, false, 'a refresh is the same visit');
  const visit = (await db.doc('accounts/vf1/visitors/vm1').get()).data();
  assert.equal(visit?.count, 1);
  const notes = await db.collection('accounts/vf1/notifications').where('type', '==', 'visit').get();
  assert.equal(notes.size, 1);

  const free = await her('listVisitors', { since: 0 });
  assert.equal(free.premium, false);
  assert.equal(free.total, 1);
  assert.equal(free.week, 1);
  assert.equal(free.fresh, 1);
  assert.equal(free.visitors.length, 1);
  assert.equal(free.visitors[0].profile, undefined, 'a free member never learns who');
  assert.ok(!JSON.stringify(free).includes('vm1'));
  assert.equal((await her('listVisitors', { since: Date.now() + 1000 })).fresh, 0, 'seen visits are not new');
});

test('a Premium member sees who visited', async () => {
  await db.doc('profiles/vf2').set(profile('vf2', 'female'));
  await db.doc('profiles/vm2').set(profile('vm2', 'male', { name: 'Yusuf' }));
  const her = await user('vf2', { approved: true });
  const him = await user('vm2', { approved: true });
  await him('recordVisit', { target: 'vf2' });
  await premium('vf2');
  const list = await her('listVisitors', {});
  assert.equal(list.premium, true);
  assert.equal(list.visitors[0].profile.id, 'vm2');
  assert.equal(list.visitors[0].profile.name, 'Yusuf');
  assert.equal(list.visitors[0].profile.partnerMinAge, undefined, 'preferences stay private');
});

test('browsing privately leaves no trace, and hides your own visitors', async () => {
  await db.doc('profiles/vf3').set(profile('vf3', 'female'));
  await db.doc('profiles/vm3').set(profile('vm3', 'male'));
  const her = await user('vf3', { approved: true });
  const him = await user('vm3', { approved: true });
  await him('updatePrivacy', { browsePrivately: true });
  assert.equal((await him('recordVisit', { target: 'vf3' })).recorded, false);
  assert.equal((await db.doc('accounts/vf3/visitors/vm3').get()).exists, false);
  assert.equal((await her('listVisitors', {})).total, 0);
  const own = await him('listVisitors', {});
  assert.equal(own.private, true);
  assert.equal((await db.doc('profiles/vm3').get()).data()?.browsePrivately, undefined, 'never on the public card');
});

test('blocked, same-gender and self visits are not recorded, and a block hides a past visitor', async () => {
  await db.doc('profiles/vf4').set(profile('vf4', 'female'));
  await db.doc('profiles/vf5').set(profile('vf5', 'female'));
  await db.doc('profiles/vm4').set(profile('vm4', 'male'));
  const her = await user('vf4', { approved: true });
  const other = await user('vf5', { approved: true });
  const him = await user('vm4', { approved: true });
  assert.equal((await her('recordVisit', { target: 'vf4' })).recorded, false);
  assert.equal((await other('recordVisit', { target: 'vf4' })).recorded, false);
  await him('recordVisit', { target: 'vf4' });
  assert.equal((await her('listVisitors', {})).total, 1);
  await her('blockProfile', { target: 'vm4' });
  assert.equal((await her('listVisitors', {})).total, 0);
  assert.equal((await him('recordVisit', { target: 'vf4' })).recorded, false);
});

test('deleting an account removes the visits it made', async () => {
  await db.doc('profiles/vf7').set(profile('vf7', 'female'));
  await db.doc('profiles/vm7').set(profile('vm7', 'male'));
  await user('vf7', { approved: true });
  const him = await user('vm7', { approved: true });
  await him('recordVisit', { target: 'vf7' });
  assert.equal((await db.doc('accounts/vf7/visitors/vm7').get()).exists, true);
  assert.equal((await him('requestAccountDeletion')).status, 'done');
  assert.equal((await db.doc('accounts/vf7/visitors/vm7').get()).exists, false);
});

test('made-up visits are not written down, and a blocked or hidden visitor is not listed', async () => {
  await db.doc('profiles/vf5').set(profile('vf5', 'female'));
  for (const id of ['vm5', 'vm6', 'vm7', 'vm8']) await db.doc(`profiles/${id}`).set(profile(id, 'male', { live: id !== 'vm8' }));
  const her = await user('vf5', { approved: true });
  const him = await user('vm5', { approved: true });
  for (const target of ['nobody', 'vm6']) assert.equal((await him('recordVisit', { target })).recorded, false);
  assert.equal((await db.collection('events').where('uid', '==', 'vm5').get()).size, 0, 'nothing for a profile he cannot open');

  await him('recordVisit', { target: 'vf5' });
  assert.equal((await db.collection('events').where('uid', '==', 'vm5').where('type', '==', 'profile_opened').get()).size, 1);
  for (const id of ['vm6', 'vm7', 'vm8']) await db.doc(`accounts/vf5/visitors/${id}`).set({ viewer: id, at: Timestamp.now(), count: 1 });
  await db.doc('accounts/vf5/blocks/vm6').set({ target: 'vm6' });
  await db.doc('accounts/vm7/blocks/vf5').set({ target: 'vf5' });
  await premium('vf5');
  assert.deepEqual((await her('listVisitors', {})).visitors.map((v: any) => v.profile.id), ['vm5']);
});
