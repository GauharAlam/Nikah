import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore, Timestamp, Transaction } from 'firebase-admin/firestore';
import { getDownloadURL, getStorage } from 'firebase-admin/storage';
import { setGlobalOptions } from 'firebase-functions/v2';
import { CallableRequest, HttpsError } from 'firebase-functions/v2/https';
import { randomInt, randomUUID } from 'node:crypto';
import * as R from './rules';

initializeApp();
// App Check needs each app registered in the console, so it is switched on per
// deployment. See docs/DEPLOYMENT.md.
setGlobalOptions({ region: 'asia-south1', maxInstances: 20, enforceAppCheck: process.env.ENFORCE_APP_CHECK === 'true' });
export const db = getFirestore();
// A missing optional field must not fail a whole write.
db.settings({ ignoreUndefinedProperties: true });
const bursts = new R.BurstLimit();

/** Anyone signed in, in any way. Only for adminSession, which a person invited to the team calls before they have a role. */
export function anyUid(req: CallableRequest): string {
  if (!req.auth) throw new HttpsError('unauthenticated', 'Please sign in.');
  // Every function runs on servers of its own, so this counts calls to one function.
  if (!bursts.allow(`${process.env.FUNCTION_TARGET ?? ''} ${req.auth.uid}`, Date.now())) {
    throw new HttpsError('resource-exhausted', 'Too many attempts. Please try again later.');
  }
  return req.auth.uid;
}

/** A signed-in member or staff. Refuses a password sign-in whose email is not proved. */
export function uidOf(req: CallableRequest): string {
  const uid = anyUid(req);
  if (R.isUnprovedPassword(req.auth?.token)) {
    throw new HttpsError('permission-denied', 'Open the link we emailed you first.');
  }
  return uid;
}

/** Only members whose profile passed review may act on other members. */
export function approvedUid(req: CallableRequest): string {
  const uid = uidOf(req);
  if (req.auth?.token.approved !== true) {
    throw new HttpsError('permission-denied', 'Your profile has not been approved yet.');
  }
  return uid;
}

/**
 * Stops a member whose approval was taken back, though their sign-in still says
 * approved for up to an hour. [account] is their `accounts/{uid}` data.
 */
export function mustStand(account: R.Standing | undefined): void {
  if (!R.inGoodStanding(account)) throw new HttpsError('permission-denied', 'Your profile is being reviewed.');
}

/** [approvedUid], checked against the account as well. For anything that shows or reaches other members. */
export async function activeUid(req: CallableRequest): Promise<string> {
  const uid = approvedUid(req);
  mustStand((await accountRef(uid).get()).data());
  return uid;
}

/** An admin, who may do more than a reviewer. */
export function adminUid(req: CallableRequest): string {
  const uid = uidOf(req);
  if (req.auth?.token.admin !== true) throw new HttpsError('permission-denied', 'Admins only.');
  return uid;
}

export function reviewerUid(req: CallableRequest): string {
  const uid = uidOf(req);
  if (req.auth?.token.reviewer !== true) throw new HttpsError('permission-denied', 'Reviewers only.');
  return uid;
}

/** An admin signed in with a verified email named in `ADMIN_EMAILS`. */
export function isOwnerRequest(req: CallableRequest): boolean {
  const t = req.auth?.token;
  return t?.admin === true && R.isOwner(t.email, t.email_verified, R.parseAdminEmails(process.env.ADMIN_EMAILS));
}

/** Legal records and legal holds belong to the owner alone. */
export function ownerUid(req: CallableRequest): string {
  const uid = uidOf(req);
  if (!isOwnerRequest(req)) throw new HttpsError('permission-denied', 'Only the owner can do this.');
  return uid;
}

/**
 * Staff never review themselves. The owner may, since nobody else can approve
 * them, and the audit entry says so. Returns whether it is a self-review.
 */
