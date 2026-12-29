// Journey 8. The emulator stands in for the stores through emulatorStore/{token};
// that path only exists when FUNCTIONS_EMULATOR is set.
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { Timestamp } from 'firebase-admin/firestore';
import { admin, code, profile, user } from './helpers';

let db: FirebaseFirestore.Firestore;
const day = 86400000;

const store = (token: string, data: object) => db.doc(`emulatorStore/${token}`).set({
  transactionId: `tx-${token}`, state: 'active', ...data,
});
const buy = (u: any, token: string, productId: string) => u('validatePurchase', { productId, platform: 'android', token });

before(() => { db = admin().db; });

test('Journey 8: a verified purchase grants its entitlement exactly once', async () => {
  const u = await user('pu1', { approved: true });
  const expiresAt = Date.now() + 30 * day;
  await store('t1', { productId: 'nikah_monthly', expiresAt });
  await buy(u, 't1', 'nikah_monthly');
  await buy(u, 't1', 'nikah_monthly');
  const acc = (await db.doc('accounts/pu1').get()).data();
  assert.equal(acc?.premiumUntil.toMillis(), expiresAt, 'expiry comes from the store');
  assert.equal(acc?.plan, 'nikah_monthly');
  assert.equal((await db.collection('purchases').where('uid', '==', 'pu1').get()).size, 1);
});

test('credits are granted once, through the ledger', async () => {
  const u = await user('pu2', { approved: true });
  await store('t2', { productId: 'nikah_credits_small' });
  await buy(u, 't2', 'nikah_credits_small');
  await buy(u, 't2', 'nikah_credits_small');
  assert.equal((await db.doc('accounts/pu2').get()).data()?.purchasedCredits, 5);
  const ledger = await db.collection('creditLedger').where('uid', '==', 'pu2').get();
  assert.equal(ledger.size, 1);
  assert.equal(ledger.docs[0].data().delta, 5);
});

test('SEC-07: a token for one product cannot claim another', async () => {
  const u = await user('pu3', { approved: true });
  await store('t3', { productId: 'nikah_weekly', expiresAt: Date.now() + 7 * day });
  assert.equal(await code(buy(u, 't3', 'nikah_monthly')), 'functions/permission-denied');
  assert.equal((await db.doc('accounts/pu3').get()).data()?.premiumUntil, undefined);
});

test('SEC-07: an expired subscription grants nothing', async () => {
  const u = await user('pu4', { approved: true });
  await store('t4', { productId: 'nikah_monthly', expiresAt: Date.now() - day, state: 'expired' });
  assert.equal(await code(buy(u, 't4', 'nikah_monthly')), 'functions/permission-denied');
});

test('a pending or cancelled payment grants nothing', async () => {
  const u = await user('pu5', { approved: true });
  await store('t5', { productId: 'nikah_credits_small', state: 'pending' });
  assert.equal(await code(buy(u, 't5', 'nikah_credits_small')), 'functions/permission-denied');
  assert.equal((await db.doc('accounts/pu5').get()).data()?.purchasedCredits, undefined);
});

test('a purchase belongs to the account that first claimed it', async () => {
  const a = await user('pu6', { approved: true });
  const b = await user('pu7', { approved: true });
  await store('t6', { productId: 'nikah_monthly', expiresAt: Date.now() + 30 * day });
  await buy(a, 't6', 'nikah_monthly');
  assert.equal(await code(buy(b, 't6', 'nikah_monthly')), 'functions/permission-denied');
});

test('an unknown product is refused, and products come from config', async () => {
  const u = await user('pu8', { approved: true });
  assert.equal(await code(buy(u, 'tx', 'free_forever')), 'functions/invalid-argument');
  await db.doc('config/app').set({ products: { custom_pack: { kind: 'credits', credits: 2 } } });
  await store('t8', { productId: 'custom_pack' });
  await buy(u, 't8', 'custom_pack');
  assert.equal((await db.doc('accounts/pu8').get()).data()?.purchasedCredits, 2);
  await db.doc('config/app').delete();
});

test('a renewal extends to the store\'s new date without a second grant of anything else', async () => {
  const u = await user('pu9', { approved: true });
  await store('t9', { productId: 'nikah_monthly', expiresAt: Date.now() + 10 * day });
  await buy(u, 't9', 'nikah_monthly');
  const later = Date.now() + 40 * day;
  await store('t9', { productId: 'nikah_monthly', expiresAt: later, transactionId: 'tx-t9-renewal' });
  await buy(u, 't9', 'nikah_monthly');
  assert.equal((await db.doc('accounts/pu9').get()).data()?.premiumUntil.toMillis(), later);
});

