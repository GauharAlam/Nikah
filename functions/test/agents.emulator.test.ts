// Agents: added by the team, bringing people who say yes themselves, and what each side sees.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { giveAgentPoints, tidyAgentReferrals } from '../src/agents';
import { admin, code, user } from './helpers';

let db: FirebaseFirestore.Firestore;
let auth: ReturnType<typeof admin>['auth'];
const day = 86400000;
const phone = (n: number) => `+9197001${String(n).padStart(5, '0')}`;
const boss = () => user('agentboss', { admin: true, reviewer: true });
const khala = { name: 'Salma Khala', city: 'Delhi', gender: 'female', note: 'Known to the imam' };
const person = (n: number, extra: object = {}) =>
  ({ name: 'Ayesha Khan', gender: 'female', age: 24, city: 'Lucknow', state: 'Uttar Pradesh', phone: phone(n), graduate: true, agreed: true, ...extra });
const account = async (uid: string) => (await db.doc(`accounts/${uid}`).get()).data();
const notes = async (uid: string) => (await db.collection(`accounts/${uid}/notifications`).get()).docs.map((d) => d.data());

/** An agent who is added and has signed in. */
async function agent(uid: string, n: number) {
  await (await boss())('adminAgentSave', { ...khala, phone: phone(n) });
  const u = await user(uid, {}, phone(n));
  assert.equal((await u('expertJoin')).agent, true);
  return u;
}

before(() => { ({ db, auth } = admin()); });
after(async () => { await db.doc('config/app').delete(); });

test('the team adds an agent by number, and their page opens when that number signs in', async () => {
  const b = await boss();
  assert.deepEqual(await b('adminAgentSave', { ...khala, phone: phone(1) }), { uid: null, invited: true });
  // Another number, or a sign-in without one, gets nothing.
  assert.equal((await (await user('ag_other', {}, phone(2)))('expertJoin')).agent, false);
  assert.equal((await (await user('ag_google', {}))('expertJoin')).agent, false);
  const u = await user('ag1', {}, phone(1));
  assert.equal(await code(u('agentHome')), 'functions/permission-denied');
  assert.deepEqual(await u('expertJoin'), { expert: false, team: 'none', agent: true, addedBy: null });
  assert.equal((await auth.getUser('ag1')).customClaims?.agent, true);
  assert.equal((await account('ag1'))?.agent, true);
  const home = await u('agentHome');
  assert.equal(home.me.name, 'Salma Khala');
  assert.ok(!JSON.stringify(home).includes('imam'), 'the note of the team is never sent');
  assert.ok(!JSON.stringify(await u('exportMyData')).includes('imam'));
  assert.equal((await db.doc(`agentInvites/${phone(1)}`).get()).exists, false);

  // Switched off, every call stops at once, though the sign-in still says agent.
  await b('adminAgentSave', { ...khala, phone: phone(1), active: false });
  assert.equal(await code(u('agentHome')), 'functions/permission-denied');
  assert.equal(await code(u('agentAdd', person(50))), 'functions/permission-denied');
  assert.equal((await u('expertJoin')).agent, false);
  assert.equal((await account('ag1'))?.agent, false);
  await b('adminAgentSave', { ...khala, phone: phone(1) });
  assert.equal((await u('agentHome')).me.city, 'Delhi');
});

test('one number is one thing, and only admins manage agents', async () => {
  const b = await boss();
  await user('ag_member', {}, phone(3));
  await db.doc('drafts/ag_member').set({ quickStart: true });
  assert.equal(await code(b('adminAgentSave', { ...khala, phone: phone(3) })), 'functions/failed-precondition');
  await user('ag_staff', { reviewer: true }, phone(4));
  assert.equal(await code(b('adminAgentSave', { ...khala, phone: phone(4) })), 'functions/failed-precondition');
  // Invited first, and then they made a profile: they stay a member.
  await b('adminAgentSave', { ...khala, phone: phone(5) });
  const late = await user('ag_late', {}, phone(5));
  await db.doc('drafts/ag_late').set({ quickStart: true });
  assert.equal((await late('expertJoin')).agent, false);
  const rev = await user('ag_rev', { reviewer: true });
  for (const [name, data] of [['adminAgents', {}], ['adminAgentSave', { ...khala, phone: phone(6) }], ['adminAgentPeople', { uid: 'ag1' }], ['adminAgentDelete', { uid: 'ag1' }]] as const) {
    assert.equal(await code(rev(name, data)), 'functions/permission-denied', name);
  }
});

