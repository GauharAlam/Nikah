import { after, before, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, deleteDoc, getDoc, serverTimestamp, setDoc, Timestamp, updateDoc, addDoc, collection, getDocs } from 'firebase/firestore';
import { deleteObject, getBytes, listAll, ref, uploadBytes } from 'firebase/storage';

let env: RulesTestEnvironment;
const member = (uid: string, approved = true) => env.authenticatedContext(uid, { approved }).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-nikah',
    firestore: { rules: readFileSync('../firebase/firestore.rules', 'utf8'), host: '127.0.0.1', port: 8080 },
    storage: { rules: readFileSync('../firebase/storage.rules', 'utf8'), host: '127.0.0.1', port: 9199 },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await setDoc(doc(db, 'accounts/a'), { stage: 'approved', creditsSpent: 0 });
    await setDoc(doc(db, 'accounts/b'), { stage: 'approved' });
    await setDoc(doc(db, 'profiles/b'), { name: 'B', gender: 'female', live: true });
    await setDoc(doc(db, 'proposals/a_b'), { from: 'a', to: 'b', status: 'pending' });
    await setDoc(doc(db, 'contactShares/a_b'), { users: ['a', 'b'], phones: { a: '1', b: '2' } });
    await setDoc(doc(db, 'matches/a_b'), { users: ['a', 'b'], status: 'active', readAt: {}, unread: { a: 2, b: 3 } });
    await setDoc(doc(db, 'matches/a_c'), { users: ['a', 'c'], status: 'blocked', readAt: {}, unread: {} });
    await setDoc(doc(db, 'accounts/a/notifications/n1'), { title: 't', read: false });
    await setDoc(doc(db, 'accounts/a/visitors/b'), { viewer: 'b', count: 1 });
    await setDoc(doc(db, 'reports/r1'), { reporter: 'a' });
  });
});

test('a password sign-in reads and writes nothing until the email is proved', async () => {
  const ctx = env.authenticatedContext('a', { approved: true, firebase: { sign_in_provider: 'password', identities: {} } });
  const db = ctx.firestore();
  await assertFails(getDoc(doc(db, 'accounts/a')));
  await assertFails(getDoc(doc(db, 'matches/a_b')));
  await assertFails(setDoc(doc(db, 'drafts/a'), { fullName: 'A' }));
  await assertFails(uploadBytes(ref(ctx.storage(), 'photos/a/pw.jpg'), new Uint8Array([1]), { contentType: 'image/jpeg' }));
  const proved = env.authenticatedContext('a', { approved: true, email_verified: true, firebase: { sign_in_provider: 'password', identities: {} } });
  await assertSucceeds(getDoc(doc(proved.firestore(), 'accounts/a')));
  await assertSucceeds(uploadBytes(ref(proved.storage(), 'photos/a/pw.jpg'), new Uint8Array([1]), { contentType: 'image/jpeg' }));
  // The same person by phone or Google is untouched.
  await assertSucceeds(getDoc(doc(member('a'), 'accounts/a')));
});

test('nobody can read data while signed out', async () => {
  const anon = env.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(anon, 'accounts/a')));
  await assertFails(getDoc(doc(anon, 'proposals/a_b')));
  await assertFails(getDoc(doc(anon, 'config/app')));
  await assertFails(getDoc(doc(anon, 'bans/x')));
});

test('the update and maintenance switches are readable before sign-in, and by nobody writable', async () => {
  const anon = env.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(anon, 'config/status')));
  await assertSucceeds(getDoc(doc(anon, 'config/universities')));
  await assertFails(setDoc(doc(anon, 'config/universities'), { added: [] }));
  await assertFails(getDoc(doc(anon, 'teamSettings/agentForm')));
  await assertFails(setDoc(doc(anon, 'config/status'), { maintenance: false }));
  await assertFails(setDoc(doc(env.authenticatedContext('a').firestore(), 'config/status'), { minAppBuild: 0 }));
  await assertFails(getDoc(doc(env.authenticatedContext('a').firestore(), 'bans/x')));
});

