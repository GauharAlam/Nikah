import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { expiredProposalIds } from './expiry';
import * as R from './rules';
import { tidyChats } from './chats';
import {
  accountRef, activeUid, approvedUid, blockedEitherWay, chatLimitError, chatSlots, countAttention, db, idArg, isPremium, limits,
  logEvent, logPair, notify, openMatch, waliTerms,
} from './shared';

export const sendProposal = onCall(async (req) => {
  const uid = await activeUid(req);
  const to = idArg(req.data?.to, 'to');
  if (to === uid) throw new HttpsError('invalid-argument', 'You cannot propose to yourself.');
  const lim = await limits();
  const key = R.dayKey(new Date());
  const premium = await isPremium(uid);

  return db.runTransaction(async (tx) => {
    if (await blockedEitherWay(uid, to, tx)) throw new HttpsError('not-found', 'This profile is unavailable.');
    const [target, self] = await Promise.all([tx.get(db.doc(`profiles/${to}`)), tx.get(db.doc(`profiles/${uid}`))]);
    if (target.data()?.live !== true || !R.gendersCompatible(self.data()?.gender, target.data()?.gender)) {
      throw new HttpsError('not-found', 'This profile is unavailable.');
    }

    const ref = db.doc(`proposals/${R.proposalId(uid, to)}`);
    const reverseRef = db.doc(`proposals/${R.proposalId(to, uid)}`);
    const [mine, reverse, acc] = await Promise.all([tx.get(ref), tx.get(reverseRef), tx.get(accountRef(uid))]);
    const status = mine.data()?.status;
    // Idempotent retry; a declined proposal stays declined.
    if (status === 'pending' || status === 'accepted' || status === 'declined') return { status };

    // Bought boosts raise today's limit and the waiting limit.
    const account = acc.data() ?? {};
    const daily = R.proposalAllowance(lim, account, key);
    const waiting = R.pendingAllowance(lim, account, Date.now());
    const pendingSnap = await tx.get(
      db.collection('proposals').where('from', '==', uid).where('status', '==', 'pending').limit(waiting + 1),
    );
    const used = R.countFor(account.proposalDay, account.proposalCount, key);
    if (!premium && used >= daily) throw new HttpsError('resource-exhausted', 'Daily proposal limit reached.');
    if (!premium && pendingSnap.size >= waiting) throw new HttpsError('resource-exhausted', 'Too many profiles waiting.');
    // A full set of conversations means making room first. Premium does not change this.
    const [mySlots, theirSlots] = await Promise.all([chatSlots(uid, tx), chatSlots(to, tx)]);
    if (R.chatSlotsUsed(mySlots, uid) >= lim.activeChatLimit) throw chatLimitError();
    const mutual = reverse.data()?.status === 'pending';
    const terms = mutual ? await waliTerms(tx, lim, uid, to) : {};

    tx.set(accountRef(uid), { proposalDay: key, proposalCount: used + 1 }, { merge: true });
    const now = FieldValue.serverTimestamp();
    if (mutual) {
      // Both sides have now said yes.
      tx.update(reverseRef, { status: 'accepted', respondedAt: now });
      tx.set(ref, { from: uid, to, status: 'accepted', createdAt: now, respondedAt: now });
      // Their proposal to this member is answered by this one.
      countAttention(tx, self, { pendingIn: -1, answeredIn: 1 });
      logPair(tx, uid, to, 'proposal_accepted', { by: uid, mutual: true });
      // They proposed first; if their conversations are full, the chat waits for them.
      const theyAreFull = R.chatSlotsUsed(theirSlots, to) >= lim.activeChatLimit;
      openMatch(tx, uid, to, terms, theyAreFull ? to : undefined, lim.chatWaitDays);
      return { status: 'accepted' };
    }
    tx.set(ref, {
      from: uid, to, status: 'pending', createdAt: now,
      expiresAt: Timestamp.fromMillis(Date.now() + lim.proposalExpiryDays * 86400000),
    });
    notify(tx, to, 'proposal', 'New proposal', 'Someone sent you a proposal.', '/home/proposals');
    countAttention(tx, target, { pendingIn: 1 });
    logEvent(tx, uid, 'proposal_sent', to);
    logEvent(tx, to, 'proposal_received', uid);
    return { status: 'pending' };
  });
});

export async function moveProposal(ref: FirebaseFirestore.DocumentReference, actor: string, next: R.ProposalStatus): Promise<void> {
  const lim = await limits();
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const p = snap.data() as { from: string; to: string; status: R.ProposalStatus } | undefined;
    if (!p) throw new HttpsError('not-found', 'Proposal not found.');
    if (!R.actorAllowed(actor, p, next)) throw new HttpsError('permission-denied', 'Not allowed.');
    if (!R.canTransition(p.status, next)) throw new HttpsError('failed-precondition', 'This proposal was already answered.');
    if (next === 'accepted' && await blockedEitherWay(p.from, p.to, tx)) {
      throw new HttpsError('not-found', 'This profile is unavailable.');
    }
    const recipient = await tx.get(db.doc(`profiles/${p.to}`));
    // Accepting needs room; the proposer may still have to make some.
    let proposerFull = false;
    if (next === 'accepted') {
      const [mine, theirs] = await Promise.all([chatSlots(p.to, tx), chatSlots(p.from, tx)]);
      if (R.chatSlotsUsed(mine, p.to) >= lim.activeChatLimit) throw chatLimitError();
      proposerFull = R.chatSlotsUsed(theirs, p.from) >= lim.activeChatLimit;
    }
    const terms = next === 'accepted' ? await waliTerms(tx, lim, p.from, p.to) : {};
    tx.update(ref, { status: next, respondedAt: FieldValue.serverTimestamp() });
    if (p.status === 'pending') countAttention(tx, recipient, next === 'withdrawn' ? { pendingIn: -1 } : { pendingIn: -1, answeredIn: 1 });
    logPair(tx, p.from, p.to, `proposal_${next}`, { by: actor });
    if (next === 'accepted') openMatch(tx, p.from, p.to, terms, proposerFull ? p.from : undefined, lim.chatWaitDays);
    if (next === 'declined') notify(tx, p.from, 'proposal', 'Proposal update', 'One of your proposals was answered.', '/home/proposals');
  });
}

export const respondProposal = onCall(async (req) => {
  const uid = await activeUid(req);
  const from = idArg(req.data?.from, 'from');
  await moveProposal(db.doc(`proposals/${R.proposalId(from, uid)}`), uid, req.data?.accept === true ? 'accepted' : 'declined');
  return { ok: true };
});

export const withdrawProposal = onCall(async (req) => {
  const uid = approvedUid(req);
  const to = idArg(req.data?.to, 'to');
  await moveProposal(db.doc(`proposals/${R.proposalId(uid, to)}`), uid, 'withdrawn');
  return { ok: true };
});

export const expireProposals = onSchedule('every 24 hours', async () => {
  // Drains the backlog page by page, so a busy day never leaves proposals behind.
  for (;;) {
    const due = await db.collection('proposals').where('status', '==', 'pending')
      .where('expiresAt', '<', Timestamp.now()).limit(200).get();
    await expiredProposalIds(db, due.docs.map((d) => d.ref));
    if (due.size < 200) break;
  }
  // The same daily run tidies chats, so no extra scheduled job is needed.
  await tidyChats(Date.now());
});