export function selfReview(req: CallableRequest, reviewer: string, uid: string, what: string): boolean {
  if (uid !== reviewer) return false;
  if (!isOwnerRequest(req)) throw new HttpsError('permission-denied', `You cannot review your own ${what}.`);
  return true;
}

export function stringArg(value: unknown, name: string, max = 128): string {
  if (typeof value !== 'string' || value.length === 0 || value.length > max) {
    throw new HttpsError('invalid-argument', `${name} is invalid.`);
  }
  return value;
}

/** Ids become document paths, so a slash must never reach one. */
export const idArg = (value: unknown, name: string): string => {
  const id = stringArg(value, name);
  if (id.includes('/')) throw new HttpsError('invalid-argument', `${name} is invalid.`);
  return id;
};

export async function limits(): Promise<R.Limits> {
  const snap = await db.doc('config/app').get();
  return { ...R.DEFAULT_LIMITS, ...(snap.data()?.limits ?? {}) };
}

export const accountRef = (uid: string) => db.doc(`accounts/${uid}`);
export const blockRef = (uid: string, other: string) => db.doc(`accounts/${uid}/blocks/${other}`);

/**
 * Copies a member's Premium end date onto their profile, so their card can
 * show the badge. Only the yes or no ever leaves the server. Nothing is made
 * for someone without a profile: it is copied when their profile goes live.
 */
export function mirrorPremium(tx: Transaction, profile: FirebaseFirestore.DocumentSnapshot, until: Timestamp): void {
  if (profile.exists) tx.update(profile.ref, { premiumUntil: until });
}

/** Whether an account's Premium is running now. */
export function premiumNow(account: Record<string, any> | undefined): boolean {
  const until = account?.premiumUntil as Timestamp | undefined;
  return until !== undefined && typeof until.toMillis === 'function' && until.toMillis() > Date.now();
}

export async function isPremium(uid: string): Promise<boolean> {
  const until = (await accountRef(uid).get()).data()?.premiumUntil as Timestamp | undefined;
  return until !== undefined && until.toMillis() > Date.now();
}

export async function blockedEitherWay(a: string, b: string, tx?: Transaction): Promise<boolean> {
  const refs = [blockRef(a, b), blockRef(b, a)];
  const snaps = tx ? await Promise.all(refs.map((r) => tx.get(r))) : await Promise.all(refs.map((r) => r.get()));
  return snaps.some((s) => s.exists);
}

export function notify(
  tx: Transaction | FirebaseFirestore.WriteBatch, uid: string, type: string, title: string, body: string, deepLink: string,
): void {
  const ref = accountRef(uid).collection('notifications').doc();
  (tx as FirebaseFirestore.WriteBatch).set(ref, {
    type, title, body, deepLink, read: false, createdAt: FieldValue.serverTimestamp(),
  });
}

/** The work a notification for the team is about. Each may switch off all but reports. */
export type TeamWork = 'report' | 'profile' | 'chat' | 'question';

/**
 * Tells the team that something waits. Everyone with a role gets it, except
 * [except] (never told about themselves), and only admins when it is about a
 * member's chat with the team. Written on its own after the member's action is
 * saved, so a failure here never stops them.
 */
export async function tellTeam(
  work: TeamWork, title: string, body: string, deepLink: string, except?: string,
): Promise<void> {
  try {
    const roles = work === 'chat' ? ['admin'] : ['admin', 'reviewer'];
    const staff = (await db.collection('staff').where('role', 'in', roles).get()).docs.filter((s) => s.id !== except);
    if (staff.length === 0) return;
    const batch = db.batch();
    for (const s of staff) notify(batch, s.id, `team_${work}`, title, body, deepLink);
    await batch.commit();
  } catch (e) {
    console.error('team not told', work, e);
  }
}

type Writer = Transaction | FirebaseFirestore.WriteBatch;

/**
 * One line in a member's own history, kept in `events`: what happened, when,
 * and with whom. Never the words of a message, a phone number or a payment
 * detail: those stay where they already are. Only the server writes here,
 * staff read it one member at a time, and deleting the account deletes it.
 * Without [writer] it is written on its own, and a failure never stops the
 * action it records.
 */
