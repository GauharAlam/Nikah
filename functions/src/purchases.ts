import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { onMessagePublished } from 'firebase-functions/v2/pubsub';
import { HttpsError, onCall, onRequest } from 'firebase-functions/v2/https';
import * as R from './rules';
import { accountRef, audit, db, ledger, limits, logEvent, mirrorPremium, notify, premiumNow, reviewerUid, stringArg, uidOf } from './shared';
import { appleSecrets, verifyWithStore } from './stores';

// The app ships on Android only for now, so Apple billing stays off and deploying
// needs no Apple secrets, nor Secret Manager. To turn it on, set the three
// secrets with `firebase functions:secrets:set`, then set APPLE_BILLING to true.
const APPLE_BILLING = false;
const STORE_SECRETS = APPLE_BILLING ? Object.values(appleSecrets()) : [];

async function storeConfig(): Promise<{ products: Record<string, R.Product>; packageName: string }> {
  const config = (await db.doc('config/app').get()).data();
  return {
    products: { ...R.DEFAULT_PRODUCTS, ...(config?.products ?? {}) },
    packageName: config?.appId ?? process.env.APP_ID ?? 'com.gauharalam.nikah',
  };
}

const purchaseRef = (platform: string, id: string) => db.doc(`purchases/${R.hashOf(`${platform}:${id}`)}`);

/** Grants a purchase once. A renewal is a new transaction with a new date. */
async function grant(uid: string, platform: string, token: string, product: R.Product, verified: R.VerifiedPurchase): Promise<void> {
  const ref = purchaseRef(platform, verified.transactionId);
  const lim = await limits();
  await db.runTransaction(async (tx) => {
    const [seenSnap, accSnap, profile] = await Promise.all([tx.get(ref), tx.get(accountRef(uid)), tx.get(db.doc(`profiles/${uid}`))]);
    const seen = seenSnap.data();
    if (seen && seen.uid !== uid) throw new HttpsError('permission-denied', 'This purchase belongs to another account.');
    if (seen) return;
    tx.set(ref, {
      uid, platform, productId: verified.productId, kind: product.kind, tokenHash: R.hashOf(token),
      state: 'active', expiresAt: verified.expiresAt ?? null, createdAt: FieldValue.serverTimestamp(),
    });
    const detail = { purchase: ref.id, kind: product.kind };
    if (product.kind === 'subscription') {
      const until = Timestamp.fromMillis(verified.expiresAt ?? 0);
      tx.set(accountRef(uid), { premiumUntil: until, plan: verified.productId }, { merge: true });
      mirrorPremium(tx, profile, until);
    } else if (product.kind === 'credits') {
      ledger(tx, uid, product.credits ?? 0, 'purchase', detail);
      tx.set(accountRef(uid), { purchasedCredits: FieldValue.increment(product.credits ?? 0) }, { merge: true });
    } else {
      const boost = R.grantBoost(accSnap.data() ?? {}, product, lim, new Date());
      if (!boost) throw new HttpsError('failed-precondition', 'This product cannot be granted.');
      ledger(tx, uid, product.amount ?? 0, 'purchase', detail);
      tx.set(accountRef(uid), boost, { merge: true });
    }
    notify(tx, uid, 'subscription', 'Purchase confirmed', 'Thank you. Your purchase is active.', '/home/premium');
    logEvent(tx, uid, 'purchase', undefined, { productId: verified.productId, kind: product.kind, platform });
  });
}

/** Takes back exactly what one purchase granted. Safe to run twice. */
async function revoke(platform: string, verified: R.VerifiedPurchase): Promise<void> {
  const ref = purchaseRef(platform, verified.transactionId);
  const [{ products }, lim] = await Promise.all([storeConfig(), limits()]);
  await db.runTransaction(async (tx) => {
    const p = (await tx.get(ref)).data();
    if (!p || p.state === 'refunded') return;
    const product: R.Product = products[p.productId] ?? { kind: p.kind };
    const acc = (await tx.get(accountRef(p.uid))).data() ?? {};
    const profile = await tx.get(db.doc(`profiles/${p.uid}`));
    tx.update(ref, { state: 'refunded', refundedAt: FieldValue.serverTimestamp() });
    const detail = { purchase: ref.id, kind: p.kind };
    if (p.kind === 'subscription') {
      const now = Timestamp.now();
      tx.set(accountRef(p.uid), { premiumUntil: now }, { merge: true });
      mirrorPremium(tx, profile, now);
    } else if (p.kind === 'credits') {
      const credits = product.credits ?? 0;
      ledger(tx, p.uid, -credits, 'refund', detail);
      tx.set(accountRef(p.uid), { purchasedCredits: FieldValue.increment(-credits) }, { merge: true });
    } else {
      // The ledger records the refund even when the boost has already lapsed.
      ledger(tx, p.uid, -(product.amount ?? 0), 'refund', detail);
      const boost = R.revokeBoost(acc, product, lim, new Date());
      if (boost) tx.set(accountRef(p.uid), boost, { merge: true });
    }
    notify(tx, p.uid, 'subscription', 'Purchase refunded', 'A purchase was refunded by the store.', '/home/premium');
    logEvent(tx, p.uid, 'purchase_refunded', undefined, { productId: p.productId, kind: p.kind });
  });
}