test('a member cannot grant themselves anything', async () => {
  const db = member('a');
  await assertFails(setDoc(doc(db, 'accounts/a'), { stage: 'approved' }));
  await assertFails(updateDoc(doc(db, 'accounts/a'), { premiumUntil: 9e15 }));
  await assertFails(setDoc(doc(db, 'profiles/a'), { verified: true, live: true }));
  await assertFails(setDoc(doc(db, 'drafts/a'), { fullName: 'x', stage: 'approved' }));
  await assertFails(setDoc(doc(db, 'accounts/a/documents/name-proof'), { status: 'approved' }));
});

test('a member edits only their own draft', async () => {
  await assertSucceeds(setDoc(doc(member('a'), 'drafts/a'), { fullName: 'A' }));
  await assertFails(setDoc(doc(member('z'), 'drafts/a'), { fullName: 'Z' }));
  await assertFails(getDoc(doc(member('z'), 'drafts/a')));
});

test('accounts are private to their owner', async () => {
  await assertSucceeds(getDoc(doc(member('a'), 'accounts/a')));
  await assertFails(getDoc(doc(member('b'), 'accounts/a')));
});

test('saved profiles are private, and no client can write them', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'accounts/a/bookmarks/b'), { profileId: 'b' });
  });
  await assertSucceeds(getDoc(doc(member('a'), 'accounts/a/bookmarks/b')));
  await assertFails(getDoc(doc(member('b'), 'accounts/a/bookmarks/b')));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/bookmarks/c'), { profileId: 'c' }));
  await assertFails(deleteDoc(doc(member('a'), 'accounts/a/bookmarks/b')));
});

test('a decision about a match is readable by its owner only, and no client writes it', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'accounts/a/journeys/b'), { decision: 'yes', istikhara: true });
  });
  await assertSucceeds(getDoc(doc(member('a'), 'accounts/a/journeys/b')));
  await assertFails(getDoc(doc(member('b'), 'accounts/a/journeys/b')));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/journeys/b'), { decision: 'no' }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { agreedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'answered.b': true }));
});

test('published profiles cannot be read directly', async () => {
  await assertFails(getDoc(doc(member('a'), 'profiles/b')));
});

test('a member the team stopped cannot write to anybody, even while the sign-in still says approved', async () => {
  const set = (data: object) => env.withSecurityRulesDisabled(async (c) => setDoc(doc(c.firestore(), 'accounts/a'), data));
  const chat = () => addDoc(collection(member('a'), 'matches/a_b/messages'), message('a'));
  const answers = () => setDoc(doc(member('a'), 'matches/a_b/answers/a'), { answers: { deen1: 'Yes' } });
  for (const stopped of [
    { stage: 'approved', held: true }, { stage: 'approved', suspended: true }, { stage: 'changes_requested' }, { stage: 'rejected' },
  ]) {
    await set(stopped);
    await assertFails(chat());
    await assertFails(answers());
  }
  // Nor somebody whose account was deleted a minute ago.
  await env.withSecurityRulesDisabled((c) => deleteDoc(doc(c.firestore(), 'accounts/a')));
  await assertFails(chat());
  await assertFails(answers());
  // The other person writes on, and so does the member once the team lets them back in.
  await assertSucceeds(addDoc(collection(member('b'), 'matches/a_b/messages'), message('b')));
  for (const fine of [{ stage: 'approved', held: false, suspended: false }, { stage: 'approved', paused: true }, {}]) {
    await set(fine);
    await assertSucceeds(chat());
    await assertSucceeds(answers());
  }
});

test('proposals are visible to the two people only and never client-written', async () => {
  await assertSucceeds(getDoc(doc(member('a'), 'proposals/a_b')));
  await assertSucceeds(getDoc(doc(member('b'), 'proposals/a_b')));
  await assertFails(getDoc(doc(member('z'), 'proposals/a_b')));
  await assertFails(updateDoc(doc(member('b'), 'proposals/a_b'), { status: 'accepted' }));
  await assertFails(setDoc(doc(member('a'), 'proposals/a_z'), { from: 'a', to: 'z', status: 'accepted' }));
});

test('matches cannot be created by a client', async () => {
  await assertFails(setDoc(doc(member('a'), 'matches/a_z'), { users: ['a', 'z'], status: 'active' }));
});

test('shared contacts are readable by the pair only', async () => {
  await assertSucceeds(getDoc(doc(member('a'), 'contactShares/a_b')));
  await assertFails(getDoc(doc(member('z'), 'contactShares/a_b')));
});