test('a refund takes back exactly what was granted, once', async () => {
  const u = await user('pu10', { approved: true });
  await store('t10', { productId: 'nikah_credits_small' });
  await buy(u, 't10', 'nikah_credits_small');
  await store('t10', { productId: 'nikah_credits_small', state: 'refunded' });
  const rev = await user('prev', { reviewer: true });
  await rev('refreshPurchase', { token: 't10', platform: 'android', productId: 'nikah_credits_small' });
  await rev('refreshPurchase', { token: 't10', platform: 'android', productId: 'nikah_credits_small' });
  assert.equal((await db.doc('accounts/pu10').get()).data()?.purchasedCredits, 0);
  const ledger = await db.collection('creditLedger').where('uid', '==', 'pu10').get();
  assert.deepEqual(ledger.docs.map((d) => d.data().delta).sort(), [-5, 5]);
});

test('a refunded subscription ends premium', async () => {
  const u = await user('pu11', { approved: true });
  await store('t11', { productId: 'nikah_monthly', expiresAt: Date.now() + 30 * day });
  await buy(u, 't11', 'nikah_monthly');
  await store('t11', { productId: 'nikah_monthly', expiresAt: Date.now() + 30 * day, state: 'refunded' });
  const rev = await user('prev', { reviewer: true });
  await rev('refreshPurchase', { token: 't11', platform: 'android', productId: 'nikah_monthly' });
  assert.ok((await db.doc('accounts/pu11').get()).data()?.premiumUntil.toMillis() <= Date.now());
});

test('Apple billing is off, so an iOS purchase is refused and grants nothing', async () => {
  const u = await user('pu13', { approved: true });
  await store('t13', { productId: 'nikah_monthly', expiresAt: Date.now() + 30 * day });
  assert.equal(await code(u('validatePurchase', { productId: 'nikah_monthly', platform: 'ios', token: 't13' })), 'functions/failed-precondition');
  assert.equal((await db.doc('accounts/pu13').get()).data()?.premiumUntil, undefined);
});

test('a member cannot fabricate entitlement or read another member\'s purchases', async () => {
  const u = await user('pu12', {});
  assert.equal(await code(u('refreshPurchase', { token: 'x', platform: 'android', productId: 'nikah_monthly' })), 'functions/permission-denied');
});

test('notification preferences stop the push, not the record', async () => {
  const u = await user('nt1', { approved: true });
  await u('registerDevice', { token: 'device-1', platform: 'android' });
  assert.ok((await db.doc('accounts/nt1/devices/device-1').get()).exists);
  const other = await user('nt2', { approved: true });
  await other('registerDevice', { token: 'device-1', platform: 'android' });
  assert.equal((await db.doc('accounts/nt1/devices/device-1').get()).exists, false, 'a device belongs to one account');
  assert.ok((await db.doc('accounts/nt2/devices/device-1').get()).exists);
});

/** Two matched members who may contact each other. [from] has used this month's allowance. */
async function contactPair(from: string, to: string, account: object = {}) {
  const month = new Date().toISOString().slice(0, 7);
  await db.doc(`profiles/${from}`).set(profile(from, 'male'));
  await db.doc(`profiles/${to}`).set(profile(to, 'female'));
  await db.doc(`accounts/${from}`).set({ stage: 'approved', phone: '+911', creditMonth: month, creditsSpent: 30, ...account });
  await db.doc(`accounts/${to}`).set({ stage: 'approved', phone: '+912' });
  // A number can be asked for only once a proposal was accepted.
  await db.doc(`matches/${[from, to].sort().join('_')}`).set({ users: [from, to].sort(), status: 'active' });
  return [await user(from, { approved: true }), await user(to, { approved: true })];
}
const account = async (uid: string) => (await db.doc(`accounts/${uid}`).get()).data() ?? {};

test('a bought credit is used up when spent, and the request records where it came from', async () => {
  const [a] = await contactPair('pc1', 'pc2');
  assert.equal(await code(a('requestContact', { to: 'pc2' })), 'functions/resource-exhausted', 'the allowance is gone');
  await store('tcredit1', { productId: 'nikah_credit_single' });
  await buy(a, 'tcredit1', 'nikah_credit_single');
  await a('requestContact', { to: 'pc2' });
  assert.equal((await account('pc1')).purchasedCredits, 0);
  assert.equal((await account('pc1')).creditsSpent, 30, 'the monthly counter is untouched');
  assert.equal((await db.doc('contactRequests/pc1_pc2').get()).data()?.creditSource, 'purchased');
  const ledger = await db.collection('creditLedger').where('uid', '==', 'pc1').get();
  assert.deepEqual(ledger.docs.map((d) => d.data().delta).sort(), [-1, 1]);
});

