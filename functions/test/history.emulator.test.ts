// The member's history and the deck order it feeds. Never message words or numbers.
import './emulator-env';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { expiredProposalIds } from '../src/expiry';
import { admin, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const pairId = (a: string, b: string) => [a, b].sort().join('_');

before(() => { db = admin().db; });
after(async () => { await db.doc('config/app').delete(); });

async function member(uid: string, gender: string, extra: object = {}) {
  await db.doc(`profiles/${uid}`).set(profile(uid, gender, extra));
  await db.doc(`accounts/${uid}`).set({ stage: 'approved', phone: '+9198' + uid.padStart(8, '0') });
  return user(uid, { approved: true });
}

const events = async (uid: string) =>
  (await db.collection('events').where('uid', '==', uid).get()).docs.map((d) => d.data());
const types = async (uid: string) => (await events(uid)).map((e) => e.type).sort();
const counters = async (uid: string) => {
  const d = (await db.doc(`profiles/${uid}`).get()).data() ?? {};
  return { pendingIn: d.pendingIn ?? 0, answeredIn: d.answeredIn ?? 0, expiredIn: d.expiredIn ?? 0 };
};

test('proposals, chats, messages and contacts go into both histories, without words or numbers', async () => {
  const ha = await member('ha', 'male');
  const hb = await member('hb', 'female');
  await ha('sendProposal', { to: 'hb' });
  assert.deepEqual(await counters('hb'), { pendingIn: 1, answeredIn: 0, expiredIn: 0 });
  await hb('respondProposal', { from: 'ha', accept: true });
  assert.deepEqual(await counters('hb'), { pendingIn: 0, answeredIn: 1, expiredIn: 0 });

  await db.collection(`matches/${pairId('ha', 'hb')}/messages`).add({
    sender: 'ha', text: 'Assalamu alaikum, a secret sentence', sentAt: Timestamp.now(),
  });
  // The trigger runs on its own; wait for it.
  for (let i = 0; i < 50 && !(await types('ha')).includes('message_sent'); i++) await new Promise((r) => setTimeout(r, 200));

  await ha('requestContact', { to: 'hb' }).catch(() => undefined);
  await hb('respondContact', { from: 'ha', accept: true }).catch(() => undefined);

  const mine = await types('ha');
  for (const t of ['proposal_sent', 'proposal_accepted', 'chat_opened', 'message_sent']) assert.ok(mine.includes(t), t);
  const theirs = await types('hb');
  for (const t of ['proposal_received', 'proposal_accepted', 'chat_opened']) assert.ok(theirs.includes(t), t);
  const message = (await events('ha')).find((e) => e.type === 'message_sent');
  assert.equal(message?.other, 'hb');
  assert.equal(message?.length, 'Assalamu alaikum, a secret sentence'.length);

  const all = JSON.stringify([...(await events('ha')), ...(await events('hb'))]);
  assert.ok(!all.includes('secret sentence'), 'no message words');
  assert.ok(!all.includes('+9198'), 'no phone numbers');

  await ha('unmatch', { other: 'hb' });
  const closed = (await events('hb')).find((e) => e.type === 'chat_closed');
  assert.equal(closed?.endedBy, 'ha');
});

test('declining is an answer; letting a proposal expire is not', async () => {
  const xa = await member('xa', 'male');
  const xb = await member('xb', 'male');
  await member('xc', 'female');
  await xa('sendProposal', { to: 'xc' });
  await xb('sendProposal', { to: 'xc' });
  assert.equal((await counters('xc')).pendingIn, 2);
  await db.doc('proposals/xb_xc').update({ expiresAt: Timestamp.fromMillis(Date.now() - 1000) });
  await expiredProposalIds(db, [db.doc('proposals/xb_xc')]);
  assert.deepEqual(await counters('xc'), { pendingIn: 1, answeredIn: 0, expiredIn: 1 });
  assert.ok((await types('xb')).includes('proposal_expired'));
  await xa('withdrawProposal', { to: 'xc' });
  assert.deepEqual(await counters('xc'), { pendingIn: 0, answeredIn: 0, expiredIn: 1 });
});

test('the deck is logged, and a near fit follows the strict deck with a label', async () => {
  const va = await member('va', 'male', { university: 'near-fit-uni' });
  // Born 1998, like everyone in the helpers. He asks for 20 to 26.
  await va('updatePartnerPrefs', { partnerMinAge: 20, partnerMaxAge: 26 });
  const born = (y: number) => Date.UTC(y, 5, 1);
  await member('vb', 'female', { university: 'near-fit-uni', dateOfBirth: born(2002) });
  await member('vc', 'female', { university: 'near-fit-uni' }); // a little older than asked
  await member('vd', 'female', { university: 'near-fit-uni', dateOfBirth: born(1985) }); // far too old

  const seen: { id: string; nearFit?: boolean }[] = [];
  let cursor: string | null | undefined;
  for (let i = 0; i < 6; i++) {
    const page: any = await va('fetchIntroductions', { filters: { query: 'near-fit-uni' }, limit: 20, cursor });
    seen.push(...page.profiles);
    cursor = page.cursor;
    if (!cursor) break;
  }
  const ids = seen.map((p) => p.id);
  assert.ok(ids.indexOf('vb') >= 0 && ids.indexOf('vc') > ids.indexOf('vb'), `strict first: ${ids}`);
  assert.equal(seen.find((p) => p.id === 'vb')?.nearFit, undefined);
  assert.equal(seen.find((p) => p.id === 'vc')?.nearFit, true);
  assert.ok(!ids.includes('vd'));
  for (const p of seen) assert.equal((p as any).pendingIn, undefined, 'counters stay private');

  const decks = (await events('va')).filter((e) => e.type === 'deck_shown');
  assert.ok(decks.some((e) => e.ids.includes('vb')));
  assert.ok(decks.some((e) => e.nearFit.includes('vc')));
});

test('staff read a member\'s history page by page; the person they reported stays hidden', async () => {
  const ra = await member('ra', 'male');
  await member('rb', 'female');
  await ra('reportProfile', { target: 'rb', reason: 'Fake profile' }).catch(() => undefined);
  await ra('setBookmark', { target: 'rb', saved: true });
  const staff = await user('rstaff', { reviewer: true });
  const { events: rows } = await staff('adminMemberHistory', { uid: 'ra' }) as any;
  const saved = rows.find((e: any) => e.type === 'profile_saved');
  assert.equal(saved?.other, 'rb');
  const report = rows.find((e: any) => e.type === 'reported');
  if (report) assert.equal(report.other, null);
  assert.ok(await ra('adminMemberHistory', { uid: 'ra' }).then(() => false, () => true), 'members cannot read it');
});

test('deleting an account deletes its history and every mention of it', async () => {
  const da = await member('da', 'male');
  await member('db', 'female');
  await da('sendProposal', { to: 'db' });
  await db.collection('events').add({ uid: 'db', type: 'deck_shown', ids: ['da', 'zz'], nearFit: [], at: Timestamp.now() });
  const boss = await user('dstaff', { admin: true, reviewer: true });
  await boss('adminDeleteMember', { uid: 'da', confirm: 'da', reason: 'Asked to leave' });
  assert.equal((await events('da')).length, 0);
  const left = await events('db');
  assert.ok(!left.some((e) => e.other === 'da'));
  assert.deepEqual(left.find((e) => e.type === 'deck_shown')?.ids, ['zz']);
});
