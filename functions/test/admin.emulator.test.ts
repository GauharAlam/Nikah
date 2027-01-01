// The admin website's server side: who may do what, and that every action holds.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, code, followResetLink, profile, user, withPassword } from './helpers';

let db: FirebaseFirestore.Firestore;
let auth: ReturnType<typeof admin>['auth'];

before(() => ({ db, auth } = admin()));

async function member(uid: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, 'female', extra));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  return user(uid, { approved: true });
}

const reviewer = (uid = 'staffrev') => user(uid, { reviewer: true });
const adminUser = (uid = 'staffadm') => user(uid, { admin: true, reviewer: true });

test('an owner from ADMIN_EMAILS becomes an admin on first sign-in, and nobody else does', async () => {
  await auth.createUser({ uid: 'owner1', email: 'owner@nikah.test', emailVerified: true }).catch(() => undefined);
  const o = await user('owner1', {});
  assert.deepEqual(await o('adminSession'), { uid: 'owner1', email: 'owner@nikah.test', role: 'admin', promoted: true, owner: true, scholar: false });
  assert.equal((await auth.getUser('owner1')).customClaims?.admin, true);
  assert.equal((await db.doc('staff/owner1').get()).data()?.role, 'admin');

  await auth.createUser({ uid: 'fakeowner', email: 'owner2@nikah.test', emailVerified: false }).catch(() => undefined);
  const stranger = await user('fakeowner', {});
  assert.equal((await stranger('adminSession')).role, 'none');
  assert.equal((await auth.getUser('fakeowner')).customClaims?.admin, undefined);
});

test('reviewers cannot use admin tools, and members cannot use any', async () => {
  const r = await reviewer();
  const m = await member('plainm');
  for (const name of ['adminSetSuspended', 'adminDeleteMember', 'adminGrant', 'adminSetRole', 'adminListTeam',
    'adminGetConfig', 'adminUpdateLimits', 'adminAuditLog', 'adminListPurchases']) {
    assert.equal(await code(r(name, { uid: 'plainm', email: 'x@y.z', role: 'reviewer', reason: 'x' })), 'functions/permission-denied', name);
  }
  for (const name of ['adminStats', 'adminSearchMembers', 'adminListMembers', 'adminGetMember', 'adminHoldProfile', 'adminListDocuments', 'adminRiskList']) {
    assert.equal(await code(m(name, { uid: 'staffrev', query: 'sara', reason: 'x' })), 'functions/permission-denied', name);
  }
});

test('a suspension hides the member and stops sign-in, and lifting it restores them', async () => {
  await member('susp1');
  const a = await adminUser();
  await a('adminSetSuspended', { uid: 'susp1', suspended: true, reason: 'Asked for money' });
  assert.equal((await auth.getUser('susp1')).disabled, true);
  assert.equal((await auth.getUser('susp1')).customClaims?.approved, false);
  assert.equal((await db.doc('profiles/susp1').get()).data()?.live, false);
  assert.equal((await db.doc('accounts/susp1').get()).data()?.suspended, true);

  const r = await reviewer();
  assert.equal(await code(r('releaseHold', { uid: 'susp1' })), 'functions/failed-precondition', 'a release cannot undo a suspension');

  await a('adminSetSuspended', { uid: 'susp1', suspended: false, reason: 'Cleared' });
  assert.equal((await auth.getUser('susp1')).disabled, false);
  assert.equal((await auth.getUser('susp1')).customClaims?.approved, true);
  assert.equal((await db.doc('profiles/susp1').get()).data()?.live, true);
  const log = await db.collection('auditLogs').where('target', '==', 'susp1').get();
  assert.deepEqual(log.docs.map((d) => d.data().action).sort(), ['member_suspended', 'member_unsuspended']);
});

test('staff cannot act on themselves or on other staff', async () => {
  const a = await adminUser();
  assert.equal(await code(a('adminSetSuspended', { uid: 'staffadm', suspended: true, reason: 'x' })), 'functions/permission-denied');
  await reviewer('otherrev');
  assert.equal(await code(a('adminSetSuspended', { uid: 'otherrev', suspended: true, reason: 'x' })), 'functions/failed-precondition');
  assert.equal(await code(a('adminGrant', { uid: 'staffadm', credits: 5, reason: 'x' })), 'functions/permission-denied');
});

