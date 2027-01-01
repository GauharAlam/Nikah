// Ask a scholar: members ask without a name, verified scholars answer with references.
import './emulator-env';
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { getAuth } from 'firebase-admin/auth';
import { admin, code, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const OWNER_EMAIL = 'owner@nikah.test';

before(() => ({ db } = admin()));

async function owner() {
  const auth = getAuth();
  const found = await auth.getUserByEmail(OWNER_EMAIL).catch(() => null);
  const uid = found?.uid ?? 'owner1';
  if (!found) await auth.createUser({ uid, email: OWNER_EMAIL, emailVerified: true });
  return user(uid, { admin: true, reviewer: true });
}

/** A scholar the owner added, signed in with their new claim. */
async function scholar(uid: string, madhab: string, trusted = false) {
  const email = `${uid}@scholar.test`;
  await getAuth().createUser({ uid, email, emailVerified: true }).catch(() => undefined);
  const own = await owner();
  await own('adminScholarSave', { email, name: `Name ${uid}`, title: 'Mufti', madhab, institution: 'Darul Uloom X', trusted });
  return user(uid, (await getAuth().getUser(uid)).customClaims ?? {});
}

const QUESTION = 'Is the consent of the wali needed for the nikah of an adult woman?';
const REFS = [{ type: 'hadith', source: 'Sunan Abi Dawud', detail: '2085' }, { type: 'book', source: 'Al-Hidayah', detail: 'Vol 1, Kitab an-Nikah' }];
const BODY = 'In the Hanafi madhab an adult woman of sound mind may conclude her own nikah, though it is better with the wali.';

test('a question goes from the member, through the team, to a scholar of the same madhab, and back answered', async () => {
  const member = await user('qa1', { approved: true });
  const other = await user('qa2', { approved: true });
  const team = await user('qarev', { reviewer: true });
  const own = await owner();

  assert.equal(await code((await user('qa0', {}))('qaAsk', { category: 'nikah', madhab: 'hanafi', text: QUESTION })),
    'functions/permission-denied', 'only approved members ask');
  assert.equal(await code(member('qaAsk', { category: 'nikah', madhab: 'hanafi', text: 'Call me on 98765 43210 about mahr please' })),
    'functions/invalid-argument', 'no phone numbers');
  assert.equal(await code(member('qaAsk', { category: 'nikah', madhab: 'jafari', text: QUESTION })), 'functions/invalid-argument');

  const { id } = await member('qaAsk', { category: 'nikah', madhab: 'hanafi', text: QUESTION, public: true });
  const stored = (await db.doc(`qa/${id}`).get()).data()!;
  assert.equal(stored.status, 'review');
  assert.equal(JSON.stringify(stored).includes('qa1'), false, 'the question never names the asker');
  assert.equal((await db.doc(`qaOwners/${id}`).get()).data()?.uid, 'qa1');

  // Not visible to others until answered; visible to the asker in their list.
  assert.equal(await code(other('qaGet', { id })), 'functions/not-found');
  const mine = await member('qaMine');
  assert.deepEqual(mine.items.map((i: any) => [i.id, i.status, i.mine]), [[id, 'review', true]]);

  // A scholar sees nothing until the team lets it through.
  const hanafi = await scholar('sch1', 'hanafi');
  const shafii = await scholar('sch2', 'shafii');
  assert.equal((await hanafi('scholarQueue')).open.length, 0);
  assert.equal(await code(team('adminQaCheck', { id, action: 'publish' })), 'functions/permission-denied', 'reading answers is for admins');
  await team('adminQaDecide', { id, action: 'accept' });
  const queue = await hanafi('scholarQueue');
  assert.deepEqual(queue.open.map((q: any) => q.id), [id]);
  assert.equal(JSON.stringify(queue).includes('qa1'), false, 'the scholar never learns who asked');
  assert.equal((await shafii('scholarQueue')).open.length, 0, 'another madhab does not see it');
  assert.equal(await code(shafii('scholarClaim', { id })), 'functions/not-found');

  // One scholar takes it; an answer needs a reference.
  await hanafi('scholarClaim', { id });
  assert.equal(await code(hanafi('scholarAnswer', { id, body: BODY, references: [] })), 'functions/invalid-argument');
  assert.equal(await code(hanafi('scholarAnswer', { id, body: BODY, references: [{ type: 'quran', source: '', detail: '2:232' }] })),
    'functions/invalid-argument');
  assert.deepEqual(await hanafi('scholarAnswer', { id, body: BODY, references: REFS }), { published: false });

  // A new scholar's answer waits for an admin, and the asker sees no answer yet.
  assert.equal((await member('qaGet', { id })).answer, null);
  const checks = await own('adminQaQueue');
  assert.deepEqual(checks.answered.map((q: any) => q.id), [id]);

  // Sent back with a note: the scholar finds their draft and the note.
  await own('adminQaCheck', { id, action: 'return', note: 'Please add the Quran reference too.' });
  const back = (await hanafi('scholarQueue')).open.find((q: any) => q.id === id);
  assert.equal(back.returnNote, 'Please add the Quran reference too.');
  assert.equal(back.draft.body, BODY);
  await hanafi('scholarAnswer', { id, body: BODY, references: [...REFS, { type: 'quran', source: 'Al-Baqarah', detail: '2:232' }] });
  await own('adminQaCheck', { id, action: 'publish' });

  const answered = await member('qaGet', { id });
  assert.equal(answered.status, 'published');
  assert.equal(answered.answer.references.length, 3);
  assert.deepEqual([answered.answer.title, answered.answer.name, answered.answer.madhab], ['Mufti', 'Name sch1', 'hanafi']);
  assert.equal(JSON.stringify(answered).includes('Darul Uloom'), false, 'members see no institution');
  const note = (await db.collection('accounts/qa1/notifications').where('type', '==', 'qa').get()).docs[0].data();
  assert.equal(note.deepLink, `/home/matches/qa/${id}`);
  assert.equal((await db.doc('scholars/sch1').get()).data()?.answered, 1);

  // Now everyone can read it, find it by madhab or words, and mark it helpful once.
  assert.equal((await other('qaGet', { id })).answer.body, BODY);
  assert.ok((await other('qaList', {})).items.some((i: any) => i.id === id));
  assert.ok((await other('qaList', { madhab: 'hanafi', query: 'wali adult' })).items.some((i: any) => i.id === id));
  assert.equal((await other('qaList', { madhab: 'shafii' })).items.some((i: any) => i.id === id), false);
  await other('qaHelpful', { id });
  await other('qaHelpful', { id });
  assert.equal((await other('qaGet', { id })).helpful, 1);
  assert.equal((await other('qaGet', { id })).helpfulByMe, true);
  await other('qaHelpful', { id, on: false });
  assert.equal((await other('qaGet', { id })).helpful, 0);

  // A report reaches the team without the reporter, and an admin can take it down.
  await other('qaReport', { id, reason: 'The reference looks wrong' });
  const reports = await db.collection(`qa/${id}/reports`).get();
  assert.equal(JSON.stringify(reports.docs.map((d) => [d.id, d.data()])).includes('qa2'), false);
  assert.ok((await team('adminQaQueue')).reported.some((q: any) => q.id === id));
  await own('adminQaRemove', { id, reason: 'Checking the reference' });
  assert.equal(await code(other('qaGet', { id })), 'functions/not-found');
  assert.equal((await member('qaGet', { id })).status, 'removed', 'the asker still sees their own question');
});

test('private questions stay with the asker, a trusted scholar publishes at once, and two a week is the limit', async () => {
  const member = await user('qp1', { approved: true });
  const other = await user('qp2', { approved: true });
  const team = await user('qprev', { reviewer: true });
  const trusted = await scholar('sch3', 'maliki', true);

  const { id } = await member('qaAsk', { category: 'married_life', madhab: 'maliki', text: QUESTION, public: false });
  await team('adminQaDecide', { id, action: 'accept' });
  assert.deepEqual(await trusted('scholarAnswer', { id, body: BODY, references: REFS }), { published: true });
  assert.equal((await member('qaGet', { id })).answer.body, BODY);
  assert.equal(await code(other('qaGet', { id })), 'functions/not-found', 'a private answer is for the asker only');
  assert.equal((await other('qaList', {})).items.some((i: any) => i.id === id), false);

  await member('qaAsk', { category: 'family', madhab: 'hanafi', text: QUESTION });
  assert.equal(await code(member('qaAsk', { category: 'family', madhab: 'hanafi', text: QUESTION })), 'functions/resource-exhausted');

  // Declined, with the reason the asker sees.
  const second = (await member('qaMine')).items.find((i: any) => i.status === 'review');
  await team('adminQaDecide', { id: second.id, action: 'decline', reason: 'Please ask a local mufti about your own case.' });
  const declined = (await member('qaMine')).items.find((i: any) => i.id === second.id);
  assert.deepEqual([declined.status, declined.declineReason], ['declined', 'Please ask a local mufti about your own case.']);
});

test('only the owner manages scholars, a switched-off scholar loses access, and deletion forgets the asker', async () => {
  const team = await user('qsadmin', { admin: true, reviewer: true });
  assert.equal(await code(team('adminScholars')), 'functions/permission-denied');
  assert.equal(await code(team('adminScholarSave', { email: 'x@y.z', name: 'X', title: 'Mufti', madhab: 'hanafi' })),
    'functions/permission-denied');
  const own = await owner();
  assert.equal(await code(own('adminScholarSave', { email: 'sch4@scholar.test', name: 'X', title: 'Doctor', madhab: 'hanafi' })),
    'functions/invalid-argument', 'a known title');

  const sch = await scholar('sch4', 'hanbali');
  assert.ok((await own('adminScholars')).scholars.some((s: any) => s.uid === 'sch4' && s.institution === 'Darul Uloom X'));
  await own('adminScholarSave', { email: 'sch4@scholar.test', name: 'Name sch4', title: 'Mufti', madhab: 'hanbali', active: false });
  assert.equal(await code(sch('scholarQueue')), 'functions/permission-denied');
  assert.equal((await getAuth().getUser('sch4')).customClaims?.scholar, undefined);
  assert.equal(await code((await user('qsm', { approved: true }))('scholarQueue')), 'functions/permission-denied');

  // A seeded question has no asker and goes straight to the scholars.
  const seeded = await own('adminQaSeed', { category: 'before_nikah', madhab: 'hanafi', text: 'What may be asked when meeting for a rishta?' });
  assert.equal((await db.doc(`qa/${seeded.id}`).get()).data()?.status, 'open');
  assert.equal((await db.doc(`qaOwners/${seeded.id}`).get()).exists, false);

  // Deleting an account: answered public questions stay without the link; the rest go.
  const member = await user('qd1', { approved: true });
  const rev = await user('qdrev', { reviewer: true });
  const hanafi = await scholar('sch5', 'hanafi', true);
  const kept = (await member('qaAsk', { category: 'nikah', madhab: 'hanafi', text: QUESTION })).id;
  const gone = (await member('qaAsk', { category: 'nikah', madhab: 'hanafi', text: QUESTION, public: false })).id;
  await rev('adminQaDecide', { id: kept, action: 'accept' });
  await hanafi('scholarAnswer', { id: kept, body: BODY, references: REFS });
  const exported = await member('exportMyData');
  assert.equal(exported.questionsToScholars.length, 2);
  await own('adminDeleteMember', { uid: 'qd1', confirm: 'qd1', reason: 'Asked to leave' });
  assert.equal((await db.doc(`qa/${kept}`).get()).data()?.status, 'published');
  assert.equal((await db.doc(`qaOwners/${kept}`).get()).exists, false);
  assert.equal((await db.doc(`qa/${gone}`).get()).exists, false);
});

test('nothing staff can open says who asked', async () => {
  const member = await user('qh1', { approved: true });
  const team = await user('qhrev', { reviewer: true });
  const { id } = await member('qaAsk', { category: 'divorce', madhab: 'hanafi', text: QUESTION });
  // The same moment in a member's history and in the queue would give them away.
  const history = await team('adminMemberHistory', { uid: 'qh1' });
  assert.equal(JSON.stringify(history).includes('qa'), false, 'asking is not in the history staff read');
  assert.equal(JSON.stringify(await team('adminGetMember', { uid: 'qh1' })).includes(id), false);
  assert.equal(JSON.stringify(await team('adminQaQueue')).includes('qh1'), false);
});

test('asking many times at once cannot pass the weekly limit', async () => {
  const member = await user('qr1', { approved: true });
  const tries = await Promise.all(Array.from({ length: 6 }, () => code(member('qaAsk', { category: 'nikah', madhab: 'hanafi', text: QUESTION }))));
  const stored = await db.collection('qaOwners').where('uid', '==', 'qr1').get();
  assert.ok(stored.size <= 2, `${stored.size} questions got through: ${tries}`);
});

test('a private answer cannot be marked or reported by another member', async () => {
  const member = await user('qv1', { approved: true });
  const other = await user('qv2', { approved: true });
  const team = await user('qvrev', { reviewer: true });
  const sch = await scholar('sch6', 'shafii', true);
  const { id } = await member('qaAsk', { category: 'family', madhab: 'shafii', text: QUESTION, public: false });
  await team('adminQaDecide', { id, action: 'accept' });
  await sch('scholarAnswer', { id, body: BODY, references: REFS });
  assert.equal(await code(other('qaHelpful', { id })), 'functions/not-found');
  assert.equal(await code(other('qaReport', { id, reason: 'Just guessing ids' })), 'functions/not-found');
  assert.equal((await member('qaHelpful', { id })).helpful, 1, 'the asker can');
});

test('a claim that lapsed is free again, and never names the scholar who had it', async () => {
  const team = await owner();
  const first = await scholar('sch7', 'hanbali');
  const second = await scholar('sch8', 'hanbali');
  const { id } = await team('adminQaSeed', { category: 'nikah', madhab: 'hanbali', text: 'Who may be a witness at a nikah?' });
  await first('scholarClaim', { id });
  assert.equal((await second('scholarQueue')).open.length, 0);
  await db.doc(`qa/${id}`).update({ assignedAt: new Date(Date.now() - 4 * 86400000) });
  const queue = await second('scholarQueue');
  assert.equal(queue.open[0].assignedTo, null);
  assert.equal(JSON.stringify(queue).includes('sch7'), false);
  await second('scholarClaim', { id });
  assert.equal((await db.doc(`qa/${id}`).get()).data()?.assignedTo, 'sch8');

  // What they wrote, and the team's note on it, stays with them too.
  await second('scholarAnswer', { id, body: BODY, references: REFS });
  await team('adminQaCheck', { id, action: 'return', note: 'Only for sch8.' });
  await second('scholarClaim', { id, release: true });
  const free = (await first('scholarQueue')).open.find((q: any) => q.id === id);
  assert.deepEqual([free.returnNote, free.draft], [null, null]);
  await first('scholarClaim', { id });
  const taken = (await first('scholarQueue')).open.find((q: any) => q.id === id);
  assert.deepEqual([taken.assignedTo, taken.returnNote, taken.draft], ['sch7', null, null]);
});

test('an address nobody proved cannot become a scholar, and a deleted scholar leaves no contact details', async () => {
  const own = await owner();
  await getAuth().createUser({ uid: 'schfake', email: 'mufti@scholar.test', emailVerified: false }).catch(() => undefined);
  assert.deepEqual(await own('adminScholarSave', { email: 'mufti@scholar.test', name: 'X', title: 'Mufti', madhab: 'hanafi' }),
    { uid: null, invited: true }, 'only an invitation, for whoever proves the address');
  assert.equal((await getAuth().getUser('schfake')).customClaims?.scholar, undefined);
  assert.deepEqual(await (await user('schfake', {}))('expertJoin'), { expert: false, team: 'none', agent: false, addedBy: null });
  assert.equal((await db.doc('scholars/schfake').get()).exists, false);

  await scholar('sch9', 'hanafi');
  await own('adminDeleteMember', { uid: 'sch9', confirm: 'sch9', reason: 'Asked to leave' });
  const left = (await db.doc('scholars/sch9').get()).data()!;
  assert.deepEqual([left.active, left.email, left.institution, left.name], [false, undefined, undefined, 'Name sch9']);
});

test('an expert has a page of their own: who they are and their public answers, never their account', async () => {
  const member = await user('qx1', { approved: true });
  const own = await owner();
  const sch = await scholar('sch10', 'maliki', true);
  await own('adminScholarSave', {
    email: 'sch10@scholar.test', name: 'Name sch10', title: 'Mufti', madhab: 'maliki', institution: 'Darul Uloom X', trusted: true,
    about: 'Teaches fiqh.', languages: ['Hindi', 'Urdu', 'Hindi', ''], showInstitution: false,
  });
  assert.equal(await code((await user('qx0', {}))('qaExperts')), 'functions/permission-denied');
  const mine = (await member('qaExperts')).items.find((e: any) => e.name === 'Name sch10');
  assert.deepEqual([mine.title, mine.madhab, mine.languages], ['Mufti', 'maliki', ['Hindi', 'Urdu']]);
  assert.equal(JSON.stringify(mine).includes('sch10@'), false);
  assert.notEqual(mine.id, 'sch10', 'the account id stays with the server');

  const open = (await own('adminQaSeed', { category: 'nikah', madhab: 'maliki', text: QUESTION })).id;
  await sch('scholarAnswer', { id: open, body: BODY, references: REFS });
  const asker = await user('qx2', { approved: true });
  const secret = (await asker('qaAsk', { category: 'nikah', madhab: 'maliki', text: QUESTION, public: false })).id;
  await own('adminQaDecide', { id: secret, action: 'accept' });
  await sch('scholarAnswer', { id: secret, body: BODY, references: REFS });

  const page = await member('qaExpert', { id: mine.id });
  assert.deepEqual([page.about, page.institution, page.answered], ['Teaches fiqh.', '', 2]);
  assert.deepEqual(page.answers.map((a: any) => a.id), [open], 'a private answer is not on the page');
  assert.equal(page.answers[0].answer.expert, mine.id);
  assert.equal(JSON.stringify(page).includes('scholar.test'), false);

  // Where they studied shows only when they agreed; a field left out stays as it was.
  await own('adminScholarSave', { email: 'sch10@scholar.test', name: 'Name sch10', title: 'Mufti', madhab: 'maliki', institution: 'Darul Uloom X', showInstitution: true });
  const agreed = await member('qaExpert', { id: mine.id });
  assert.deepEqual([agreed.institution, agreed.about], ['Darul Uloom X', 'Teaches fiqh.']);

  // What they studied, where and when: shown with the same yes, and in one line for older builds.
  const form = { email: 'sch10@scholar.test', name: 'Name sch10', title: 'Mufti', madhab: 'maliki' };
  const studies = [{ course: 'Alim', place: 'Darul Uloom X', year: 2012 }, { course: 'Ifta', place: 'Nadwa', year: null }];
  assert.equal(await code(own('adminScholarSave', { ...form, studies: [{ course: 'Alim', place: '' }] })), 'functions/invalid-argument');
  await own('adminScholarSave', { ...form, studies, showInstitution: false });
  const kept = await member('qaExpert', { id: mine.id });
  assert.deepEqual([kept.studies, kept.institution], [[], ''], 'not shown without their yes');
  await own('adminScholarSave', { ...form, showInstitution: true });
  assert.deepEqual((await member('qaExpert', { id: mine.id })).studies, studies, 'studies left out stay as they were');
  // Where they work follows the same yes.
  const work = [{ role: 'Imam', place: 'Jama Masjid', from: 2016, to: null }];
  assert.equal(await code(own('adminScholarSave', { ...form, work: [{ role: 'Imam', place: '' }] })), 'functions/invalid-argument');
  await own('adminScholarSave', { ...form, work, showInstitution: false });
  assert.deepEqual((await member('qaExpert', { id: mine.id })).work, []);
  await own('adminScholarSave', { ...form, showInstitution: true });
  assert.deepEqual((await member('qaExpert', { id: mine.id })).work, work);
  await own('adminScholarSave', { ...form, studies, showInstitution: true });
  assert.equal((await member('qaExpert', { id: mine.id })).institution, 'Darul Uloom X, Nadwa');
  assert.deepEqual((await own('adminScholars')).scholars.find((s: any) => s.uid === 'sch10').studies, studies);

  await own('adminScholarSave', { email: 'sch10@scholar.test', name: 'Name sch10', title: 'Mufti', madhab: 'maliki', active: false });
  assert.equal(await code(member('qaExpert', { id: mine.id })), 'functions/not-found');
  assert.equal((await member('qaExperts')).items.some((e: any) => e.id === mine.id), false);
});

test('a legal question goes only to a legal expert, and an app that does not know about them never gets one', async () => {
  const member = await user('ql1', { approved: true });
  const own = await owner();
  const text = 'How do we register our nikah under the Special Marriage Act?';
  assert.equal(await code(member('qaAsk', { category: 'marriage_law', madhab: 'legal', text })), 'functions/failed-precondition', 'nobody to answer yet');

  await getAuth().createUser({ uid: 'law1', email: 'law1@scholar.test', emailVerified: true });
  const form = { email: 'law1@scholar.test', name: 'Name law1', title: 'Advocate', madhab: 'legal', trusted: true };
  assert.equal(await code(own('adminScholarSave', form)), 'functions/invalid-argument', 'the enrolment number is needed');
  assert.equal(await code(own('adminScholarSave', { ...form, title: 'Mufti', enrolment: 'D/1/2010', barCouncil: 'Delhi' })), 'functions/invalid-argument');
  await own('adminScholarSave', { ...form, enrolment: 'D/1/2010', barCouncil: 'Bar Council of Delhi', city: 'Delhi' });
  const law = await user('law1', { scholar: true });

  assert.equal(await code(member('qaAsk', { category: 'nikah', madhab: 'legal', text })), 'functions/invalid-argument', 'a fiqh topic is for a scholar');
  assert.equal(await code(member('qaAsk', { category: 'marriage_law', madhab: 'hanafi', text })), 'functions/invalid-argument');
  const { id } = await member('qaAsk', { category: 'marriage_law', madhab: 'legal', text });
  assert.equal(await code(own('adminQaDecide', { id, action: 'accept', madhab: 'hanafi' })), 'functions/invalid-argument', 'moving it needs a topic that fits');
  await own('adminQaDecide', { id, action: 'accept' });
  assert.equal((await own('adminQaQueue')).openByMadhab.legal, 1);
  assert.deepEqual((await law('scholarQueue')).open.map((q: any) => q.id), [id]);
  await law('scholarAnswer', { id, body: BODY, references: [{ type: 'law', source: 'Special Marriage Act, 1954', detail: 'Section 15' }] });

  const note = (await db.collection('accounts/ql1/notifications').where('type', '==', 'qa').get()).docs[0].data();
  assert.equal(note.body, 'A legal expert answered your question.');
  assert.equal((await member('qaList', {})).items.some((i: any) => i.id === id), false, 'an older app never gets one');
  assert.ok((await member('qaList', { legal: true })).items.some((i: any) => i.id === id));
  assert.deepEqual((await member('qaList', { madhab: 'legal' })).items.map((i: any) => i.id), [id]);

  const expert = (await member('qaExperts')).items.find((e: any) => e.madhab === 'legal');
  assert.equal(expert.answered, null, 'no count: advocates are not ranked');
  const page = await member('qaExpert', { id: expert.id });
  assert.deepEqual([page.enrolment, page.barCouncil, page.city], ['D/1/2010', 'Bar Council of Delhi', 'Delhi']);
});

test('a relationship advisor has a desk of their own, and an app that does not know them never sees one', async () => {
  const member = await user('qvadv', { approved: true });
  const own = await owner();
  const text = 'We argue about small things every week. How do we talk calmly?';
  assert.equal(await code(member('qaAsk', { category: 'conflict', madhab: 'advisor', text })), 'functions/failed-precondition', 'nobody to answer yet');

  await getAuth().createUser({ uid: 'adv1', email: 'adv1@scholar.test', emailVerified: true });
  const form = { email: 'adv1@scholar.test', name: 'Name adv1', title: 'Counsellor', madhab: 'advisor', trusted: true, city: 'Pune' };
  const studies = [{ course: 'MA Psychology', place: 'Jamia Millia Islamia', year: 2014 }];
  assert.equal(await code(own('adminScholarSave', form)), 'functions/invalid-argument', 'what they studied is needed');
  assert.equal(await code(own('adminScholarSave', { ...form, title: 'Mufti', studies })), 'functions/invalid-argument');
  await own('adminScholarSave', { ...form, studies, showInstitution: true });
  const advisor = await user('adv1', { scholar: true });

  assert.equal(await code(member('qaAsk', { category: 'nikah', madhab: 'advisor', text })), 'functions/invalid-argument');
  const { id } = await member('qaAsk', { category: 'conflict', madhab: 'advisor', text });
  await own('adminQaDecide', { id, action: 'accept' });
  assert.equal((await own('adminQaQueue')).openByMadhab.advisor, 1);
  await advisor('scholarAnswer', { id, body: BODY, references: [] });

  const note = (await db.collection('accounts/qvadv/notifications').where('type', '==', 'qa').get()).docs[0].data();
  assert.equal(note.body, 'A relationship advisor answered your question.');
  assert.equal((await member('qaList', { legal: true })).items.some((i: any) => i.id === id), false, 'build 17 never gets one');
  assert.ok((await member('qaList', { advisor: true })).items.some((i: any) => i.id === id));
  assert.equal((await member('qaExperts')).items.some((e: any) => e.madhab === 'advisor'), false);

  const expert = (await member('qaExperts', { advisor: true })).items.find((e: any) => e.madhab === 'advisor');
  assert.equal(expert.city, 'Pune');
  const page = await member('qaExpert', { id: expert.id });
  assert.deepEqual([page.studies, page.answers.map((a: any) => a.id)], [studies, [id]]);
});

/** Someone signing in to the app for the first time with an email they proved. */
async function firstSignIn(uid: string, email: string) {
  await getAuth().createUser({ uid, email, emailVerified: true });
  return user(uid, {});
}
const claimsOf = async (uid: string) => (await getAuth().getUser(uid)).customClaims ?? {};

test('the owner adds an expert by email alone, and their first sign-in in the app opens their desk', async () => {
  const own = await owner();
  const form = { email: 'New.Mufti@scholar.test', name: 'Name qinv1', title: 'Mufti', madhab: 'shafii', about: 'Teaches fiqh.', city: 'Pune' };
  assert.deepEqual(await own('adminScholarSave', form), { uid: null, invited: true });
  await own('adminScholarSave', { ...form, city: 'Delhi' });
  const waiting = (await own('adminScholars')).scholars.filter((s: any) => s.email === 'new.mufti@scholar.test');
  assert.deepEqual(waiting.map((s: any) => [s.uid, s.invited, s.city, s.answered]), [['', true, 'Delhi', 0]]);

  const stranger = await firstSignIn('qinv0', 'other@scholar.test');
  assert.deepEqual(await stranger('expertJoin'), { expert: false, team: 'none', agent: false, addedBy: null });
  const joined = await firstSignIn('qinv1', 'new.mufti@scholar.test');
  assert.equal(await code(joined('scholarQueue')), 'functions/permission-denied', 'not before the invitation is taken up');
  assert.deepEqual(await joined('expertJoin'), { expert: true, team: 'none', agent: false, addedBy: null });
  assert.deepEqual(await joined('expertJoin'), { expert: true, team: 'none', agent: false, addedBy: null }, 'asking twice changes nothing');
  assert.equal((await claimsOf('qinv1')).scholar, true);
  assert.equal((await db.doc('accounts/qinv1').get()).data()?.expert, true);

  const { me } = await (await user('qinv1', await claimsOf('qinv1')))('scholarQueue');
  assert.deepEqual([me.name, me.madhab, me.about, me.city, me.trusted, typeof me.since], ['Name qinv1', 'shafii', 'Teaches fiqh.', 'Delhi', false, 'number']);
  const after = (await own('adminScholars')).scholars.filter((s: any) => s.email === 'new.mufti@scholar.test');
  assert.deepEqual(after.map((s: any) => [s.uid, s.invited]), [['qinv1', false]], 'listed once');
  // Their account is not an empty one made by mistake, and they are not asked to finish a profile.
  assert.deepEqual(await joined('findMyAccount'), { found: false });
  assert.equal((await joined('exportMyData')).expertPage.name, 'Name qinv1');
});

test('an invitation can be taken back, and the admin website takes one up as well', async () => {
  const own = await owner();
  const form = { name: 'Name qinv2', title: 'Alim', madhab: 'maliki' };
  await own('adminScholarSave', { ...form, email: 'qinv2@scholar.test' });
  await own('adminScholarSave', { ...form, email: 'qinv2@scholar.test', active: false });
  assert.equal(await code(own('adminScholarSave', { ...form, email: 'qinv2@scholar.test', active: false })), 'functions/not-found');
  assert.deepEqual(await (await firstSignIn('qinv2', 'qinv2@scholar.test'))('expertJoin'), { expert: false, team: 'none', agent: false, addedBy: null });

  await own('adminScholarSave', { ...form, email: 'qinv3@scholar.test' });
  const session = await (await firstSignIn('qinv3', 'qinv3@scholar.test'))('adminSession');
  assert.deepEqual([session.role, session.scholar, session.promoted], ['none', true, true]);

  // Switched off: the app sees it on the account, and asking again does not open the desk.
  await own('adminScholarSave', { ...form, email: 'qinv3@scholar.test', active: false });
  assert.equal((await db.doc('accounts/qinv3').get()).data()?.expert, false);
  assert.deepEqual(await (await user('qinv3', {}))('expertJoin'), { expert: false, team: 'none', agent: false, addedBy: null });
});

test('an expert hears about a new question and what became of their answer, and never who asked', async () => {
  const own = await owner();
  const member = await user('qn1', { approved: true });
  const sch = await scholar('schn1', 'hanbali');
  await scholar('schn2', 'maliki');
  const off = 'schn3';
  await scholar(off, 'hanbali');
  await own('adminScholarSave', { email: `${off}@scholar.test`, name: 'Off', title: 'Mufti', madhab: 'hanbali', active: false });
  const news = async (uid: string) => (await db.collection(`accounts/${uid}/notifications`).where('type', '==', 'expert').get()).docs
    .map((d) => d.data()).sort((a, b) => a.createdAt.toMillis() - b.createdAt.toMillis());

  const { id } = await member('qaAsk', { category: 'nikah', madhab: 'hanbali', text: QUESTION });
  assert.equal((await news('schn1')).length, 0, 'nothing until the team lets it through');
  await own('adminQaDecide', { id, action: 'accept' });
  assert.deepEqual((await news('schn1')).map((n) => [n.title, n.deepLink]), [['A new question for you', `/expert/q/${id}`]]);
  assert.equal((await news('schn2')).length + (await news(off)).length, 0, 'not another desk, and nobody switched off');

  await sch('scholarClaim', { id });
  const taken = (await sch('scholarQueue')).open.find((q: any) => q.id === id);
  assert.equal(taken.dueAt - taken.assignedAt, 3 * 86400000);
  await sch('scholarAnswer', { id, body: BODY, references: REFS });
  await own('adminQaCheck', { id, action: 'return', note: 'Please add the page number.' });
  await sch('scholarAnswer', { id, body: BODY, references: REFS });
  await own('adminQaCheck', { id, action: 'publish' });
  await own('adminQaRemove', { id, reason: 'Checking the reference' });
  const all = await news('schn1');
  assert.deepEqual(all.map((n) => n.title),
    ['A new question for you', 'Your answer came back', 'Your answer is published', 'Your answer was taken down']);
  assert.equal(JSON.stringify(all).includes('qn1'), false);
});

test('the owner deletes an expert who is switched off, and their answers stay', async () => {
  const own = await owner();
  const team = await user('qdrev', { admin: true, reviewer: true });
  const member = await user('qd1', { approved: true });
  const sch = await scholar('schd1', 'maliki');
  // One member may ask only two a week.
  const ask = async (n: number) => {
    const { id } = await (await user(`qd-ask${n}`, { approved: true }))('qaAsk', { category: 'nikah', madhab: 'maliki', text: QUESTION, public: true });
    await own('adminQaDecide', { id, action: 'accept' });
    await sch('scholarClaim', { id });
    return id as string;
  };
  const answer = (id: string) => sch('scholarAnswer', { id, body: BODY, references: REFS });
  const [read, waits, bad, taken] = [await ask(1), await ask(2), await ask(3), await ask(4)];
  await Promise.all([answer(read), answer(waits), answer(bad)]);
  await own('adminQaCheck', { id: read, action: 'publish' });

  assert.equal(await code(own('adminScholarDelete', { uid: 'schd1' })), 'functions/failed-precondition', 'switched off first');
  const page = { email: 'schd1@scholar.test', name: 'Name schd1', title: 'Mufti', madhab: 'maliki' };
  await own('adminScholarSave', { ...page, active: false });
  assert.equal(await code(team('adminScholarDelete', { uid: 'schd1' })), 'functions/permission-denied', 'the owner alone');
  await own('adminScholarDelete', { uid: 'schd1' });
  assert.equal(await code(own('adminScholarDelete', { uid: 'schd1' })), 'functions/not-found');

  assert.equal((await own('adminScholars')).scholars.some((s: any) => s.uid === 'schd1'), false);
  assert.equal((await getAuth().getUser('schd1')).customClaims?.scholar, undefined, 'they cannot answer');
  assert.equal((await member('qaGet', { id: read })).answer.name, 'Name schd1', 'an answer members read stays');
  const free = (await db.doc(`qa/${taken}`).get()).data()!;
  assert.deepEqual([free.status, free.assignedTo], ['open', undefined], 'the others can take their question');

  // Answers the team had not read yet can still go either way, and never bring the entry back.
  await own('adminQaCheck', { id: waits, action: 'publish' });
  await own('adminQaCheck', { id: bad, action: 'return', note: 'Please add the page number.' });
  const back = (await db.doc(`qa/${bad}`).get()).data()!;
  assert.deepEqual([back.status, back.assignedTo, back.draft, back.answer], ['open', undefined, undefined, undefined]);
  assert.equal((await db.doc('scholars/schd1').get()).exists, false);
  await own('adminScholars');

  // Added again, they start new.
  await own('adminScholarSave', page);
  assert.equal((await getAuth().getUser('schd1')).customClaims?.scholar, true);
});