export function logEvent(
  writer: Writer | null, uid: string, type: string, other?: string, data: Record<string, unknown> = {},
): Promise<void> | void {
  const ref = db.collection('events').doc();
  const doc = { ...data, uid, type, ...(other ? { other } : {}), at: FieldValue.serverTimestamp() };
  if (writer) {
    (writer as FirebaseFirestore.WriteBatch).set(ref, doc);
    return;
  }
  return ref.set(doc).then(() => undefined, () => undefined);
}

/** The same event in both members' histories. */
export function logPair(writer: Writer, a: string, b: string, type: string, data: Record<string, unknown> = {}): void {
  logEvent(writer, a, type, b, data);
  logEvent(writer, b, type, a, data);
}

/** Proposal counters on a profile, used to rank it. Skipped when the profile is gone. */
export type Attention = Partial<Record<'pendingIn' | 'answeredIn' | 'expiredIn', number>>;
export function countAttention(tx: Transaction, profile: FirebaseFirestore.DocumentSnapshot, delta: Attention): void {
  if (!profile.exists) return;
  tx.update(profile.ref, Object.fromEntries(Object.entries(delta).map(([k, v]) => [k, FieldValue.increment(v ?? 0)])));
}

/** What [uid] keeps to themselves about [other]: istikhara and decision. Only they can read it. */
export const journeyRef = (uid: string, other: string) => accountRef(uid).collection('journeys').doc(other);

/** Forgets both private notes, so a yes from an old conversation never counts in a new one. */
export function forgetJourney(writer: Writer, a: string, b: string): void {
  for (const ref of [journeyRef(a, b), journeyRef(b, a)]) (writer as FirebaseFirestore.WriteBatch).delete(ref);
}

/** Whose wali a chat needs before anyone writes, and whether one is in it. Empty: none is needed. */
export type WaliTerms = { waliFor?: string; waliIn?: boolean };

/** Whether a wali of [member], not just anyone of the family, may read and write in their chats. */
export async function hasChatWali(tx: Transaction, member: string): Promise<boolean> {
  const family = await tx.get(db.collection(`family/${member}/memberships`).where('permissions', 'array-contains', 'read_chats'));
  return family.docs.some((d) => R.WALI_RELATIONSHIPS.includes(d.data().relationship));
}

/** The terms for a chat about to open between [a] and [b]. Reads only, so it comes before any write in [tx]. */
export async function waliTerms(tx: Transaction, lim: R.Limits, a: string, b: string): Promise<WaliTerms> {
  if (!lim.requireWali) return {};
  const profiles = await tx.getAll(db.doc(`profiles/${a}`), db.doc(`profiles/${b}`));
  const her = [a, b].find((_, i) => R.needsWali(profiles[i].data()));
  return her ? { waliFor: her, waliIn: await hasChatWali(tx, her) } : {};
}

/** Tells both that they matched, and what the chat still waits for. */
function notifyOpened(tx: Transaction, a: string, b: string, terms: WaliTerms): void {
  for (const [uid, other] of [[a, b], [b, a]]) {
    const body = terms.waliIn !== false ? 'Interest is mutual. Chat is now open.'
      : terms.waliFor === uid ? 'Interest is mutual. Add your wali to start the chat.'
        : 'Interest is mutual. The chat opens once her wali joins.';
    notify(tx, uid, 'match', 'New match', body, `/chat/${other}`);
  }
}

/**
 * Opens the chat between [a] and [b] on [terms] (see [waliTerms]). With [waitingFor], that member has no
 * room yet: the match waits [waitDays] for them to end another conversation.
 */