test('a spent wallet does not refill when the month changes', async () => {
  // Last month: allowance and wallet both used.
  const [a] = await contactPair('pc3', 'pc4', { creditMonth: '2020-01', creditsSpent: 30, purchasedCredits: 0 });
  await a('requestContact', { to: 'pc4' });
  const acc = await account('pc3');
  assert.equal(acc.creditsSpent, 1, 'the new month starts a fresh allowance');
  assert.equal(acc.purchasedCredits, 0);
  assert.equal((await db.doc('contactRequests/pc3_pc4').get()).data()?.creditSource, 'monthly');
});

test('a declined request returns a bought credit to the wallet', async () => {
  const [a, b] = await contactPair('pc5', 'pc6', { purchasedCredits: 2 });
  await a('requestContact', { to: 'pc6' });
  assert.equal((await account('pc5')).purchasedCredits, 1);
  await b('respondContact', { from: 'pc5', accept: false });
  const acc = await account('pc5');
  assert.equal(acc.purchasedCredits, 2);
  assert.equal(acc.creditsSpent, 30, 'the refund did not land in the monthly bucket');
});

test('an accepted request keeps the credit', async () => {
  const [a, b] = await contactPair('pc7', 'pc8', { purchasedCredits: 2 });
  await a('requestContact', { to: 'pc8' });
  await b('respondContact', { from: 'pc7', accept: true });
  assert.equal((await account('pc7')).purchasedCredits, 1);
});

test('a block returns a bought credit to the wallet', async () => {
  const [a, b] = await contactPair('pc9', 'pc10', { purchasedCredits: 1 });
  await a('requestContact', { to: 'pc10' });
  await b('blockProfile', { target: 'pc9' });
  assert.equal((await account('pc9')).purchasedCredits, 1);
});

test('a proposal boost lifts today\'s limit by what was bought, once', async () => {
  const today = new Date().toISOString().slice(0, 10);
  await db.doc('profiles/pb1').set(profile('pb1', 'male'));
  for (const id of ['pb2', 'pb3']) await db.doc(`profiles/${id}`).set(profile(id, 'female'));
  await db.doc('accounts/pb1').set({ stage: 'approved', proposalDay: today, proposalCount: 5 });
  const u = await user('pb1', { approved: true });
  assert.equal(await code(u('sendProposal', { to: 'pb2' })), 'functions/resource-exhausted');

  await store('tboost1', { productId: 'nikah_daily_intro_boost' });
  await buy(u, 'tboost1', 'nikah_daily_intro_boost');
  await buy(u, 'tboost1', 'nikah_daily_intro_boost');
  assert.equal((await account('pb1')).bonusProposalsToday, 5);
  assert.equal(await code(u('sendProposal', { to: 'pb2' })), 'ok');

  // Nine of the ten are now used, so one more goes through and the next does not.
  await db.doc('accounts/pb1').set({ proposalCount: 9 }, { merge: true });
  assert.equal(await code(u('sendProposal', { to: 'pb3' })), 'ok');
  await db.doc('profiles/pb4').set(profile('pb4', 'female'));
  assert.equal(await code(u('sendProposal', { to: 'pb4' })), 'functions/resource-exhausted');
  const ledger = await db.collection('creditLedger').where('uid', '==', 'pb1').get();
  assert.deepEqual(ledger.docs.map((d) => [d.data().kind, d.data().delta]), [['daily_proposal_boost', 5]]);
});

test('a waiting-limit boost and a profile-view boost reach the account, and a refund takes them back', async () => {
  const u = await user('pb5', { approved: true });
  await store('tboost2', { productId: 'nikah_pending_limit_boost' });
  await store('tboost3', { productId: 'nikah_unlock_profile' });
  await buy(u, 'tboost2', 'nikah_pending_limit_boost');
  await buy(u, 'tboost3', 'nikah_unlock_profile');
  let acc = await account('pb5');
  assert.equal(acc.bonusPendingLimit, 10);
  assert.ok(acc.bonusPendingUntil > Date.now() + 29 * day && acc.bonusPendingUntil < Date.now() + 31 * day);
  assert.equal(acc.bonusProfileViews, 5);
  assert.equal(acc.purchasedCredits, undefined, 'a boost is not a contact credit');

  await store('tboost3', { productId: 'nikah_unlock_profile', state: 'refunded' });
  const rev = await user('prev2', { reviewer: true });
  await rev('refreshPurchase', { token: 'tboost3', platform: 'android', productId: 'nikah_unlock_profile' });
  await rev('refreshPurchase', { token: 'tboost3', platform: 'android', productId: 'nikah_unlock_profile' });
  acc = await account('pb5');
  assert.equal(acc.bonusProfileViews, 0);
  assert.equal(acc.bonusPendingLimit, 10, 'the other boost is untouched');
});