test('someone an agent added says yes from their own phone, and decides what the agent sees', async () => {
  const a = await agent('ag2', 10);
  const { id } = await a('agentAdd', person(11));
  // Nothing is made for them, and their number is not kept.
  const stored = (await db.doc(`agentReferrals/${id}`).get()).data();
  assert.ok(!JSON.stringify(stored).includes(phone(11).slice(3)));
  assert.equal((await a('agentHome')).people[0].step, 'waiting');
  assert.equal(await code(a('agentAdd', person(11))), 'functions/already-exists');
  assert.equal(await code(a('agentAdd', person(10))), 'functions/invalid-argument', 'their own number');

  const wrong = await user('ap_wrong', {}, phone(12));
  assert.equal((await wrong('expertJoin')).addedBy, null);
  assert.equal(await code(wrong('answerAgentOffer', { agree: true })), 'functions/not-found');

  const p = await user('ap1', {}, phone(11));
  assert.deepEqual((await p('expertJoin')).addedBy, { agent: 'Salma Khala', name: 'Ayesha Khan', gender: 'female', city: 'Lucknow', state: 'Uttar Pradesh' });
  await p('answerAgentOffer', { agree: true, counts: true });
  assert.equal((await p('expertJoin')).addedBy, null, 'asked once');
  assert.deepEqual((await account('ap1'))?.agentLink, { name: 'Salma Khala', share: 'counts' });
  assert.equal((await db.doc('accounts/ap1/consents/agent_added').get()).data()?.revokedAt, null);
  assert.equal((await notes('ag2')).filter((n) => n.type === 'agent').length, 1);

  await db.doc('accounts/ap1').set({ stage: 'approved' }, { merge: true });
  await db.doc('proposals/ap1_x').set({ from: 'ap1', to: 'x', status: 'declined' });
  await db.doc('proposals/y_ap1').set({ from: 'y', to: 'ap1', status: 'pending' });
  await db.doc('matches/ap1_z').set({ users: ['ap1', 'z'], status: 'active' });
  const home = await a('agentHome');
  assert.equal(home.people[0].step, 'live');
  assert.ok(!JSON.stringify(home).includes('ap1'), 'an agent never gets the id of a member');
  assert.deepEqual(await a('agentPerson', { id }), { counts: { sent: 1, received: 1, matches: 1 } });

  await p('setAgentShare', { share: 'status' });
  assert.deepEqual(await a('agentPerson', { id }), { counts: null });
  await p('setAgentShare', { share: 'none' });
  const hidden = (await a('agentHome')).people[0];
  assert.deepEqual(hidden, { id, name: 'Ayesha Khan', city: 'Lucknow', step: 'private' });
  assert.notEqual((await db.doc('accounts/ap1/consents/agent_added').get()).data()?.revokedAt, null);
  assert.equal(await code(p('setAgentShare', { share: 'all' })), 'functions/invalid-argument');
  assert.equal(await code(wrong('setAgentShare', { share: 'none' })), 'functions/not-found');

  // The team can open each of them.
  const b = await boss();
  assert.deepEqual((await b('adminAgentPeople', { uid: 'ag2' })).people.map((x: { uid: string; step: string }) => [x.uid, x.step]), [['ap1', 'live']]);
  const row = (await b('adminAgents')).agents.find((x: { uid: string }) => x.uid === 'ag2');
  assert.deepEqual([row.waiting, row.joined, row.refused, row.points], [0, 1, 0, 0]);
});

test('a no deletes what was written, and the agent is not told who', async () => {
  const a = await agent('ag3', 20);
  const { id } = await a('agentAdd', person(21));
  const p = await user('ap2', {}, phone(21));
  await p('answerAgentOffer', { agree: false });
  const left = (await db.doc(`agentReferrals/${id}`).get()).data()!;
  assert.deepEqual(Object.keys(left).sort(), ['agent', 'createdAt', 'expiresAt', 'status']);
  const home = await a('agentHome');
  assert.deepEqual([home.people.length, home.refused], [0, 1]);
  assert.equal((await account('ap2'))?.agentLink, undefined);
  assert.equal((await notes('ag3')).length, 0);
  // Not asked again, by this agent or another. Both hear the same words.
  const other = await agent('ag4', 22);
  const words = await Promise.all([a, other].map((x) => x('agentAdd', person(21)).then(() => 'ok', (e: Error) => e.message)));
  assert.equal(words[0], words[1]);
  assert.match(words[0], /cannot be added now/);
});