test('a reviewer can hold a profile, which takes it out of discovery', async () => {
  await member('hold1');
  const r = await reviewer();
  await r('adminHoldProfile', { uid: 'hold1', reason: 'Photos look stolen' });
  assert.equal((await db.doc('profiles/hold1').get()).data()?.held, true);
  assert.equal((await db.doc('profiles/hold1').get()).data()?.live, false);
  assert.equal((await auth.getUser('hold1')).customClaims?.approved, false);
  await r('releaseHold', { uid: 'hold1' });
  assert.equal((await db.doc('profiles/hold1').get()).data()?.live, true);
});

test('grants add credits and premium, and never take a balance below zero', async () => {
  await member('grant1');
  await db.doc('accounts/grant1').set({ purchasedCredits: 2 }, { merge: true });
  const a = await adminUser();
  await a('adminGrant', { uid: 'grant1', credits: 3, premiumDays: 30, reason: 'Refund for a failed purchase' });
  let acc = (await db.doc('accounts/grant1').get()).data()!;
  assert.equal(acc.purchasedCredits, 5);
  assert.ok((acc.premiumUntil as Timestamp).toMillis() > Date.now() + 29 * 86400000);
  const card = (await db.doc('profiles/grant1').get()).data();
  assert.equal((card?.premiumUntil as Timestamp).toMillis(), (acc.premiumUntil as Timestamp).toMillis(), 'the badge follows the grant');
  await a('adminGrant', { uid: 'grant1', credits: -50, reason: 'Correction' });
  acc = (await db.doc('accounts/grant1').get()).data()!;
  assert.equal(acc.purchasedCredits, 0);
  const ledger = await db.collection('creditLedger').where('uid', '==', 'grant1').get();
  assert.deepEqual(ledger.docs.map((d) => d.data().delta).sort((x, y) => x - y), [-5, 3]);
  assert.equal(await code(a('adminGrant', { uid: 'grant1', credits: 500, reason: 'x' })), 'functions/invalid-argument');
});

test('roles are given and taken by email, and an owner cannot be demoted', async () => {
  await auth.createUser({ uid: 'newrev', email: 'helper@nikah.test', emailVerified: true }).catch(() => undefined);
  const a = await adminUser();
  await a('adminSetRole', { email: 'Helper@Nikah.test', role: 'reviewer' });
  assert.equal((await auth.getUser('newrev')).customClaims?.reviewer, true);
  assert.ok((await a('adminListTeam')).team.some((t: any) => t.uid === 'newrev' && t.role === 'reviewer'));
  await a('adminSetRole', { email: 'helper@nikah.test', role: 'none' });
  assert.equal((await auth.getUser('newrev')).customClaims?.reviewer, undefined);
  assert.ok(!(await a('adminListTeam')).team.some((t: any) => t.uid === 'newrev'));

  assert.equal(await code(a('adminSetRole', { email: 'owner@nikah.test', role: 'none' })), 'functions/failed-precondition');
  assert.equal(await code(a('adminSetRole', { email: 'nobody@nikah.test', role: 'none' })), 'functions/not-found', 'nothing to take back');
  assert.equal(await code(a('adminSetRole', { email: 'not an email', role: 'reviewer' })), 'functions/invalid-argument');
});

const invited = async (a: (n: string, d?: unknown) => Promise<any>, email: string) =>
  (await a('adminListTeam')).invites.find((i: any) => i.email === email);