export function openMatch(tx: Transaction, a: string, b: string, terms: WaliTerms, waitingFor?: string, waitDays = 7): void {
  const now = FieldValue.serverTimestamp();
  const base = { users: [a, b].sort(), createdAt: now, readAt: {}, unread: { [a]: 0, [b]: 0 } };
  const ref = db.doc(`matches/${R.pairId(a, b)}`);
  forgetJourney(tx, a, b);
  if (waitingFor) {
    const other = waitingFor === a ? b : a;
    tx.set(ref, { ...base, status: 'waiting', waitingFor, waitUntil: Timestamp.fromMillis(Date.now() + waitDays * 86400000) });
    notify(tx, waitingFor, 'match', 'Your proposal was accepted',
      'End one of your conversations to start this one. It waits a few days for you.', '/home/matches');
    notify(tx, other, 'match', 'New match', 'The chat opens once they make room. We will tell you.', `/match/${waitingFor}`);
    logPair(tx, a, b, 'chat_waiting', { waitingFor });
    return;
  }
  tx.set(ref, { ...base, ...terms, status: 'active', openedAt: now });
  logPair(tx, a, b, 'chat_opened');
  notifyOpened(tx, a, b, terms);
}

/** [uid]'s matches, for counting chat places. Inside [tx] when given. */
export async function chatSlots(uid: string, tx?: Transaction): Promise<R.ChatSlot[]> {
  const q = db.collection('matches').where('users', 'array-contains', uid).limit(200);
  const snap = tx ? await tx.get(q) : await q.get();
  return snap.docs.map((d) => d.data() as R.ChatSlot);
}

export function chatLimitError(): HttpsError {
  return new HttpsError('failed-precondition', 'You already have the most conversations open. End one to start another.',
    { reason: 'chatLimit' });
}

/** Opens chats that were waiting for [uid] to make room, oldest first, while there is room. */
export async function openWaitingChats(uid: string): Promise<void> {
  const lim = await limits();
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(db.collection('matches').where('users', 'array-contains', uid).limit(200));
    const used = R.chatSlotsUsed(snap.docs.map((d) => d.data() as R.ChatSlot), uid);
    const waiting = snap.docs
      .filter((d) => d.data().status === 'waiting' && d.data().waitingFor === uid)
      .sort((x, y) => (x.data().createdAt?.toMillis() ?? 0) - (y.data().createdAt?.toMillis() ?? 0));
    const opening = waiting.slice(0, Math.max(0, lim.activeChatLimit - used));
    const others = opening.map((d) => (d.data().users as string[]).find((u) => u !== uid) ?? '');
    const terms: WaliTerms[] = [];
    for (const other of others) terms.push(await waliTerms(tx, lim, uid, other));
    opening.forEach((d, i) => {
      // The other side kept a place for this match, so only [uid] needed room.
      tx.update(d.ref, {
        ...terms[i], status: 'active', openedAt: FieldValue.serverTimestamp(), waitingFor: FieldValue.delete(), waitUntil: FieldValue.delete(),
      });
      notifyOpened(tx, uid, others[i], terms[i]);
      logPair(tx, uid, others[i], 'chat_opened', { afterWaiting: true });
    });
  });
}

/** Takes one contact credit inside [tx], or refuses. Returns the bucket it came from. */
export function spendCredit(
  tx: Transaction, uid: string, account: R.CreditAccount, lim: R.Limits, month: string, request: string, premium = false,
): R.CreditSource {
  const spend = R.spendContactCredit(account, lim, month, premium);
  if (!spend) throw new HttpsError('resource-exhausted', 'No contact credits left.');
  tx.set(accountRef(uid), spend.update, { merge: true });
  if (spend.source === 'purchased') ledger(tx, uid, -1, 'contact_request', { request });
  return spend.source;
}

/** Returns the credit a contact request took, to the bucket it came from. */
export function refundCredit(
  tx: Transaction, uid: string, account: R.CreditAccount | undefined,
  request: { month?: string; creditSource?: R.CreditSource }, requestId: string,
): void {
  const update = R.refundContactCredit(account ?? {}, request.month, request.creditSource);
  if (!update) return;
  tx.set(accountRef(uid), update, { merge: true });
  // So the wallet history can say the credit came back.
  tx.set(db.doc(`contactRequests/${requestId}`), { refunded: true, refundedAt: FieldValue.serverTimestamp() }, { merge: true });
  if (request.creditSource === 'purchased') ledger(tx, uid, 1, 'contact_refund', { request: requestId });
}