test('a number that already has an account is taken without a word, and never asked', async () => {
  const a = await agent('ag5', 30);
  await user('ap_old', {}, phone(31));
  await db.doc('drafts/ap_old').set({ quickStart: true });
  assert.ok((await a('agentAdd', person(31))).id);
});

test('only so many may wait, a wrong one can be taken out, and nobody touches the list of another', async () => {
  await db.doc('config/app').set({ limits: { agentWaitingMax: 2 } }, { merge: true });
  const a = await agent('ag6', 40);
  const other = await agent('ag7', 41);
  const { id } = await a('agentAdd', person(42));
  await a('agentAdd', person(43));
  assert.equal(await code(a('agentAdd', person(44))), 'functions/resource-exhausted');
  assert.equal(await code(other('agentAdd', person(42))), 'functions/failed-precondition');
  assert.equal(await code(other('agentRemove', { id })), 'functions/not-found');
  assert.equal(await code(other('agentPerson', { id })), 'functions/not-found');
  await a('agentRemove', { id });
  await a('agentAdd', person(44));
  // Two at the same moment cannot pass the limit.
  const both = await Promise.all([45, 46].map((n) => code(other('agentAdd', person(n)))));
  assert.deepEqual(both, ['ok', 'ok']);
  const more = await Promise.all([47, 48].map((n) => code(other('agentAdd', person(n)))));
  assert.deepEqual(more, ['functions/resource-exhausted', 'functions/resource-exhausted']);
});

test('after two weeks without a yes it is gone, and somebody else may add them', async () => {
  const a = await agent('ag8', 60);
  const { id } = await a('agentAdd', person(61));
  const ref = db.doc(`agentReferrals/${id}`);
  await ref.update({ expiresAt: Timestamp.fromMillis(Date.now() - 1000) });
  const p = await user('ap3', {}, phone(61));
  assert.equal((await p('expertJoin')).addedBy, null);
  assert.equal((await a('agentHome')).people.length, 0);
  await tidyAgentReferrals(new Date());
  assert.equal((await ref.get()).exists, false);
  await (await agent('ag9', 62))('agentAdd', person(61));
});

test('points come once, after a week live and a check by the team', async () => {
  const a = await agent('ag10', 70);
  await a('agentAdd', person(71));
  await (await user('ap4', {}, phone(71)))('answerAgentOffer', { agree: true });
  const points = async () => (await a('agentHome')).me.points;
  await db.doc('accounts/ap4').set({ stage: 'approved', approvedAt: Timestamp.now(), reviewPending: true }, { merge: true });
  await giveAgentPoints(new Date(Date.now() + 8 * day));
  assert.equal(await points(), 0, 'the team has not checked it');
  await db.doc('accounts/ap4').update({ reviewPending: false });
  await giveAgentPoints(new Date());
  assert.equal(await points(), 0, 'not a week yet');
  await giveAgentPoints(new Date(Date.now() + 8 * day));
  await giveAgentPoints(new Date(Date.now() + 9 * day));
  assert.equal(await points(), 50);
  assert.equal((await notes('ag10')).filter((n) => n.title === 'You earned points').length, 1);
});

test('deleting: a person leaves nothing with the agent, an agent leaves nothing with the people', async () => {
  const a = await agent('ag11', 80);
  for (const n of [81, 82]) await a('agentAdd', person(n));
  const p = await user('ap5', {}, phone(81));
  const q = await user('ap6', {}, phone(82));
  await p('answerAgentOffer', { agree: true });
  await q('answerAgentOffer', { agree: true });
  assert.equal((await p('requestAccountDeletion')).status, 'done');
  assert.equal((await a('agentHome')).people.length, 1);

  const b = await boss();
  assert.equal(await code(b('adminAgentDelete', { uid: 'ag11' })), 'functions/failed-precondition');
  await b('adminAgentSave', { ...khala, phone: phone(80), active: false });
  await b('adminAgentDelete', { uid: 'ag11' });
  assert.equal((await db.collection('agentReferrals').where('agent', '==', 'ag11').get()).size, 0);
  assert.equal((await account('ap6'))?.agentLink, undefined);
  assert.equal((await db.doc('agents/ag11').get()).exists, false);
});