test('a role for an address nobody proved waits as an invitation', async () => {
  const a = await adminUser();
  // Someone typed this address first and chose a password. They cannot have the role.
  await auth.createUser({ uid: 'unproved', email: 'typed@nikah.test', emailVerified: false, password: 'squatter-pass-1' }).catch(() => undefined);
  assert.deepEqual(await a('adminSetRole', { email: 'typed@nikah.test', role: 'reviewer' }), { ok: true, uid: null, invited: true });
  const squatter = await withPassword('typed@nikah.test', 'squatter-pass-1');
  assert.equal((await squatter('adminSession')).role, 'none');
  assert.equal((await auth.getUser('unproved')).customClaims?.reviewer, undefined);
  assert.equal((await invited(a, 'typed@nikah.test')).role, 'reviewer', 'still waiting for its owner');
});

test('an invited person sets a password from the email, and then has the role', async () => {
  const a = await adminUser();
  await a('adminSetRole', { email: 'Fresh@Nikah.test', role: 'admin' });
  const made = await auth.getUserByEmail('fresh@nikah.test');
  assert.equal(made.emailVerified, false);
  assert.equal(made.customClaims?.admin, undefined, 'nothing until they prove it');

  await followResetLink('fresh@nikah.test', 'a-long-password');
  const fresh = await withPassword('fresh@nikah.test', 'a-long-password');
  const session = await fresh('adminSession');
  assert.equal(session.role, 'admin');
  assert.equal(session.promoted, true);
  assert.equal(session.owner, false, 'an invitation never makes an owner');
  assert.equal((await auth.getUser(made.uid)).customClaims?.admin, true);
  assert.equal(await invited(a, 'fresh@nikah.test'), undefined, 'used once');
  assert.ok((await a('adminListTeam')).team.some((t: any) => t.email === 'fresh@nikah.test' && t.role === 'admin'));
  assert.equal((await (await withPassword('fresh@nikah.test', 'a-long-password'))('adminSession')).promoted, false, 'not given twice');
});

test('an invitation runs out, and can be taken back', async () => {
  const a = await adminUser();
  await a('adminSetRole', { email: 'late@nikah.test', role: 'reviewer' });
  await db.doc(`staffInvites/${encodeURIComponent('late@nikah.test')}`).update({ expiresAt: Date.now() - 1 });
  await followResetLink('late@nikah.test', 'a-long-password');
  assert.equal((await (await withPassword('late@nikah.test', 'a-long-password'))('adminSession')).role, 'none');

  await a('adminSetRole', { email: 'changed@nikah.test', role: 'reviewer' });
  await a('adminSetRole', { email: 'changed@nikah.test', role: 'none' });
  assert.equal(await invited(a, 'changed@nikah.test'), undefined);
  assert.equal(await auth.getUserByEmail('changed@nikah.test').catch(() => null), null, 'the empty account goes too');
});

test('a password account does nothing until its email is proved, and is never staff', async () => {
  await auth.createUser({ uid: 'pwmember', email: 'pw@nikah.test', emailVerified: false, password: 'a-long-password' }).catch(() => undefined);
  await auth.setCustomUserClaims('pwmember', { approved: true });
  await db.doc('accounts/pwmember').set({ stage: 'approved' });
  const before = await withPassword('pw@nikah.test', 'a-long-password');
  assert.equal((await before('adminSession')).role, 'none');
  for (const name of ['submitProfile', 'fetchIntroductions', 'findMyAccount', 'adminStats', 'adminListTeam']) {
    assert.equal(await code(before(name)), 'functions/permission-denied', name);
  }
  await auth.updateUser('pwmember', { emailVerified: true });
  const after = await withPassword('pw@nikah.test', 'a-long-password');
  assert.equal(await code(after('findMyAccount')), 'ok', 'a member like any other');
  for (const name of ['adminStats', 'adminListTeam']) assert.equal(await code(after(name)), 'functions/permission-denied', name);
});

test('limits are checked before they are saved, and every change is logged', async () => {
  const a = await adminUser();
  assert.equal(await code(a('adminUpdateLimits', { limits: { proposalsPerDay: 0 } })), 'functions/invalid-argument');
  assert.equal(await code(a('adminUpdateLimits', { limits: { madeUp: 3 } })), 'functions/invalid-argument');
  await a('adminUpdateLimits', { limits: { reportHoldThreshold: 4 } });
  const config = await a('adminGetConfig');
  assert.equal(config.limits.reportHoldThreshold, 4);
  assert.equal(config.overrides.reportHoldThreshold, 4);
  const log = await a('adminAuditLog');
  assert.ok(log.entries.some((e: any) => e.action === 'limits_changed'));
  await a('adminUpdateLimits', { limits: { reportHoldThreshold: 3 } });
});