async function lookUp(platform: string, token: string, productId: string) {
  if (platform === 'ios' && !APPLE_BILLING) {
    throw new HttpsError('failed-precondition', 'Purchases are not available on this platform.');
  }
  const { products, packageName } = await storeConfig();
  const product = products[productId];
  if (!product) throw new HttpsError('invalid-argument', 'Unknown product.');
  const verified = await verifyWithStore({
    platform: platform === 'ios' ? 'ios' : 'android', token, productId,
    subscription: product.kind === 'subscription', packageName,
  });
  return { product, verified };
}

const millisOf = (t: unknown): number | undefined =>
  t instanceof Timestamp ? t.toMillis() : undefined;

/**
 * The member's credit wallet: this month's allowance and what is used of it,
 * the bought and earned balance, and the history, newest first. Names are not
 * sent: the app shows the profiles it may already see.
 */
export const walletHistory = onCall(async (req) => {
  const uid = uidOf(req);
  const [lim, acc, ledgerSnap, sent] = await Promise.all([
    limits(),
    accountRef(uid).get(),
    db.collection('creditLedger').where('uid', '==', uid).get(),
    db.collection('contactRequests').where('from', '==', uid).get(),
  ]);
  const a = acc.data() ?? {};
  const month = R.monthKey(new Date());
  const premium = premiumNow(a);
  const entries = R.walletEntries(
    ledgerSnap.docs.map((d) => {
      const x = d.data();
      return { at: millisOf(x.createdAt) ?? 0, delta: Number(x.delta) || 0, reason: String(x.reason ?? ''), kind: x.kind };
    }),
    sent.docs.map((d) => {
      const x = d.data();
      return {
        at: millisOf(x.createdAt) ?? 0, to: String(x.to ?? ''), status: String(x.status ?? ''), creditSource: x.creditSource,
        refunded: x.refunded === true ? true : undefined, refundedAt: millisOf(x.refundedAt), respondedAt: millisOf(x.respondedAt),
      };
    }),
  );
  return {
    premium,
    allowance: R.monthlyAllowance(lim, premium),
    freeAllowance: lim.monthlyContactCredits,
    premiumAllowance: R.monthlyAllowance(lim, true),
    monthlyUsed: R.countFor(a.creditMonth, a.creditsSpent, month),
    wallet: Math.max(0, a.purchasedCredits ?? 0),
    entries,
  };
});

export const validatePurchase = onCall({ secrets: STORE_SECRETS }, async (req) => {
  const uid = uidOf(req);
  const productId = stringArg(req.data?.productId, 'productId');
  const platform = stringArg(req.data?.platform, 'platform');
  const token = stringArg(req.data?.token, 'token', 8000);
  const { product, verified } = await lookUp(platform, token, productId);
  const problem = R.purchaseProblem(productId, verified, Date.now());
  if (problem) throw new HttpsError('permission-denied', problem);
  await grant(uid, platform, token, product, verified!);
  return { ok: true };
});

/** Re-reads a purchase from the store. For support, and used by store webhooks. */
export const refreshPurchase = onCall({ secrets: STORE_SECRETS }, async (req) => {
  const reviewer = reviewerUid(req);
  const platform = stringArg(req.data?.platform, 'platform');
  const token = stringArg(req.data?.token, 'token', 8000);
  const productId = stringArg(req.data?.productId, 'productId');
  const { verified } = await lookUp(platform, token, productId);
  if (verified?.state === 'refunded') await revoke(platform, verified);
  const batch = db.batch();
  audit(batch, reviewer, 'purchase_refreshed', R.hashOf(token));
  await batch.commit();
  return { state: verified?.state ?? 'unknown' };
});

/** Google Play notifications arrive through the Pub/Sub topic set in Play Console. */
export const onPlayNotification = onMessagePublished({ topic: 'play-notifications', secrets: STORE_SECRETS }, async (event) => {
  const n = event.data.message.json as {
    subscriptionNotification?: { purchaseToken: string; subscriptionId: string };
    voidedPurchaseNotification?: { purchaseToken: string; orderId: string; productType: number };
  };
  if (n.voidedPurchaseNotification) {
    const { orderId } = n.voidedPurchaseNotification;
    await revoke('android', { transactionId: orderId, productId: '', state: 'refunded' });
    return;
  }
  const sub = n.subscriptionNotification;
  if (!sub) return;
  const { verified, product } = await lookUp('android', sub.purchaseToken, sub.subscriptionId);
  const owner = await db.collection('purchases').where('tokenHash', '==', R.hashOf(sub.purchaseToken)).limit(1).get();
  const uid = owner.docs[0]?.data().uid as string | undefined;
  if (uid && verified && !R.purchaseProblem(sub.subscriptionId, verified, Date.now())) {
    await grant(uid, 'android', sub.purchaseToken, product, verified);
  }
});

/**
 * App Store Server Notifications. The payload is only a hint: the transaction is
 * read back from Apple, so a forged request can change nothing.
 */
export const onAppStoreNotification = onRequest({ secrets: STORE_SECRETS, maxInstances: 1 }, async (req, res) => {
  // Open to the whole internet, so it does nothing at all while the app is not on the App Store.
  if (!APPLE_BILLING) {
    res.status(404).end();
    return;
  }
  try {
    const part = (jws: string) => JSON.parse(Buffer.from(jws.split('.')[1], 'base64url').toString());
    const signed: string | undefined = part(req.body.signedPayload).data?.signedTransactionInfo;
    if (signed) {
      const { transactionId, productId } = part(signed) as { transactionId: string; productId: string };
      const { verified } = await lookUp('ios', transactionId, productId);
      if (verified?.state === 'refunded') await revoke('ios', verified);
    }
    res.status(200).send('ok');
  } catch {
    res.status(400).send('bad request');
  }
});
