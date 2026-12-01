import { createPrivateKey, createSign } from 'node:crypto';
import { defineSecret } from 'firebase-functions/params';
import type { StoreState, VerifiedPurchase } from './rules';
import { db } from './shared';

// Talks to Apple and Google. Everything that decides what a purchase is worth
// lives in rules.ts, so it can be tested without a store.

// Declared on first use, not when this file loads. A declared secret must exist
// in Secret Manager before any deploy, so declaring these while Apple billing is
// off would block an Android-only project. See the note in purchases.ts.
type Secret = ReturnType<typeof defineSecret>;
let apple: { keyId: Secret; issuerId: Secret; privateKey: Secret } | undefined;

export function appleSecrets(): { keyId: Secret; issuerId: Secret; privateKey: Secret } {
  apple ??= {
    keyId: defineSecret('APPLE_KEY_ID'),
    issuerId: defineSecret('APPLE_ISSUER_ID'),
    privateKey: defineSecret('APPLE_PRIVATE_KEY'),
  };
  return apple;
}

function appleToken(bundleId: string): string {
  const b64 = (v: unknown) => Buffer.from(JSON.stringify(v)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const { keyId, issuerId, privateKey } = appleSecrets();
  const head = b64({ alg: 'ES256', kid: keyId.value(), typ: 'JWT' });
  const body = b64({ iss: issuerId.value(), iat: now, exp: now + 300, aud: 'appstoreconnect-v1', bid: bundleId });
  const signature = createSign('SHA256').update(`${head}.${body}`)
    .sign({ key: createPrivateKey(privateKey.value()), dsaEncoding: 'ieee-p1363' }, 'base64url');
  return `${head}.${body}.${signature}`;
}

async function appleTransaction(transactionId: string, bundleId: string): Promise<VerifiedPurchase | null> {
  const headers = { Authorization: `Bearer ${appleToken(bundleId)}` };
  for (const host of ['api.storekit.itunes.apple.com', 'api.storekit-sandbox.itunes.apple.com']) {
    const res = await fetch(`https://${host}/inApps/v1/transactions/${encodeURIComponent(transactionId)}`, { headers });
    if (res.status === 404) continue;
    if (!res.ok) throw new Error(`Apple returned ${res.status}`);
    const { signedTransactionInfo } = (await res.json()) as { signedTransactionInfo: string };
    // Fetched from Apple over TLS, so the payload needs no second signature check.
    const t = JSON.parse(Buffer.from(signedTransactionInfo.split('.')[1], 'base64url').toString()) as {
      transactionId: string; productId: string; expiresDate?: number; revocationDate?: number;
    };
    const expired = t.expiresDate !== undefined && t.expiresDate < Date.now();
    const state: StoreState = t.revocationDate ? 'refunded' : expired ? 'expired' : 'active';
    return { transactionId: t.transactionId, productId: t.productId, expiresAt: t.expiresDate, state };
  }
  return null;
}

// googleapis is large: loading it with every function added most of the code
// loading time to every cold start. Only purchase checks need it, so it loads here.
async function androidPublisher() {
  const { google } = await import('googleapis');
  const auth = new google.auth.GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
  return google.androidpublisher({ version: 'v3', auth });
}

async function googleSubscription(packageName: string, token: string): Promise<VerifiedPurchase | null> {
  const api = await androidPublisher();
  const { data } = await api.purchases.subscriptionsv2.get({ packageName, token });
  const line = data.lineItems?.[0];
  if (!line?.productId || !data.latestOrderId) return null;
  const states: Record<string, StoreState> = {
    SUBSCRIPTION_STATE_ACTIVE: 'active', SUBSCRIPTION_STATE_IN_GRACE_PERIOD: 'active',
    SUBSCRIPTION_STATE_CANCELED: 'active', SUBSCRIPTION_STATE_PENDING: 'pending',
    SUBSCRIPTION_STATE_ON_HOLD: 'expired', SUBSCRIPTION_STATE_PAUSED: 'expired',
    SUBSCRIPTION_STATE_EXPIRED: 'expired',
  };
  return {
    transactionId: data.latestOrderId, productId: line.productId,
    expiresAt: line.expiryTime ? Date.parse(line.expiryTime) : undefined,
    state: states[data.subscriptionState ?? ''] ?? 'pending',
  };
}

async function googleProduct(packageName: string, productId: string, token: string): Promise<VerifiedPurchase | null> {
  const api = await androidPublisher();
  const { data } = await api.purchases.products.get({ packageName, productId, token });
  if (!data.orderId) return null;
  const state: StoreState = data.purchaseState === 0 ? 'active' : data.purchaseState === 2 ? 'pending' : 'refunded';
  return { transactionId: data.orderId, productId, state };
}

export interface StoreRequest {
  platform: 'android' | 'ios'; token: string; productId: string; subscription: boolean;
  packageName: string;
}

/** The store's own record of a purchase, or null if it knows of none. */
export async function verifyWithStore(r: StoreRequest): Promise<VerifiedPurchase | null> {
  // Only the local emulator takes this path. A deployed function never has this set.
  if (process.env.FUNCTIONS_EMULATOR === 'true') {
    return (await db.doc(`emulatorStore/${r.token}`).get()).data() as VerifiedPurchase | undefined ?? null;
  }
  if (r.platform === 'ios') return appleTransaction(r.token, r.packageName);
  return r.subscription ? googleSubscription(r.packageName, r.token) : googleProduct(r.packageName, r.productId, r.token);
}