const message = (sender: string, text = 'Salam') => ({ sender, text, sentAt: serverTimestamp() });

test('only participants of an open match can message', async () => {
  await assertSucceeds(addDoc(collection(member('a'), 'matches/a_b/messages'), message('a')));
  await assertFails(addDoc(collection(member('z'), 'matches/a_b/messages'), message('z')));
  await assertFails(addDoc(collection(member('a'), 'matches/a_b/messages'), message('b')));
  await assertFails(addDoc(collection(member('a'), 'matches/a_c/messages'), message('a')));
  await assertFails(addDoc(collection(member('a'), 'matches/a_b/messages'), message('a', 'x'.repeat(2001))));
  await assertFails(getDoc(doc(member('z'), 'matches/a_b/messages/m')));
  // Only the server writes a guardian's message or a line about family access.
  await assertFails(addDoc(collection(member('a'), 'matches/a_b/messages'), { ...message('a'), waliOf: 'b', senderName: 'Abu' }));
  await assertFails(addDoc(collection(member('a'), 'matches/a_b/messages'), { ...message('a'), system: 'wali_off' }));
});

test('nobody writes in a chat that waits for her wali, and nobody can open it from the app', async () => {
  const set = (data: object) => env.withSecurityRulesDisabled(async (c) => {
    await updateDoc(doc(c.firestore(), 'matches/a_b'), data);
  });
  await set({ waliFor: 'b', waliIn: false });
  for (const id of ['a', 'b']) {
    await assertFails(addDoc(collection(member(id), 'matches/a_b/messages'), message(id)));
    await assertFails(updateDoc(doc(member(id), 'matches/a_b'), { waliIn: true }));
  }
  await set({ waliIn: true });
  for (const id of ['a', 'b']) await assertSucceeds(addDoc(collection(member(id), 'matches/a_b/messages'), message(id)));
});

test('SEC-13: blocked and closed conversations cannot be read or written', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'matches/a_c/messages/m1'), { sender: 'c', text: 'x', sentAt: serverTimestamp() });
    await setDoc(doc(c.firestore(), 'matches/a_b/messages/m1'), { sender: 'b', text: 'x', sentAt: serverTimestamp() });
  });
  await assertFails(getDoc(doc(member('a'), 'matches/a_c/messages/m1')));
  await assertSucceeds(getDoc(doc(member('a'), 'matches/a_b/messages/m1')));
  await assertFails(addDoc(collection(member('a'), 'matches/a_c/messages'), { sender: 'a', text: 'hi', sentAt: serverTimestamp() }));
});

test('SEC-13: a member who lost approval cannot message', async () => {
  const held = member('a', false);
  await assertFails(addDoc(collection(held, 'matches/a_b/messages'), { sender: 'a', text: 'hi', sentAt: serverTimestamp() }));
  await assertFails(getDoc(doc(held, 'matches/a_b/messages/m1')));
});

test('a member clears only their own unread count, and only to zero', async () => {
  await assertSucceeds(updateDoc(doc(member('a'), 'matches/a_b'), { 'unread.a': 0, 'readAt.a': serverTimestamp() }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'unread.b': 0 }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'unread.a': 5 }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { status: 'closed' }));
});

test('a member moves only their own read marker', async () => {
  await assertSucceeds(updateDoc(doc(member('a'), 'matches/a_b'), { 'readAt.a': serverTimestamp() }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'readAt.b': serverTimestamp() }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { status: 'active', 'unread.a': 5 }));
});

test('a member moves only their own journey step, to a known step', async () => {
  await assertSucceeds(updateDoc(doc(member('a'), 'matches/a_b'), { 'journey.a': 'questions' }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'journey.b': 'questions' }));
  await assertFails(updateDoc(doc(member('a'), 'matches/a_b'), { 'journey.a': 'married' }));
  await assertFails(updateDoc(doc(member('z'), 'matches/a_b'), { 'journey.z': 'questions' }));
});

