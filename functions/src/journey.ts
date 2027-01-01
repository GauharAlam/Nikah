import { FieldValue } from 'firebase-admin/firestore';
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { approvedUid, db, idArg, journeyRef, logPair, notify } from './shared';

// The five steps after a match. What both people may know is on the match:
// `talkedAt` (messaging.ts), `answered` (here), `meetingAt` (meetings.ts) and
// `agreedAt` (here). What only one person may know, their istikhara and their
// decision, is in their own account, and the other is told only of a yes from both.

/** Marks on the match who has answered the Important Questions. Never the answers. */
export const onAnswersWritten = onDocumentWritten('matches/{pair}/answers/{uid}', async (event) => {
  const { pair, uid } = event.params;
  if (!R.hasAnswer(event.data?.after.data()?.answers)) return;
  const ref = db.doc(`matches/${pair}`);
  const match = (await ref.get()).data();
  if (!match || match.answered?.[uid] === true) return;
  await ref.update({ [`answered.${uid}`]: true });
});

/** The member's own private steps with [other]: istikhara, and yes, no or not yet decided. */
export const saveJourney = onCall(async (req) => {
  const uid = approvedUid(req);
  const other = idArg(req.data?.other, 'other');
  const input = R.journeyInput(req.data);
  if (!input) throw new HttpsError('invalid-argument', 'That step is invalid.');
  const { istikhara, decision } = input;
  await db.runTransaction(async (tx) => {
    const ref = db.doc(`matches/${R.pairId(uid, other)}`);
    const [match, theirs] = (await Promise.all([tx.get(ref), tx.get(journeyRef(other, uid))])).map((d) => d.data());
    if (!match || match.status !== 'active' || !(match.users as string[]).includes(uid)) {
      throw new HttpsError('failed-precondition', 'This conversation is not open any more.');
    }
    if (decision !== undefined && match.agreedAt) {
      throw new HttpsError('failed-precondition', 'You have both already said yes.');
    }
    tx.set(journeyRef(uid, other), {
      updatedAt: FieldValue.serverTimestamp(),
      ...(istikhara !== undefined ? { istikhara } : {}),
      ...(decision !== undefined ? { decision: decision ?? FieldValue.delete() } : {}),
    }, { merge: true });
    if (decision !== 'yes' || theirs?.decision !== 'yes') return;
    tx.update(ref, { agreedAt: FieldValue.serverTimestamp() });
    notify(tx, other, 'match', 'Good news in your journey', 'You both want to go ahead.', `/journey/${uid}`);
    logPair(tx, uid, other, 'journey_agreed');
  });
  // The same answer whatever the other has said, so it gives nothing away.
  return { ok: true };
});