test('search finds a member by email, phone, id or name', async () => {
  await auth.createUser({ uid: 'findme', email: 'findme@nikah.test', phoneNumber: '+919812345678' }).catch(() => undefined);
  await db.doc('profiles/findme').set(profile('findme', 'female', { name: 'Zainab Qureshi' }));
  const r = await reviewer();
  for (const query of ['findme@nikah.test', '98123 45678', 'zainab', 'Zainab Q']) {
    const { members } = await r('adminSearchMembers', { query });
    assert.ok(members.some((m: any) => m.uid === 'findme'), query);
  }
  assert.equal(await code(r('adminSearchMembers', { query: 'x' })), 'functions/invalid-argument');
});

test('all members, newest first, a page at a time, for staff only', async () => {
  for (let i = 0; i < 3; i++) {
    await auth.createUser({ uid: `pg-${i}`, email: `pg${i}@nikah.test` }).catch(() => undefined);
    await new Promise((r) => setTimeout(r, 1100)); // creation times have one-second steps
  }
  await db.doc('profiles/pg-2').set(profile('pg-2', 'female', { name: 'Newest Member' }));
  const r = await reviewer();
  const first = await r('adminListMembers', { page: 1, pageSize: 25, fresh: true });
  const ids = first.members.map((m: { uid: string }) => m.uid);
  assert.ok(ids.indexOf('pg-2') < ids.indexOf('pg-1') && ids.indexOf('pg-1') < ids.indexOf('pg-0'), 'newest first');
  assert.equal(first.members.find((m: { uid: string }) => m.uid === 'pg-2').name, 'Newest Member');
  assert.equal(first.page, 1);
  assert.ok(first.members.length <= 25);
  assert.equal(first.pages, Math.max(1, Math.ceil(first.total / 25)));
  assert.ok(first.total >= 3);
  await db.doc('drafts/pg-1').set({ fullName: 'Draft Only Name' });
  const again = await r('adminListMembers', { page: 1, pageSize: 25 });
  assert.equal(again.members.find((m: { uid: string }) => m.uid === 'pg-1').name, 'Draft Only Name', 'a name typed before a profile shows too');
  const beyond = await r('adminListMembers', { page: 9999, pageSize: 25 });
  assert.equal(beyond.page, beyond.pages, 'a page past the end shows the last page');

  const m = await member('pg-member');
  assert.equal(await code(m('adminListMembers', { page: 1 })), 'functions/permission-denied');
});

test('a member file hides who reported them, and holds no messages', async () => {
  await member('file1');
  await db.doc('reports/rep9_file1').set({ reporter: 'rep9', target: 'file1', reason: 'Fake profile', details: 'x', status: 'open', createdAt: Timestamp.now() });
  await db.doc('matches/file1_zz').set({ users: ['file1', 'zz'], status: 'active', lastMessage: 'secret words' });
  const r = await reviewer();
  const file = await r('adminGetMember', { uid: 'file1' });
  const text = JSON.stringify(file);
  assert.ok(!text.includes('rep9'), 'the reporter stays hidden');
  assert.ok(!text.includes('secret words'), 'no message text');
  assert.equal(file.activity.activeMatches, 1);
  assert.equal(file.reports.length, 1);
  assert.equal(file.risk.signals.openReports, 1);
  assert.equal(await code(r('adminGetMember', { uid: 'nosuchmember' })), 'functions/not-found');
});