test('answers stay hidden until you give yours', async () => {
  const a = member('a');
  const b = member('b');
  await assertSucceeds(setDoc(doc(a, 'matches/a_b/answers/a'), { answers: { deen1: 'Yes' } }));
  await assertFails(getDoc(doc(b, 'matches/a_b/answers/a')));
  await assertSucceeds(setDoc(doc(b, 'matches/a_b/answers/b'), { answers: { deen1: 'No' } }));
  await assertSucceeds(getDoc(doc(b, 'matches/a_b/answers/a')));
  await assertFails(setDoc(doc(a, 'matches/a_b/answers/b'), { answers: {} }));
  await assertFails(getDoc(doc(member('z'), 'matches/a_b/answers/a')));
  await assertFails(setDoc(doc(a, 'matches/a_c/answers/a'), { answers: {} }));
});

test('a number, link or handle cannot be passed on through the answers', async () => {
  const a = member('a');
  const save = (answers: object) => setDoc(doc(a, 'matches/a_b/answers/a'), { answers });
  for (const text of ['Call 98765 43210', 'I am @sara.khan', 'See https://example.com', 'nine eight seven six five four three two one']) {
    await assertFails(save({ deen1: 'Yes', health1: text }));
  }
  // Money and years are fine, also when each answer has some.
  await assertSucceeds(save({ mahr1: '5,00,000 rupees', money1: '40000 a month', money2: '25000', kids1: '2 or 3, after 2028' }));
  // Every answer at its longest still saves.
  await assertSucceeds(save(Object.fromEntries(['deen1', 'deen2', 'char1', 'money1', 'money2', 'mahr1', 'mahr2', 'kids1', 'fam1', 'fam2', 'work1', 'health1']
    .map((id) => [id, 'We talk about it. '.repeat(55)]))));
});

test('not even the team reads a draft straight from the database: it holds a number and an email', async () => {
  await env.withSecurityRulesDisabled(async (c) => { await setDoc(doc(c.firestore(), 'drafts/z'), { fullName: 'Z', phone: '+911', email: 'z@x.y' }); });
  const staff = env.authenticatedContext('rev', { reviewer: true, admin: true }).firestore();
  await assertFails(getDoc(doc(staff, 'drafts/z')));
  await assertFails(getDocs(collection(staff, 'drafts')));
});

test('family summaries reach only the member and their guardians', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'family/a'), { guardians: ['parent', 'limited'], names: { parent: 'Abu' } });
    await setDoc(doc(c.firestore(), 'family/a/shortlist/b'), { firstName: 'B' });
    await setDoc(doc(c.firestore(), 'family/a/memberships/parent'), { permissions: ['view_shortlist'] });
    await setDoc(doc(c.firestore(), 'family/a/memberships/limited'), { permissions: ['view_profile'] });
    await setDoc(doc(c.firestore(), 'family/a/invitations/i'), { status: 'pending' });
    await setDoc(doc(c.firestore(), 'family/a/history/h'), { action: 'joined' });
    await setDoc(doc(c.firestore(), 'familyLinks/parent/circles/a'), { member: 'a' });
  });
  await assertSucceeds(getDoc(doc(member('a'), 'family/a/shortlist/b')));
  await assertSucceeds(getDoc(doc(member('parent', false), 'family/a/shortlist/b')));
  await assertFails(getDoc(doc(member('limited', false), 'family/a/shortlist/b')));
  await assertSucceeds(getDoc(doc(member('parent', false), 'family/a/memberships/parent')));
  await assertFails(getDoc(doc(member('limited', false), 'family/a/memberships/parent')));
  await assertFails(getDoc(doc(member('parent', false), 'family/a/invitations/i')));
  await assertFails(getDoc(doc(member('parent', false), 'family/a/history/h')));
  await assertSucceeds(getDoc(doc(member('a'), 'family/a/history/h')));
  await assertSucceeds(getDoc(doc(member('parent', false), 'familyLinks/parent/circles/a')));
  await assertFails(setDoc(doc(member('parent', false), 'family/a/memberships/parent'), { permissions: ['view_proposals'] }));
  await assertFails(getDoc(doc(member('z'), 'family/a/shortlist/b')));
  await assertFails(setDoc(doc(member('parent', false), 'family/a'), { guardians: ['z'] }));
  await assertFails(updateDoc(doc(member('parent', false), 'family/a/shortlist/b'), { firstName: 'X' }));
  await assertFails(getDoc(doc(member('parent', false), 'matches/a_b')));
  await assertFails(getDoc(doc(member('parent', false), 'matches/a_b/messages/m')));
  await assertFails(getDoc(doc(member('parent', false), 'accounts/a')));
  await assertFails(getDoc(doc(member('parent', false), 'accounts/a/documents/name-proof')));

  // A revoked guardian loses everything on the next request.
  await env.withSecurityRulesDisabled((c) => deleteDoc(doc(c.firestore(), 'family/a/memberships/parent')));
  await assertFails(getDoc(doc(member('parent', false), 'family/a/shortlist/b')));
  await assertFails(getDoc(doc(member('parent', false), 'family/a')));
});