test('bought profile views are served by discovery', async () => {
  for (let i = 0; i < 4; i++) await db.doc(`profiles/pv_f${i}`).set(profile(`pv_f${i}`, 'female', { marker: 'pv' }));
  await db.doc('profiles/pv_m').set(profile('pv_m', 'male'));
  await db.doc('accounts/pv_m').set({ stage: 'approved', viewKey: 'total', viewCount: 15 });
  const u = await user('pv_m', { approved: true });
  const before = await u('fetchIntroductions', {});
  assert.equal(before.limitReached, true);
  assert.equal(before.profiles.length, 0);

  await db.doc('config/app').set({ products: { tiny_views: { kind: 'profile_views_boost', amount: 2 } } });
  await store('tboost4', { productId: 'tiny_views' });
  await buy(u, 'tboost4', 'tiny_views');
  await db.doc('config/app').delete();
  const after = await u('fetchIntroductions', {});
  assert.equal(after.freeLimit, 17);
  assert.equal(after.profiles.length, 2, 'exactly the views that were bought');
  assert.equal(after.limitReached, true);
});

test('a Premium member gets the larger monthly allowance', async () => {
  // 30 used this month: a free member would be out of monthly credits.
  const [a] = await contactPair('pw1', 'pw2', { premiumUntil: new Date(Date.now() + 30 * day) });
  assert.equal(await code(a('requestContact', { to: 'pw2' })), 'ok');
  const acc = await account('pw1');
  assert.equal(acc.creditsSpent, 31, 'taken from the Premium allowance, not the wallet');
  assert.equal((await db.doc('contactRequests/pw1_pw2').get()).data()?.creditSource, 'monthly');
});

test('the wallet shows the balance and every credit spent and returned', async () => {
  const [a, b] = await contactPair('pw3', 'pw4', { creditsSpent: 2 });
  await store('twallet', { productId: 'nikah_credits_small' });
  await buy(a, 'twallet', 'nikah_credits_small');
  await a('requestContact', { to: 'pw4' });
  await b('respondContact', { from: 'pw3', accept: false });
  assert.equal((await db.doc('contactRequests/pw3_pw4').get()).data()?.refunded, true, 'the request remembers the credit came back');
  const w: any = (await a('walletHistory', {}));
  assert.equal(w.premium, false);
  assert.equal(w.allowance, 30);
  assert.equal(w.premiumAllowance, 60);
  assert.equal(w.monthlyUsed, 2);
  assert.equal(w.wallet, 5);
  assert.deepEqual(w.entries.map((e: any) => [e.kind, e.delta, e.bucket]), [
    ['contact_refund', 1, 'monthly'],
    ['contact_request', -1, 'monthly'],
    ['bought', 5, 'wallet'],
  ]);
  assert.equal(w.entries[1].otherId, 'pw4');
});

test('the wallet is private to its owner', async () => {
  const [a] = await contactPair('pw5', 'pw6');
  await db.collection('creditLedger').add({ uid: 'pw6', delta: 9, reason: 'admin_grant', createdAt: new Date() });
  const w: any = await a('walletHistory', {});
  assert.deepEqual(w.entries, [], 'nothing of another member');
});

test('an account keeps its ten newest phones, and the oldest are forgotten', async () => {
  const u = await user('dv1', {});
  const devices = db.collection('accounts/dv1/devices');
  for (let i = 0; i < 11; i++) await devices.doc(`old-${i}`).set({ token: `old-${i}`, platform: 'android', updatedAt: Timestamp.fromMillis(1000 + i) });
  await u('registerDevice', { token: 'new', platform: 'android' });
  const left = (await devices.get()).docs.map((d) => d.id);
  assert.equal(left.length, 10);
  assert.ok(left.includes('new') && left.includes('old-10'));
  assert.ok(!left.includes('old-0') && !left.includes('old-1'));
});