/** One movement of something bought or earned: credits, or a boost. */
export function ledger(tx: Transaction, uid: string, delta: number, reason: string, detail: Record<string, unknown>): void {
  tx.set(db.collection('creditLedger').doc(), { uid, delta, reason, ...detail, createdAt: FieldValue.serverTimestamp() });
}

/** Which of [ids] cannot be shown to [uid], because one of the two blocked the other. */
export async function blockedAmong(uid: string, ids: string[]): Promise<Set<string>> {
  // For one or two people it is cheaper to ask about them than to read the whole list.
  if (ids.length <= 2) {
    const hit = await Promise.all(ids.map((id) => blockedEitherWay(uid, id)));
    return new Set(ids.filter((_, i) => hit[i]));
  }
  const [out, into] = await Promise.all([
    accountRef(uid).collection('blocks').get(), db.collectionGroup('blocks').where('target', '==', uid).get(),
  ]);
  return new Set([...out.docs.map((d) => d.id), ...into.docs.map((d) => d.ref.parent.parent!.id)]);
}

/** A fixed-window limit per member. Transactional, so parallel calls cannot pass it. */
export async function rateLimit(uid: string, action: string, max: number, windowMs: number): Promise<void> {
  const ref = db.doc(`rateLimits/${action}_${uid}`);
  await db.runTransaction(async (tx) => {
    const d = (await tx.get(ref)).data();
    const now = Date.now();
    const fresh = !d || now - d.start >= windowMs;
    if (!fresh && d.count >= max) throw new HttpsError('resource-exhausted', 'Too many attempts. Please try again later.');
    tx.set(ref, {
      start: fresh ? now : d.start, count: fresh ? 1 : d.count + 1,
      expiresAt: Timestamp.fromMillis((fresh ? now : d.start) + windowMs),
    });
  });
}

/** Issues a fresh code. [ref] maps a code to the document that reserves it. */
export async function newUniqueCode(
  ref: (code: string) => FirebaseFirestore.DocumentReference, data: () => Record<string, unknown>,
): Promise<string> {
  for (let i = 0; i < 6; i++) {
    const code = R.makeCode(() => randomInt(0, 1_000_000) / 1_000_000);
    try {
      await ref(code).create(data());
      return code;
    } catch {
      // Taken. Try another.
    }
  }
  throw new HttpsError('unavailable', 'Please try again.');
}

export const newCode = (collection: string, data: Record<string, unknown>): Promise<string> =>
  newUniqueCode((code) => db.doc(`${collection}/${code}`), () => data);

/**
 * Ends the match between [a] and [b], then opens any chat that was waiting for
 * the room this made. Returns the status it had, if there was a match.
 */
export async function closeMatch(
  a: string, b: string, status: string, endedBy?: string, extra: Record<string, unknown> = {},
): Promise<string | undefined> {
  const ref = db.doc(`matches/${R.pairId(a, b)}`);
  const before = (await ref.get()).data()?.status as string | undefined;
  if (before !== undefined) {
    const batch = db.batch();
    batch.update(ref, { status, endedAt: FieldValue.serverTimestamp(), ...(endedBy ? { endedBy } : {}), ...extra });
    forgetJourney(batch, a, b);
    logPair(batch, a, b, 'chat_closed', { reason: status, ...(endedBy ? { endedBy } : {}) });
    await batch.commit();
  }
  await db.doc(`contactShares/${R.pairId(a, b)}`).delete();
  if (before === 'active' || before === 'waiting') {
    await Promise.all([openWaitingChats(a), openWaitingChats(b)]);
  }
  return before;
}

// ─── Bans ──────────────────────────────────────────────────────────────────
// A banned phone number or email cannot submit a profile again, so a removed
// member cannot simply sign up anew. Stored as hashes, with a short hint.