test('purchases and the credit ledger are readable by their owner and written by nobody', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'purchases/p'), { uid: 'a', productId: 'x' });
    await setDoc(doc(c.firestore(), 'creditLedger/l'), { uid: 'a', delta: 5 });
  });
  await assertSucceeds(getDoc(doc(member('a'), 'purchases/p')));
  await assertFails(getDoc(doc(member('b'), 'purchases/p')));
  await assertFails(setDoc(doc(member('a'), 'purchases/q'), { uid: 'a' }));
  await assertSucceeds(getDoc(doc(member('a'), 'creditLedger/l')));
  await assertFails(setDoc(doc(member('a'), 'creditLedger/m'), { uid: 'a', delta: 99 }));
});

test('notification settings accept known categories, and devices are server-written', async () => {
  await assertSucceeds(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { messages: false }));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { billing: false }));
  await assertSucceeds(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { teamProfiles: false, teamChats: false, teamQuestions: true }));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { teamReports: false }));
  await assertSucceeds(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { messages: false, lang: 'hi' }));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/settings/notifications'), { lang: 'klingon' }));
  await assertFails(setDoc(doc(member('b'), 'accounts/a/settings/notifications'), { messages: false }));
  await assertFails(setDoc(doc(member('a'), 'accounts/a/devices/t'), { token: 't' }));
});

test('a member reads their own deletion status and nobody else can', async () => {
  await env.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), 'deletionRequests/a'), { status: 'pending' }));
  await assertSucceeds(getDoc(doc(member('a'), 'deletionRequests/a')));
  await assertFails(getDoc(doc(member('b'), 'deletionRequests/a')));
  await assertFails(setDoc(doc(member('a'), 'deletionRequests/a'), { status: 'done' }));
  await assertFails(getDoc(doc(member('a'), 'auditLogs/x')));
  await assertFails(getDoc(doc(member('a'), 'rateLimits/x')));
  await assertFails(getDoc(doc(member('a'), 'familyInviteIndex/x')));
  await assertFails(getDoc(doc(member('a'), 'subjectConfirmations/x')));
});

test('notifications: mark read only', async () => {
  await assertSucceeds(updateDoc(doc(member('a'), 'accounts/a/notifications/n1'), { read: true }));
  await assertSucceeds(updateDoc(doc(member('a'), 'accounts/a/notifications/n1'), {
    read: true, readAt: serverTimestamp(), expireAt: Timestamp.fromMillis(Date.now() + 86400000),
  }));
  await assertFails(updateDoc(doc(member('a'), 'accounts/a/notifications/n1'), { read: true, expireAt: 'never' }));
  await assertFails(updateDoc(doc(member('a'), 'accounts/a/notifications/n1'), { title: 'x' }));
  await assertFails(updateDoc(doc(member('b'), 'accounts/a/notifications/n1'), { read: true }));
});

test('reports and unknown collections are closed', async () => {
  await assertFails(getDoc(doc(member('a'), 'reports/r1')));
  await assertFails(setDoc(doc(member('a'), 'anything/x'), { a: 1 }));
});

const image = new Uint8Array([1, 2, 3]);
const store = (uid: string, approved = true) => env.authenticatedContext(uid, { approved }).storage();

test('photos: only the owner writes and reads their originals', async () => {
  await assertSucceeds(uploadBytes(ref(store('a'), 'photos/a/1.jpg'), image, { contentType: 'image/jpeg' }));
  await assertFails(uploadBytes(ref(store('z'), 'photos/a/2.jpg'), image, { contentType: 'image/jpeg' }));
  await assertFails(uploadBytes(ref(store('a'), 'photos/a/3.exe'), image, { contentType: 'application/octet-stream' }));
  await assertSucceeds(getBytes(ref(store('a'), 'photos/a/1.jpg')));
});

