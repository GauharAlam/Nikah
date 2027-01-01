// The Team page of the app: who is told that something waits, what the list
// shows to whom, and how someone added by email gets their role in the app.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { getAuth } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, code, profile, user, validDraft } from './helpers';

let db: FirebaseFirestore.Firestore;
type Call = Awaited<ReturnType<typeof user>>;
let boss: Call;
let helper: Call;

before(async () => {
  ({ db } = admin());
  await db.doc('config/app').set({ limits: { minPhotos: 0 } });
  await db.doc('staff/tmboss').set({ email: 'tmboss@nikah.test', role: 'admin' });
  await db.doc('staff/tmhelper').set({ email: 'tmhelper@nikah.test', role: 'reviewer' });
  await db.doc('staff/tmgone').set({ email: 'tmgone@nikah.test', role: 'none' });
  boss = await user('tmboss', { admin: true, reviewer: true });
  helper = await user('tmhelper', { reviewer: true });
});

/** What [uid] was told about [type] of work, newest last. */
async function told(uid: string, type: string, link: string) {
  const snap = await db.collection(`accounts/${uid}/notifications`).where('type', '==', type).where('deepLink', '==', link).get();
  return snap.docs.map((d) => d.data().title as string);
}

async function live(uid: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, 'male', extra));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved' });
  return user(uid, { approved: true });
}

async function sendProfile(uid: string, draft: object = {}) {
  await db.doc(`drafts/${uid}`).set(validDraft({ photos: [], fullName: `Member ${uid}`, email: 'private@example.com', ...draft }));
  await db.doc(`accounts/${uid}/documents/name-proof`).set({ status: 'pending', paths: [`verification/${uid}/name-proof/a.jpg`], submittedAt: Timestamp.now() });
  await db.doc(`accounts/${uid}/documents/live-photo`).set({
    status: 'pending', paths: [`verification/${uid}/live-photo/b.jpg`], submittedAt: Timestamp.now(),
    capture: { at: Date.now(), lat: 23.25, lng: 77.41, accuracy: 20, place: 'Bhopal', mocked: false },
  });
  const u = await user(uid, {});
  await u('submitProfile');
  return u;
}

test('a report tells everyone with a role, never the reported person, and its link never names who reported', async () => {
  const reporter = await live('tmrep');
  await live('tmbad', { name: 'Imran', location: 'Delhi' });
  await reporter('reportProfile', { target: 'tmbad', reason: 'Asked for money', details: 'He wanted 20,000.', context: 'conversation' });
  await reporter('reportProfile', { target: 'tmbad', reason: 'Asked for money' });

  const row = (await helper('teamInbox')).reports.find((r: any) => r.uid === 'tmbad');
  assert.deepEqual([row.name, row.city, row.high, row.context, row.details, row.live, row.reports], ['Imran', 'Delhi', true, 'conversation', 'He wanted 20,000.', true, 1]);
  assert.equal(JSON.stringify(row).includes('tmrep'), false, 'who reported stays out');
  const link = `/team/report/${row.id}`;
  for (const uid of ['tmboss', 'tmhelper']) assert.deepEqual(await told(uid, 'team_report', link), ['New report, high priority'], uid);
  assert.equal((await db.collection('accounts/tmgone/notifications').get()).size, 0, 'a removed role hears nothing');

  await helper('adminHoldProfile', { uid: 'tmbad', reason: 'Looking into a report' });
  const inbox = await helper('teamInbox');
  assert.ok(inbox.held.some((h: any) => h.uid === 'tmbad'));
  assert.equal(inbox.reportsToHide, 3, 'after this many a profile hides by itself');
  await helper('resolveReport', { id: row.id, decision: 'uphold' });
  assert.equal((await helper('teamInbox')).reports.some((r: any) => r.uid === 'tmbad'), false);
  await helper('releaseHold', { uid: 'tmbad' });
});

test('someone on the team never sees a report about themselves, and is not told of it', async () => {
  const reporter = await live('tmrep2');
  await db.doc('profiles/tmhelper').set(profile('tmhelper', 'male'));
  await db.doc('accounts/tmhelper').set({ stage: 'approved' }, { merge: true });
  await reporter('reportProfile', { target: 'tmhelper', reason: 'Fake profile' });
  assert.equal((await helper('teamInbox')).reports.some((r: any) => r.uid === 'tmhelper'), false);
  const row = (await boss('teamInbox')).reports.find((r: any) => r.uid === 'tmhelper');
  assert.deepEqual(await told('tmboss', 'team_report', `/team/report/${row.id}`), ['New report']);
  assert.deepEqual(await told('tmhelper', 'team_report', `/team/report/${row.id}`), []);
  assert.equal(await code(helper('teamProfile', { uid: 'tmhelper' })), 'functions/permission-denied');
});

test('a new profile waits with its warnings and files, and the page never carries an email or number', async () => {
  await sendProfile('tmnew', { aboutMe: 'Simple family. Call me on 98765 43210.', dateOfBirth: Date.UTC(2006, 6, 1) });
  assert.deepEqual(await told('tmhelper', 'team_profile', '/team/profile/tmnew'), ['Profile held for your check']);
  const row = (await helper('teamInbox')).profiles.find((p: any) => p.uid === 'tmnew');
  assert.deepEqual([row.kind, row.live, row.holdReasons, row.files.sort()], ['new', false, ['A phone number in their text'], ['live-photo', 'name-proof']]);

  const page = await helper('teamProfile', { uid: 'tmnew' });
  assert.equal(page.waiting.version, 1);
  assert.deepEqual(page.checks, ['A phone number in their text', 'Very young. Look at the date of birth on the ID.']);
  assert.equal(page.facts.aboutMe, 'Simple family. Call me on 98765 43210.');
  assert.equal(JSON.stringify(page).includes('private@example.com'), false);
  const photo = page.documents.find((d: any) => d.type === 'live-photo');
  assert.deepEqual([photo.waiting, photo.capture.place, photo.upload], [true, 'Bhopal', 'b.jpg']);

  await helper('reviewProfile', { uid: 'tmnew', decision: 'changes', version: 1, reason: 'Please remove the number.' });
  assert.equal((await helper('teamInbox')).profiles.some((p: any) => p.uid === 'tmnew'), false, 'nothing to do until they send it again');
});

