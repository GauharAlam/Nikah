// Chat with the team: one conversation per member, in `support/{uid}`.
//
// The member reads their own conversation straight from the database, so a
// reply shows at once. Every message is written here: the rules let them
// clear only their own unread count. Anyone signed in may write, also before
// their profile is live, as that is when many people need help.
//
// Only admins read it, one conversation at a time. The member sees "MyQalb
// team" and never which person answered: that stays in `auditLogs`.
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { adminUid, audit, db, idArg, notify, rateLimit, stringArg, tellTeam, uidOf } from './shared';

const DAY = 86400000;
const supportRef = (uid: string) => db.doc(`support/${uid}`);
const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);

function textArg(value: unknown): string {
  return stringArg(typeof value === 'string' ? value.trim() : value, 'message', R.SUPPORT_TEXT_MAX);
}

/** The last words, short enough for a list. */
const preview = (text: string): string => text.replace(/\s+/g, ' ').slice(0, 120);

export const supportSend = onCall(async (req) => {
  const uid = uidOf(req);
  const text = textArg(req.data?.text);
  await rateLimit(uid, 'support', R.SUPPORT_PER_DAY, DAY);
  const ref = supportRef(uid);
  const waited = await db.runTransaction(async (tx) => {
    const before = (await tx.get(ref)).data();
    tx.set(ref, {
      lastText: preview(text), lastFrom: 'member', lastAt: FieldValue.serverTimestamp(), waiting: true,
      // Counted from the first message nobody answered yet, so the longest wait comes first.
      ...(before?.waiting === true ? {} : { waitingSince: FieldValue.serverTimestamp() }),
      ...(before ? {} : { createdAt: FieldValue.serverTimestamp(), unreadMember: 0 }),
    }, { merge: true });
    tx.set(ref.collection('messages').doc(), { from: 'member', text, at: FieldValue.serverTimestamp() });
    return before?.waiting === true;
  });
  // Once for each wait, not for every line they write.
  if (!waited) await tellTeam('chat', 'A member wrote to the team', 'Open the chat to answer.', `/team/chat/${uid}`, uid);
  return { ok: true };
});

// ─── The team ────────────────────────────────────────────────────────────────

/** The name a member gave, on their profile or in their draft before it is live, or an expert's name. */
async function nameOf(uid: string): Promise<string | null> {
  const [profile, draft, expert] = await db.getAll(db.doc(`profiles/${uid}`), db.doc(`drafts/${uid}`), db.doc(`scholars/${uid}`));
  const e = expert.data();
  return profile.data()?.name || draft.data()?.fullName || (e?.name ? `${e.title} ${e.name}` : null);
}

/** Conversations waiting for an answer, the longest wait first, then the latest others. */
export const adminSupportList = onCall(async (req) => {
  adminUid(req);
  const [waiting, latest] = await Promise.all([
    db.collection('support').where('waiting', '==', true).limit(200).get(),
    db.collection('support').orderBy('lastAt', 'desc').limit(50).get(),
  ]);
  const item = async (d: FirebaseFirestore.QueryDocumentSnapshot) => {
    const s = d.data();
    return {
      uid: d.id, name: await nameOf(d.id), lastText: s.lastText ?? '', lastFrom: s.lastFrom ?? 'member',
      lastAt: millis(s.lastAt), waiting: s.waiting === true, waitingSince: s.waiting === true ? millis(s.waitingSince) : null,
    };
  };
  const first = await Promise.all(waiting.docs.map(item));
  const rest = await Promise.all(latest.docs.filter((d) => d.data().waiting !== true).map(item));
  return { items: [...first.sort((a, b) => (a.waitingSince ?? 0) - (b.waitingSince ?? 0)), ...rest] };
});

/** One conversation, oldest message first. */
export const adminSupportThread = onCall(async (req) => {
  const actor = adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const ref = supportRef(uid);
  const thread = (await ref.get()).data();
  if (!thread) throw new HttpsError('not-found', 'This member has not written to the team.');
  const [messages, name] = await Promise.all([
    ref.collection('messages').orderBy('at', 'desc').limit(200).get(), nameOf(uid),
  ]);
  const batch = db.batch();
  audit(batch, actor, 'support_read', uid);
  await batch.commit();
  return {
    uid, name, waiting: thread.waiting === true,
    messages: messages.docs.reverse().map((d) => ({ id: d.id, from: d.data().from, text: d.data().text, at: millis(d.data().at) })),
  };
});

export const adminSupportReply = onCall(async (req) => {
  const actor = adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const text = textArg(req.data?.text);
  const ref = supportRef(uid);
  await db.runTransaction(async (tx) => {
    if (!(await tx.get(ref)).exists) throw new HttpsError('not-found', 'This member has not written to the team.');
    tx.update(ref, {
      lastText: preview(text), lastFrom: 'team', lastAt: FieldValue.serverTimestamp(), waiting: false,
      waitingSince: FieldValue.delete(), unreadMember: FieldValue.increment(1),
    });
    tx.set(ref.collection('messages').doc(), { from: 'team', text, at: FieldValue.serverTimestamp() });
    notify(tx, uid, 'support', 'The MyQalb team replied', 'Open the chat to read it.', '/support');
    audit(tx, actor, 'support_reply', uid);
  });
  return { ok: true };
});

/** Takes a conversation off the waiting list without an answer, such as after a "thank you". */
export const adminSupportDone = onCall(async (req) => {
  const actor = adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  await db.runTransaction(async (tx) => {
    if (!(await tx.get(supportRef(uid))).exists) throw new HttpsError('not-found', 'This member has not written to the team.');
    tx.update(supportRef(uid), { waiting: false, waitingSince: FieldValue.delete() });
    audit(tx, actor, 'support_done', uid);
  });
  return { ok: true };
});

/** On account deletion: the whole conversation goes. */
export async function forgetSupport(uid: string): Promise<void> {
  await db.recursiveDelete(supportRef(uid));
}

/** The member's conversation with the team, for their data export. */
export async function supportOf(uid: string): Promise<Record<string, unknown>[]> {
  const snap = await supportRef(uid).collection('messages').orderBy('at').limit(1000).get();
  return snap.docs.map((d) => ({ from: d.data().from, text: d.data().text, at: d.data().at }));
}