test('SEC-01: an approved stranger cannot read or list another member\'s photos', async () => {
  await assertSucceeds(uploadBytes(ref(store('a'), 'photos/a/2.jpg'), image, { contentType: 'image/jpeg' }));
  await assertFails(getBytes(ref(store('b'), 'photos/a/2.jpg')));
  await assertFails(listAll(ref(store('b'), 'photos/a')));
  await assertFails(getBytes(ref(store('b', false), 'photos/a/2.jpg')));
});

test('SEC-02: a photo cannot be replaced after upload', async () => {
  await assertSucceeds(uploadBytes(ref(store('a'), 'photos/a/4.jpg'), image, { contentType: 'image/jpeg' }));
  await assertFails(uploadBytes(ref(store('a'), 'photos/a/4.jpg'), image, { contentType: 'image/jpeg' }));
  await assertSucceeds(deleteObject(ref(store('a'), 'photos/a/4.jpg')));
});

test('SEC-15: SVG uploads are refused', async () => {
  await assertFails(uploadBytes(ref(store('a'), 'photos/a/5.svg'), image, { contentType: 'image/svg+xml' }));
  await assertFails(uploadBytes(ref(store('a'), 'verification/a/name-proof/5.svg'), image, { contentType: 'image/svg+xml' }));
});

test('SEC-14: drafts accept only known fields of a sensible size', async () => {
  await assertFails(setDoc(doc(member('a'), 'drafts/a'), { fullName: 'A', invented: true }));
  await assertFails(setDoc(doc(member('a'), 'drafts/a'), { fullName: 'x'.repeat(200) }));
  await assertFails(setDoc(doc(member('a'), 'drafts/a'), { photos: Array(20).fill('p') }));
});

test('a full draft with brothers, sisters, interests and lifestyle can be saved; nine interests cannot', async () => {
  // What the app writes for a whole profile, so the rules' size limits are really tested.
  const validDraft = () => ({
    fullName: 'Sara Khan', gender: 'female', maritalStatus: 'Never married', marriageReadiness: 'Ready now',
    homeCity: 'Delhi', homeState: 'Delhi', homeCountry: 'India', workCity: 'Delhi', height: `5'4"`,
    almaMaters: ['AMU'], qualification: 'MBA', qualificationGraduate: true, profession: 'Doctor', company: 'AIIMS',
    dateOfBirth: Date.UTC(1998, 0, 1), photos: ['p'], intentConfirmed: true, dataConsent: true, madhab: 'Hanafi',
    sect: 'Sunni', caste: 'Syed', children: 'None', prayer: 'Always', preferredLanguage: 'Urdu', familyType: 'Nuclear',
    familyValues: 'Moderate', familyLocation: 'Delhi', siblings: '', aboutMe: 'A few lines.', practices: ['Fasting'],
  });
  const extra = {
    brothers: '2', sisters: '0', smoking: 'Never', fitness: 'Gym regularly',
    interests: ['Reading books', 'Trekking', 'Travel', 'Cooking', 'Sports', 'Fitness', 'Photography', 'Writing'],
  };
  await assertSucceeds(setDoc(doc(member('a'), 'drafts/a'), { ...validDraft(), ...extra }));
  await assertFails(setDoc(doc(member('a'), 'drafts/a'), { ...validDraft(), ...extra, interests: [...extra.interests, 'Gaming'] }));
  await assertFails(setDoc(doc(member('a'), 'drafts/a'), { ...validDraft(), smoking: 's'.repeat(3001) }));
});

test('submissions and published photos are closed to clients', async () => {
  await assertFails(getDoc(doc(member('a'), 'submissions/a')));
  await assertFails(setDoc(doc(member('a'), 'submissions/a'), { version: 9 }));
  await assertFails(getBytes(ref(store('a'), 'published/a/1.jpg')));
  await assertFails(uploadBytes(ref(store('a'), 'published/a/1.jpg'), image, { contentType: 'image/jpeg' }));
});

test('verification documents cannot be read back by anyone', async () => {
  await assertSucceeds(uploadBytes(ref(store('a'), 'verification/a/name-proof/1.jpg'), image, { contentType: 'image/jpeg' }));
  await assertFails(getBytes(ref(store('a'), 'verification/a/name-proof/1.jpg')));
  await assertFails(getBytes(ref(store('b'), 'verification/a/name-proof/1.jpg')));
  await assertFails(uploadBytes(ref(store('b'), 'verification/a/name-proof/2.jpg'), image, { contentType: 'image/jpeg' }));
});