test('a file from a member who is already live is told on its own, one from an unfinished profile is not', async () => {
  const path = (uid: string) => `verification/${uid}/education-proof/c.png`;
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64');
  const member = await live('tmfile', { name: 'Adeeba' });
  await db.doc('drafts/tmdraft').set(validDraft());
  const unfinished = await user('tmdraft', {});
  for (const [uid, u] of [['tmfile', member], ['tmdraft', unfinished]] as const) {
    await admin().bucket.file(path(uid)).save(png, { contentType: 'image/png' });
    await u('submitDocument', { type: 'education-proof', paths: [path(uid)] });
  }
  assert.deepEqual(await told('tmhelper', 'team_profile', '/team/profile/tmfile'), ['A document to check']);
  assert.deepEqual(await told('tmhelper', 'team_profile', '/team/profile/tmdraft'), []);
  const rows = (await helper('teamInbox')).profiles;
  assert.deepEqual(rows.filter((p: any) => p.uid === 'tmfile').map((p: any) => [p.kind, p.name, p.files]), [['files', 'Adeeba', ['education-proof']]]);
  assert.equal(rows.some((p: any) => p.uid === 'tmdraft'), false);
  assert.equal((await helper('teamProfile', { uid: 'tmfile' })).waiting, null);
});

test('changes to a live profile are told once, not each time they are sent again', async () => {
  const member = await live('tmedit');
  await db.doc('drafts/tmedit').set(validDraft({ photos: [], gender: 'male' }));
  await member('submitEdits');
  await member('submitEdits');
  assert.deepEqual(await told('tmhelper', 'team_profile', '/team/profile/tmedit'), ['Changes to check']);
});

test('only admins are told about a chat with the team, once for each wait', async () => {
  const member = await live('tmchat', { name: 'Huma' });
  await member('supportSend', { text: 'Assalamu alaikum' });
  await member('supportSend', { text: 'How do I add my abbu?' });
  assert.deepEqual(await told('tmboss', 'team_chat', '/team/chat/tmchat'), ['A member wrote to the team']);
  assert.deepEqual(await told('tmhelper', 'team_chat', '/team/chat/tmchat'), []);
  assert.deepEqual((await boss('teamInbox')).chats.filter((c: any) => c.uid === 'tmchat').map((c: any) => [c.name, c.text]), [['Huma', 'How do I add my abbu?']]);
  const seen = await helper('teamInbox');
  assert.deepEqual([seen.admin, seen.chats], [false, []]);

  await boss('adminSupportReply', { uid: 'tmchat', text: 'Open Family Circle.' });
  await member('supportSend', { text: 'It does not work.' });
  assert.equal((await told('tmboss', 'team_chat', '/team/chat/tmchat')).length, 2, 'they wait again');
});

test('a community question reaches the team without who asked', async () => {
  const asker = await live('tmask');
  const { id } = await asker('qaAsk', { category: 'nikah', madhab: 'hanafi', text: 'Can my elder brother be my wali for the nikah?', public: true });
  assert.deepEqual(await told('tmhelper', 'team_question', `/team/question/${id}`), ['New community question']);
  const inbox = await helper('teamInbox');
  assert.deepEqual(inbox.questions.filter((q: any) => q.id === id).map((q: any) => [q.category, q.madhab, q.public]), [['nikah', 'hanafi', true]]);
  assert.equal(JSON.stringify(inbox.questions).includes('tmask'), false);
});

test('members cannot open any of it', async () => {
  const member = await live('tmplain');
  for (const name of ['teamInbox', 'teamProfile']) assert.equal(await code(member(name, { uid: 'tmchat' })), 'functions/permission-denied', name);
});

test('someone added by email gets the role by signing in to the app, and loses it at once when it is taken', async () => {
  await boss('adminSetRole', { email: 'tminvite@nikah.test', role: 'reviewer' });
  const made = await getAuth().getUserByEmail('tminvite@nikah.test');
  assert.deepEqual(await (await user(made.uid, {}))('expertJoin'), { expert: false, team: 'none', agent: false, addedBy: null }, 'the email is not proved yet');

  await getAuth().updateUser(made.uid, { emailVerified: true });
  assert.deepEqual(await (await user(made.uid, {}))('expertJoin'), { expert: false, team: 'reviewer', agent: false, addedBy: null });
  assert.equal((await getAuth().getUser(made.uid)).customClaims?.reviewer, true);
  assert.equal((await db.doc(`accounts/${made.uid}`).get()).data()?.staff, 'reviewer');

  await boss('adminSetRole', { email: 'tminvite@nikah.test', role: 'none' });
  assert.equal((await db.doc(`accounts/${made.uid}`).get()).data()?.staff, 'none', 'the app closes the page');
  assert.equal((await getAuth().getUser(made.uid)).customClaims?.reviewer, undefined);
});
