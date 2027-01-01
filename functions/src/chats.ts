// Keeps the chat limit fair: quiet conversations close, and matches that
// waited too long for room lapse. Runs once a day with proposal expiry.
import { FieldPath, FieldValue, QueryDocumentSnapshot, Timestamp } from 'firebase-admin/firestore';
import * as R from './rules';
import { db, forgetJourney, limits, logPair, notify, openWaitingChats } from './shared';

const PAGE = 300;

export async function tidyChats(nowMillis: number): Promise<void> {
  const lim = await limits();
  const freed = new Set<string>();

  // Open chats with no message for chatIdleDays. A pair that shared numbers
  // has likely moved to the phone, so it is left alone.
  let last: QueryDocumentSnapshot | undefined;
  for (;;) {
    let q = db.collection('matches').where('status', '==', 'active').orderBy(FieldPath.documentId()).limit(PAGE);
    if (last) q = q.startAfter(last);
    const page = await q.get();
    for (const doc of page.docs) {
      if (!idle(doc.data(), nowMillis, lim.chatIdleDays)) continue;
      const closed = await db.runTransaction(async (tx) => {
        const m = (await tx.get(doc.ref)).data();
        if (m?.status !== 'active' || !idle(m, nowMillis, lim.chatIdleDays)) return false;
        if ((await tx.get(db.doc(`contactShares/${doc.id}`))).exists) return false;
        tx.update(doc.ref, { status: 'closed', closedReason: 'idle', endedAt: FieldValue.serverTimestamp() });
        const [a, b] = m.users as string[];
        forgetJourney(tx, a, b);
        const text = 'No messages for a long while, so it closed to make room.';
        notify(tx, a, 'match', 'A quiet conversation was closed', text, `/chat/${b}`);
        notify(tx, b, 'match', 'A quiet conversation was closed', text, `/chat/${a}`);
        logPair(tx, a, b, 'chat_closed', { reason: 'idle' });
        return true;
      });
      if (closed) (doc.data().users as string[]).forEach((u) => freed.add(u));
    }
    if (page.size < PAGE) break;
    last = page.docs[page.docs.length - 1];
  }

  // Matches still waiting for room after chatWaitDays.
  const waiting = await db.collection('matches').where('status', '==', 'waiting').limit(1000).get();
  for (const doc of waiting.docs) {
    const until = (doc.data().waitUntil as Timestamp | undefined)?.toMillis();
    if (until === undefined || until > nowMillis) continue;
    const lapsed = await db.runTransaction(async (tx) => {
      const m = (await tx.get(doc.ref)).data();
      if (m?.status !== 'waiting') return false;
      tx.update(doc.ref, { status: 'lapsed', endedAt: FieldValue.serverTimestamp() });
      const [a, b] = m.users as string[];
      const text = 'There was no room for this chat in time.';
      notify(tx, a, 'match', 'A match could not start', text, `/match/${b}`);
      notify(tx, b, 'match', 'A match could not start', text, `/match/${a}`);
      logPair(tx, a, b, 'chat_lapsed');
      return true;
    });
    if (lapsed) (doc.data().users as string[]).forEach((u) => freed.add(u));
  }

  for (const uid of freed) await openWaitingChats(uid);

  // Until 29 December 2026 a block was written on the match, where the blocked
  // member could read it. It now looks like any conversation somebody ended.
  const told = await db.collection('matches').where('status', '==', 'blocked').limit(PAGE).get();
  await Promise.all(told.docs.map((d) => d.ref.update({ status: 'closed' })));
}

function idle(m: Record<string, any>, nowMillis: number, days: number): boolean {
  // Both said yes at the end of the journey: they are planning a nikah, not idle.
  if (m.agreedAt) return false;
  const opened = (m.openedAt ?? m.createdAt) as Timestamp | undefined;
  return R.isChatIdle((m.lastMessageAt as Timestamp | undefined)?.toMillis(), opened?.toMillis(), nowMillis, days);
}
