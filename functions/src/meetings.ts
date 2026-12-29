import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { activeUid, approvedUid, db, idArg, logPair, notify } from './shared';

// A meeting is an agreed time and nothing more. The app hosts no call and
// shares no address; the two members settle those in their conversation. For a
// video call, the note may hold one Google Meet link.

/** The active match between the caller and [other], read inside [tx], for sending [note] if there is one. */
async function activeMatch(tx: FirebaseFirestore.Transaction, uid: string, other: string, note = '') {
  const ref = db.doc(`matches/${R.pairId(uid, other)}`);
  const match = (await tx.get(ref)).data();
  if (!match || match.status !== 'active' || !(match.users as string[]).includes(uid)) {
    throw new HttpsError('failed-precondition', 'You can plan a meeting only with an active match.');
  }
  // They could talk without her wali, which the chat does not allow yet.
  if (match.waliIn === false && R.hasMeetLink(note)) {
    throw new HttpsError('failed-precondition', 'The link can be sent once her wali joins the chat.');
  }
  return ref;
}

/** The first agreed time, kept on the match: once it has passed, the family step of the journey is done. */
async function firstAgreed(
  tx: FirebaseFirestore.Transaction, match: FirebaseFirestore.DocumentReference, id: string, action: R.MeetingAction, at: Timestamp,
): Promise<Timestamp | FieldValue> {
  const agreed = await tx.get(match.collection('meetings').where('status', '==', 'accepted'));
  const times = agreed.docs.filter((d) => d.id !== id).map((d) => d.data().at as Timestamp);
  if (action === 'accept') times.push(at);
  times.sort((a, b) => a.toMillis() - b.toMillis());
  return times[0] ?? FieldValue.delete();
}

function slot(data: any) {
  const problem = R.meetingProblem({ at: data?.at, mode: data?.mode, notes: data?.notes }, Date.now());
  if (problem) throw new HttpsError('invalid-argument', problem);
  return { at: Timestamp.fromMillis(data.at), mode: data.mode as R.MeetingMode, notes: String(data.notes ?? '').trim() };
}

function propose(
  tx: FirebaseFirestore.Transaction, match: FirebaseFirestore.DocumentReference, uid: string, other: string,
  proposal: ReturnType<typeof slot>, replaces?: string,
): string {
  const ref = match.collection('meetings').doc();
  tx.set(ref, { ...proposal, proposedBy: uid, status: 'proposed', replaces, createdAt: FieldValue.serverTimestamp() });
  notify(tx, other, 'meeting', 'Meeting proposed', 'Someone suggested a time to meet.', `/match/${uid}`);
  logPair(tx, uid, other, 'meeting_proposed', { by: uid, mode: proposal.mode });
  return ref.id;
}

export const proposeMeeting = onCall(async (req) => {
  const uid = await activeUid(req);
  const other = idArg(req.data?.other, 'other');
  const proposal = slot(req.data);
  return db.runTransaction(async (tx) => {
    const match = await activeMatch(tx, uid, other, proposal.notes);
    const open = await tx.get(match.collection('meetings').where('status', '==', 'proposed').limit(R.MEETING_OPEN_LIMIT));
    if (open.size >= R.MEETING_OPEN_LIMIT) {
      throw new HttpsError('resource-exhausted', 'Answer the times already suggested before adding another.');
    }
    return { id: propose(tx, match, uid, other, proposal) };
  });
});

export const respondMeeting = onCall(async (req) => {
  // A new time brings a note, and somebody the team stopped writes to nobody.
  const uid = req.data?.action === 'reschedule' ? await activeUid(req) : approvedUid(req);
  const other = idArg(req.data?.other, 'other');
  const meetingId = idArg(req.data?.meetingId, 'meetingId');
  const action = req.data?.action as R.MeetingAction;
  if (!['accept', 'decline', 'cancel', 'reschedule'].includes(action)) {
    throw new HttpsError('invalid-argument', 'action is invalid.');
  }
  // A new time is checked before anything is written, so a bad one changes nothing.
  const next = action === 'reschedule' ? slot(req.data) : null;
  return db.runTransaction(async (tx) => {
    const match = await activeMatch(tx, uid, other, next?.notes);
    const ref = match.collection('meetings').doc(meetingId);
    const meeting = (await tx.get(ref)).data() as
      { proposedBy: string; status: R.MeetingStatus; at: Timestamp } | undefined;
    if (!meeting) throw new HttpsError('not-found', 'That meeting was not found.');
    const status = R.meetingTransition(meeting, uid, action);
    if (!status) throw new HttpsError('failed-precondition', 'This meeting can no longer be changed that way.');
    if (action === 'accept' || action === 'cancel') {
      tx.update(match, { meetingAt: await firstAgreed(tx, match, meetingId, action, meeting.at) });
    }
    tx.update(ref, { status, respondedBy: uid, respondedAt: FieldValue.serverTimestamp() });
    if (next) return { status, id: propose(tx, match, uid, other, next, meetingId) };
    notify(tx, other, 'meeting', 'Meeting update', 'A meeting time was answered.', `/match/${uid}`);
    logPair(tx, uid, other, `meeting_${action}`, { by: uid });
    return { status };
  });
});