test('the risk list ranks reported members first, and leaves out the reviewer', async () => {
  await member('risky1');
  for (const by of ['ra', 'rb', 'rc']) {
    await db.doc(`reports/${by}_risky1`).set({ reporter: by, target: 'risky1', reason: 'Asked for money', status: 'open', createdAt: Timestamp.now() });
  }
  await db.doc('reports/rd_staffrev').set({ reporter: 'rd', target: 'staffrev', reason: 'Fake profile', status: 'open', createdAt: Timestamp.now() });
  const r = await reviewer();
  const { members } = await r('adminRiskList');
  const row = members.find((m: any) => m.uid === 'risky1');
  assert.ok(row, 'the reported member is listed');
  assert.ok(row.reasons.includes('3 open reports'));
  assert.ok(!members.some((m: any) => m.uid === 'staffrev'));
});

test('documents from every member wait in one list, never the reviewer\'s own', async () => {
  await member('docm');
  await db.doc('accounts/docm/documents/name-proof').set({ status: 'pending', paths: ['a'], submittedAt: Timestamp.now() });
  await db.doc('accounts/staffrev/documents/name-proof').set({ status: 'pending', paths: ['a'] });
  const r = await reviewer();
  const { documents } = await r('adminListDocuments');
  assert.ok(documents.some((d: any) => d.uid === 'docm' && d.type === 'name-proof'));
  assert.ok(!documents.some((d: any) => d.uid === 'staffrev'));
});

test('the dashboard counts what needs attention', async () => {
  const r = await reviewer();
  const s = await r('adminStats');
  for (const key of ['users', 'live', 'held', 'queue', 'reports', 'documents', 'activeMatches', 'suspended']) {
    assert.equal(typeof s[key], 'number', key);
  }
  assert.ok(s.reports >= 3);
});

test('an admin deletion needs the id typed out, then removes everything', async () => {
  await member('gone1');
  const a = await adminUser();
  assert.equal(await code(a('adminDeleteMember', { uid: 'gone1', confirm: 'wrong', reason: 'Fraud' })), 'functions/invalid-argument');
  const res = await a('adminDeleteMember', { uid: 'gone1', confirm: 'gone1', reason: 'Fraud' });
  assert.equal(res.status, 'done');
  assert.equal((await db.doc('profiles/gone1').get()).exists, false);
  assert.equal(await auth.getUser('gone1').then(() => 'still there', () => 'gone'), 'gone');
  assert.equal((await db.doc('deletionRequests/gone1').get()).data()?.requestedBy, 'admin');
});

test('report ids never name the reporter, and still resolve the report', async () => {
  await member('anon1');
  await db.doc('reports/whistle_anon1').set({ reporter: 'whistle', target: 'anon1', reason: 'Fake profile', status: 'open', createdAt: Timestamp.now() });
  const r = await reviewer('anonrev');
  const { reports } = await r('listReports');
  const mine = reports.filter((x: any) => x.target === 'anon1');
  assert.equal(mine.length, 1);
  assert.ok(!JSON.stringify(mine).includes('whistle'), 'the reporter id must not appear');
  assert.match(mine[0].id, /^anon1\.[0-9a-f]{16}$/);
  // The same id is shown in the member file, and both stay stable.
  assert.equal((await r('adminGetMember', { uid: 'anon1' })).reports[0].id, mine[0].id);
  await r('resolveReport', { id: mine[0].id, decision: 'dismiss' });
  assert.equal((await db.doc('reports/whistle_anon1').get()).data()?.status, 'dismissed');
  assert.equal(await code(r('resolveReport', { id: 'anon1.0000000000000000', decision: 'dismiss' })), 'functions/not-found');
});

test('two staff opening reports at once see the same report id', async () => {
  await member('race1');
  await db.doc('reports/racer_race1').set({ reporter: 'racer', target: 'race1', reason: 'Fake profile', status: 'open', createdAt: Timestamp.now() });
  const [a, b] = await Promise.all([reviewer('racerev1'), reviewer('racerev2')]);
  const [x, y] = await Promise.all([a('listReports'), b('listReports')]);
  const idA = x.reports.find((r: any) => r.target === 'race1').id;
  const idB = y.reports.find((r: any) => r.target === 'race1').id;
  assert.equal(idA, idB);
  await a('resolveReport', { id: idA, decision: 'dismiss' });
  assert.equal((await db.doc('reports/racer_race1').get()).data()?.status, 'dismissed');
});