test('meeting times are read by the matched pair only, and written by nobody', async () => {
  await env.withSecurityRulesDisabled(async (c) => {
    await setDoc(doc(c.firestore(), 'matches/a_b/meetings/m1'), { proposedBy: 'a', status: 'proposed' });
    await setDoc(doc(c.firestore(), 'matches/a_c/meetings/m2'), { proposedBy: 'a', status: 'proposed' });
  });
  await assertSucceeds(getDoc(doc(member('a'), 'matches/a_b/meetings/m1')));
  await assertSucceeds(getDoc(doc(member('b'), 'matches/a_b/meetings/m1')));
  await assertFails(getDoc(doc(member('z'), 'matches/a_b/meetings/m1')));
  await assertFails(getDoc(doc(member('a', false), 'matches/a_b/meetings/m1')));
  await assertFails(getDoc(doc(member('a'), 'matches/a_c/meetings/m2')));
  await assertFails(setDoc(doc(member('a'), 'matches/a_b/meetings/m3'), { proposedBy: 'a', status: 'accepted' }));
  await assertFails(updateDoc(doc(member('b'), 'matches/a_b/meetings/m1'), { status: 'accepted' }));
});

test('visitors are never read directly, not even by the member visited', async () => {
  await assertFails(getDoc(doc(member('a'), 'accounts/a/visitors/b')));
  await assertFails(getDoc(doc(member('b'), 'accounts/a/visitors/b')));
  await assertFails(setDoc(doc(member('b'), 'accounts/a/visitors/b'), { viewer: 'b' }));
});

test('questions to scholars, who asked them, and the scholars themselves are server only', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'qa/q1'), { status: 'published', listed: true, text: 'x' });
    await setDoc(doc(db, 'qaOwners/q1'), { uid: 'a' });
    await setDoc(doc(db, 'scholars/s1'), { name: 'S', active: true });
  });
  const asker = member('a');
  const scholar = env.authenticatedContext('s1', { scholar: true }).firestore();
  for (const db of [asker, scholar]) {
    await assertFails(getDoc(doc(db, 'qa/q1')));
    await assertFails(getDoc(doc(db, 'qaOwners/q1')));
    await assertFails(getDoc(doc(db, 'scholars/s1')));
    await assertFails(setDoc(doc(db, 'qa/q2'), { status: 'published', listed: true, text: 'x' }));
  }
  await assertFails(setDoc(doc(scholar, 'scholars/s1'), { trusted: true }));
  await assertFails(setDoc(doc(asker, 'accounts/a/qaHelpful/q1'), { at: 1 }));
});

test('a chat message holds only text', async () => {
  const cases = JSON.parse(readFileSync('../test/fixtures/chat_text_cases.json', 'utf8')) as Record<'fine' | 'number' | 'link', string[]>;
  const messages = collection(member('a'), 'matches/a_b/messages');
  for (const t of cases.fine) await assertSucceeds(addDoc(messages, message('a', t)));
  for (const t of [...cases.number, ...cases.link]) await assertFails(addDoc(messages, message('a', t)));
});

test('a member reads their own chat with the team, and changes only their unread count', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'support/a'), { lastText: 'Hi', unreadMember: 2, waiting: false });
    await setDoc(doc(ctx.firestore(), 'support/a/messages/m1'), { from: 'team', text: 'Hi' });
  });
  const own = member('a', false);
  await assertSucceeds(getDoc(doc(own, 'support/a')));
  await assertSucceeds(getDoc(doc(own, 'support/a/messages/m1')));
  await assertSucceeds(updateDoc(doc(own, 'support/a'), { unreadMember: 0 }));
  await assertFails(updateDoc(doc(own, 'support/a'), { unreadMember: 1 }));
  await assertFails(updateDoc(doc(own, 'support/a'), { waiting: true }));
  await assertFails(addDoc(collection(own, 'support/a/messages'), { from: 'team', text: 'Fake' }));
  await assertFails(getDoc(doc(member('b'), 'support/a')));
  await assertFails(getDoc(doc(member('b'), 'support/a/messages/m1')));
});