/** Every phone number and email [uid] is known by. */
export async function identitiesOf(uid: string): Promise<{ phones: string[]; emails: string[] }> {
  const [user, acc, draft] = await Promise.all([
    getAuth().getUser(uid).catch(() => null), accountRef(uid).get(), db.doc(`drafts/${uid}`).get(),
  ]);
  const clean = (xs: unknown[]) => [...new Set(xs.filter((x): x is string => typeof x === 'string' && x.trim() !== ''))];
  return {
    phones: clean([user?.phoneNumber, acc.data()?.phone]),
    emails: clean([user?.email, acc.data()?.email, draft.data()?.email]),
  };
}

/** Bans what [uid] signed up with. Returns how many numbers and emails. */
export async function banIdentities(uid: string, actor: string, reason: string): Promise<number> {
  const { phones, emails } = await identitiesOf(uid);
  const batch = db.batch();
  const all = [...phones.map((v) => ['phone', v] as const), ...emails.map((v) => ['email', v] as const)];
  for (const [kind, value] of all) {
    batch.set(db.doc(`bans/${R.banKey(kind, value)}`), {
      kind, hint: R.banHint(kind, value), reason, by: actor, member: R.hashOf(uid), at: FieldValue.serverTimestamp(),
    });
  }
  if (all.length > 0) await batch.commit();
  return all.length;
}

/** Whether any of these is banned. */
export async function isBanned(phones: (string | undefined)[], emails: (string | undefined)[]): Promise<boolean> {
  const keys = [
    ...phones.filter((p): p is string => !!p).map((p) => R.banKey('phone', p)),
    ...emails.filter((e): e is string => !!e).map((e) => R.banKey('email', e)),
  ];
  if (keys.length === 0) return false;
  const snaps = await db.getAll(...keys.map((k) => db.doc(`bans/${k}`)));
  return snaps.some((s) => s.exists);
}

/** Append-only record of a privileged action. Ids and action names only. */
export function audit(
  writer: Transaction | FirebaseFirestore.WriteBatch, actor: string, action: string, target: string, detail: string = '',
): void {
  (writer as FirebaseFirestore.WriteBatch).set(db.collection('auditLogs').doc(), {
    actor, action, target, detail, at: FieldValue.serverTimestamp(),
  });
}

/** A long-lived link carrying its own token. Only for already-published copies. */
export async function tokenUrl(path: string): Promise<string> {
  const file = getStorage().bucket().file(path);
  const token = randomUUID();
  await file.setMetadata({ metadata: { firebaseStorageDownloadTokens: token } });
  const host = process.env.FIREBASE_STORAGE_EMULATOR_HOST;
  return host
    ? `http://${host}/v0/b/${file.bucket.name}/o/${encodeURIComponent(path)}?alt=media&token=${token}`
    : getDownloadURL(file);
}

/** A short-lived read link. The emulator cannot sign, so it uses a token URL. */
export async function readUrl(path: string, minutes: number): Promise<string> {
  const file = getStorage().bucket().file(path);
  if (process.env.FUNCTIONS_EMULATOR === 'true') return tokenUrl(path);
  const [url] = await file.getSignedUrl({ action: 'read', expires: Date.now() + minutes * 60000 });
  return url;
}

/** Checks a member's upload by its real bytes and size. Bad files are deleted. */
export async function checkUpload(path: string, allowed: string[]): Promise<void> {
  const file = getStorage().bucket().file(path);
  const [exists] = await file.exists();
  if (!exists) throw new HttpsError('invalid-argument', 'That file did not finish uploading.');
  const [meta] = await file.getMetadata();
  const [head] = await file.download({ start: 0, end: 11 });
  const type = R.sniffType(head);
  if (Number(meta.size) > R.MAX_UPLOAD_BYTES || type === null || !allowed.includes(type)) {
    await file.delete().catch(() => undefined);
    throw new HttpsError('invalid-argument', 'That file type is not supported.');
  }
}
