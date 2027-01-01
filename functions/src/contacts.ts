import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import {
  accountRef, activeUid, blockedEitherWay, db, idArg, limits, logEvent, logPair, notify, refundCredit,
  premiumNow, spendCredit,
} from './shared';

/** A chat that waits for her wali shares no numbers either. */
const waliFirst = () => new HttpsError('failed-precondition', 'Numbers can be shared once her wali has joined.');

export const requestContact = onCall(async (req) => {
  const uid = await activeUid(req);
  const to = idArg(req.data?.to, 'to');
  const lim = await limits();
  const month = R.monthKey(new Date());
  return db.runTransaction(async (tx) => {
    if (await blockedEitherWay(uid, to, tx)) throw new HttpsError('not-found', 'This profile is unavailable.');
    const ref = db.doc(`contactRequests/${R.proposalId(uid, to)}`);
    const [existing, acc, self, target, match] = await Promise.all([
      tx.get(ref), tx.get(accountRef(uid)), tx.get(db.doc(`profiles/${uid}`)), tx.get(db.doc(`profiles/${to}`)),
      tx.get(db.doc(`matches/${R.pairId(uid, to)}`)),
    ]);
    if (target.data()?.live !== true || !R.gendersCompatible(self.data()?.gender, target.data()?.gender)) {
      throw new HttpsError('not-found', 'This profile is unavailable.');
    }
    if (target.data()?.allowContactRequests === false) {
      throw new HttpsError('failed-precondition', 'This member is not accepting contact requests.');
    }
    // Proposal first: a number can be asked for only once a proposal was accepted.
    if (!R.matchAllowsContact(match.data()?.status)) {
      throw new HttpsError('failed-precondition', 'You can ask for a number once your proposal is accepted.');
    }
    if (match.data()?.waliIn === false) throw waliFirst();
    const status = existing.data()?.status;
    if (status === 'pending' || status === 'accepted') return { status }; // No second charge.
    // A decline is respected, as it is for a proposal.
    if (status === 'declined') throw new HttpsError('failed-precondition', 'This member declined your request.');
    const creditSource = spendCredit(tx, uid, acc.data() ?? {}, lim, month, ref.id, premiumNow(acc.data()));
    tx.set(ref, { from: uid, to, status: 'pending', month, creditSource, createdAt: FieldValue.serverTimestamp() });
    notify(tx, to, 'contact', 'Contact request', 'Someone asked to share contact details.', '/home/proposals');
    logEvent(tx, uid, 'contact_requested', to, { creditSource });
    logEvent(tx, to, 'contact_request_received', uid);
    return { status: 'pending' };
  });
});

export const respondContact = onCall(async (req) => {
  const uid = await activeUid(req);
  const from = idArg(req.data?.from, 'from');
  const accept = req.data?.accept === true;
  const ref = db.doc(`contactRequests/${R.proposalId(from, uid)}`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.data()?.status !== 'pending') throw new HttpsError('failed-precondition', 'This request was already answered.');
    if (accept && await blockedEitherWay(from, uid, tx)) throw new HttpsError('not-found', 'This profile is unavailable.');
    const matchRef = db.doc(`matches/${R.pairId(from, uid)}`);
    const [a, b, match] = await Promise.all([tx.get(accountRef(from)), tx.get(accountRef(uid)), tx.get(matchRef)]);
    // Numbers are shared only while the two are matched: not after the conversation ended,
    // nor for a request sent before a proposal had to come first. Declining still works.
    if (accept && !R.matchAllowsContact(match.data()?.status)) {
      throw new HttpsError('failed-precondition', 'Numbers can be shared only while you are matched.');
    }
    if (accept && match.data()?.waliIn === false) throw waliFirst();
    tx.update(ref, { status: accept ? 'accepted' : 'declined', respondedAt: FieldValue.serverTimestamp() });
    if (!accept) {
      // Members pay only for a yes.
      refundCredit(tx, from, a.data(), snap.data() ?? {}, ref.id);
      logPair(tx, from, uid, 'contact_declined', { by: uid });
      return;
    }
    tx.set(db.doc(`contactShares/${R.pairId(from, uid)}`), {
      users: [from, uid].sort(), phones: { [from]: a.data()?.phone ?? '', [uid]: b.data()?.phone ?? '' },
      // The app promises the email only when there is no number, so only then is it here to be read.
      emails: { [from]: a.data()?.phone ? '' : a.data()?.email ?? '', [uid]: b.data()?.phone ? '' : b.data()?.email ?? '' },
      createdAt: FieldValue.serverTimestamp(),
    });
    notify(tx, from, 'contact', 'Contact shared', 'Your request was accepted.', `/match/${uid}`);
    // That numbers were shared, never the numbers: they stay in contactShares.
    logPair(tx, from, uid, 'contact_shared', { by: uid });
  });
  return { ok: true };
});

/** Closes contact requests nobody answered in time, and gives the credit back. Run once a day by `everyMorning`. */
export async function expireContactRequests(): Promise<void> {
  const lim = await limits();
  const cutoff = Timestamp.fromMillis(Date.now() - lim.contactExpiryDays * 86400000);
  const due = await db.collection('contactRequests').where('status', '==', 'pending')
    .where('createdAt', '<', cutoff).limit(200).get();
  await Promise.all(due.docs.map((doc) => db.runTransaction(async (tx) => {
    // Read again inside the transaction, so an answer given meanwhile is kept.
    const request = (await tx.get(doc.ref)).data();
    if (request?.status !== 'pending') return;
    const acc = (await tx.get(accountRef(request.from))).data();
    tx.update(doc.ref, { status: 'expired' });
    refundCredit(tx, request.from, acc, request, doc.id);
    logPair(tx, request.from, request.to, 'contact_expired');
  })));
}
