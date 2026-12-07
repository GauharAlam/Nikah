import { FieldValue, type DocumentReference, type Firestore } from 'firebase-admin/firestore';

/**
 * Expires proposals one transaction at a time, so an answer that arrived after
 * the scheduler's query is never overwritten. Returns the ids that moved.
 */
export async function expiredProposalIds(db: Firestore, refs: DocumentReference[]): Promise<string[]> {
  const moved = await Promise.all(refs.map((ref) => db.runTransaction(async (tx) => {
    const p = (await tx.get(ref)).data();
    if (p?.status !== 'pending') return null;
    // Unanswered: it counts against the receiver in the deck order.
    const recipient = await tx.get(db.doc(`profiles/${p.to}`));
    tx.update(ref, { status: 'expired' });
    if (recipient.exists) tx.update(recipient.ref, { pendingIn: FieldValue.increment(-1), expiredIn: FieldValue.increment(1) });
    for (const [uid, other] of [[p.from, p.to], [p.to, p.from]]) {
      tx.set(db.collection('events').doc(), { uid, type: 'proposal_expired', other, at: FieldValue.serverTimestamp() });
    }
    return ref.id;
  })));
  return moved.filter((id): id is string => id !== null);
}
