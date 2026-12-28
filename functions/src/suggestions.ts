// Scheduled notifications that bring members back without crowding them:
// a profile of the day, a reminder before a proposal closes, a weekly digest
// of new members who fit, and one nudge to finish an unfinished profile.
// Each job is safe to run twice: what it sent is recorded first.
import { getAuth, UserRecord } from 'firebase-admin/auth';
import { Timestamp } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { rankOf, scoreInputOf, seenOf } from './cards';
import * as R from './rules';
import { accountRef, db, limits, notify } from './shared';

const IST = 'Asia/Kolkata';
/** Members handled at once, so a big run stays within the database's limits. */
const PARALLEL = 10;

async function inBatches<T>(items: T[], run: (item: T) => Promise<void>): Promise<void> {
  for (let i = 0; i < items.length; i += PARALLEL) {
    await Promise.all(items.slice(i, i + PARALLEL).map((item) => run(item).catch((e) => {
      console.error('suggestion failed', e);
    })));
  }
}

/** Everyone the member must never be suggested: blocks either way, proposals (not withdrawn ones), matches, hidden. */
async function excludedFor(uid: string, now: number): Promise<Set<string>> {
  const [blocksOut, blocksIn, hidden, sent, received, matches] = await Promise.all([
    accountRef(uid).collection('blocks').get(),
    db.collectionGroup('blocks').where('target', '==', uid).get(),
    accountRef(uid).collection('hidden').get(),
    db.collection('proposals').where('from', '==', uid).select('to', 'status').limit(2000).get(),
    db.collection('proposals').where('to', '==', uid).select('from', 'status').limit(2000).get(),
    db.collection('matches').where('users', 'array-contains', uid).select('users').limit(2000).get(),
  ]);
  const live = (d: FirebaseFirestore.QueryDocumentSnapshot) => R.proposalHidesFromDiscovery(d.data().status);
  return new Set<string>([
    uid,
    ...blocksOut.docs.map((d) => d.id),
    ...blocksIn.docs.map((d) => d.ref.parent.parent!.id),
    ...hidden.docs.filter((d) => (d.data().until as Timestamp).toMillis() > now).map((d) => d.id),
    ...sent.docs.filter(live).map((d) => d.data().to as string),
    ...received.docs.filter(live).map((d) => d.data().from as string),
    ...matches.docs.flatMap((d) => d.data().users as string[]),
  ]);
}

/** Live members of the other gender, newest first. */
async function othersOf(me: Record<string, any>, sinceMs?: number, limit = 180) {
  let q = db.collection('profiles')
    .where('gender', '==', me.gender === 'male' ? 'female' : 'male')
    .where('live', '==', true);
  if (sinceMs !== undefined) q = q.where('approvedAt', '>=', Timestamp.fromMillis(sinceMs));
  return (await q.orderBy('approvedAt', 'desc').limit(limit).get()).docs;
}

// ─── Profile of the day ────────────────────────────────────────────────────

/**
 * Picks one unseen profile that fits [uid] both ways and tells them. The pick
 * is free to view, shows first on Today for a day, and is never picked again.
 */
export async function offerProfileOfDay(uid: string, me: Record<string, any>, now: Date): Promise<string | null> {
  const t = now.getTime();
  if (!R.recentlyActive((me.lastActiveAt as Timestamp | undefined)?.toMillis(), t)) return null;
  const day = R.dayKey(now);
  const acc = (await accountRef(uid).get()).data() ?? {};
  if (acc.profileOfDay?.day === day) return null;
  const lim = await limits();
  if (!lim.featureProfileOfDay) return null;
  const [excluded, viewed, picked, others] = await Promise.all([
    excludedFor(uid, t),
    accountRef(uid).collection('viewed').get(),
    accountRef(uid).collection('potd').get(),
    othersOf(me),
  ]);
  const seen = new Set(viewed.docs.map((d) => d.id));
  const mine = { prefs: R.parsePartnerPrefs(me).prefs, seen: seenOf(me, now) };
  const viewer = scoreInputOf(me, now);
  const candidates = others.flatMap((doc) => {
    const d = doc.data();
    if (excluded.has(doc.id) || seen.has(doc.id)) return [];
    const lastActive = (d.lastActiveAt as Timestamp | undefined)?.toMillis();
    if (lastActive !== undefined && t - lastActive > lim.staleDays * 86400000) return [];
    if (!R.mutuallyCompatible(mine, { prefs: R.parsePartnerPrefs(d).prefs, seen: seenOf(d, now) })) return [];
    const score = R.mutualScore(viewer, scoreInputOf(d, now));
    return [{ id: doc.id, score, rank: rankOf(score, d, now, mine.prefs) }];
  });
  const pick = R.pickProfileOfDay(candidates, new Set(picked.docs.map((d) => d.id)));
  if (!pick) return null;
  const batch = db.batch();
  batch.set(accountRef(uid), { profileOfDay: { id: pick, day, at: Timestamp.fromMillis(t) } }, { merge: true });
  batch.set(accountRef(uid).collection('potd').doc(pick), { target: pick, day, at: Timestamp.fromMillis(t) });
  // A gift: it does not use one of the free views.
  batch.set(accountRef(uid).collection('viewed').doc(pick), { target: pick, at: Timestamp.fromMillis(t) });
  notify(batch, uid, 'suggestion', 'Your profile of the day is ready', 'Open Nikah to see who we picked for you.', '/home/discovery');
  await batch.commit();
  return pick;
}

export const sendProfileOfDay = onSchedule({ schedule: '0 19 * * *', timeZone: IST, timeoutSeconds: 540 }, async () => {
  const now = new Date();
  const members = await db.collection('profiles').where('live', '==', true).get();
  await inBatches(members.docs, async (m) => { await offerProfileOfDay(m.id, m.data(), now); });
});

// ─── Weekly digest ─────────────────────────────────────────────────────────

/** How many members approved this week fit [uid] both ways. Tells them if any. */
export async function sendDigestTo(uid: string, me: Record<string, any>, now: Date): Promise<number> {
  const t = now.getTime();
  if (!R.recentlyActive((me.lastActiveAt as Timestamp | undefined)?.toMillis(), t)) return 0;
  const week = R.weekKey(now);
  if (!(await limits()).featureWeeklyDigest) return 0;
  if ((await accountRef(uid).get()).data()?.digestWeek === week) return 0;
  const [excluded, newcomers] = await Promise.all([excludedFor(uid, t), othersOf(me, t - 7 * 86400000, 500)]);
  const mine = { prefs: R.parsePartnerPrefs(me).prefs, seen: seenOf(me, now) };
  const fits = newcomers.filter((doc) => !excluded.has(doc.id)
    && R.mutuallyCompatible(mine, { prefs: R.parsePartnerPrefs(doc.data()).prefs, seen: seenOf(doc.data(), now) })).length;
  if (fits === 0) return 0;
  const batch = db.batch();
  batch.set(accountRef(uid), { digestWeek: week }, { merge: true });
  notify(batch, uid, 'suggestion', 'New members match your preferences', 'See who joined this week.', '/home/discovery');
  await batch.commit();
  return fits;
}

export const sendWeeklyDigest = onSchedule({ schedule: '0 10 * * 0', timeZone: IST, timeoutSeconds: 540 }, async () => {
  const now = new Date();
  const members = await db.collection('profiles').where('live', '==', true).get();
  await inBatches(members.docs, async (m) => { await sendDigestTo(m.id, m.data(), now); });
});

// ─── A proposal about to close ─────────────────────────────────────────────

/** Reminds receivers of proposals closing within two days, once each. */
export async function remindClosingProposals(now: Date): Promise<number> {
  const t = now.getTime();
  const due = await db.collection('proposals').where('status', '==', 'pending')
    .where('expiresAt', '>', Timestamp.fromMillis(t))
    .where('expiresAt', '<=', Timestamp.fromMillis(t + 2 * 86400000)).limit(500).get();
  let sent = 0;
  await inBatches(due.docs, async (p) => {
    const d = p.data();
    if (!R.dueForProposalReminder((d.expiresAt as Timestamp).toMillis(), t, d.reminded === true)) return;
    const batch = db.batch();
    batch.update(p.ref, { reminded: true });
    notify(batch, d.to, 'proposal', 'A proposal is waiting for your answer', 'It closes in 2 days unless you answer.', '/home/proposals');
    await batch.commit();
    sent++;
  });
  return sent;
}

export const remindPendingProposals = onSchedule({ schedule: '0 11 * * *', timeZone: IST }, async () => {
  await remindClosingProposals(new Date());
});

// ─── Finish your profile ───────────────────────────────────────────────────

/** One nudge to a member who signed up two days ago and has not sent a profile for review. */
export async function nudgeIfUnfinished(user: Pick<UserRecord, 'uid' | 'customClaims'> & { createdAt: number }, now: Date): Promise<boolean> {
  if (!R.inNudgeWindow(user.createdAt, now.getTime())) return false;
  if (user.customClaims?.approved === true || user.customClaims?.reviewer === true) return false;
  // Here to answer questions, not to find a match.
  if (user.customClaims?.scholar === true) return false;
  const [acc, submission] = await Promise.all([accountRef(user.uid).get(), db.doc(`submissions/${user.uid}`).get()]);
  const a = acc.data() ?? {};
  // Already sent, already nudged, or here only as family: nothing to finish.
  if (submission.exists || a.nudgedAt || a.familyOf || (a.stage && a.stage !== 'draft')) return false;
  const batch = db.batch();
  batch.set(accountRef(user.uid), { nudgedAt: Timestamp.fromMillis(now.getTime()) }, { merge: true });
  notify(batch, user.uid, 'nudge', 'Finish your profile', 'Add your photos and ID, then send it for review.', '/home/discovery');
  await batch.commit();
  return true;
}

export const nudgeUnfinishedProfiles = onSchedule({ schedule: '0 12 * * *', timeZone: IST, timeoutSeconds: 540 }, async () => {
  const now = new Date();
  let pageToken: string | undefined;
  do {
    const page = await getAuth().listUsers(1000, pageToken);
    const recent = page.users
      .map((u) => ({ uid: u.uid, customClaims: u.customClaims, createdAt: Date.parse(u.metadata.creationTime) }))
      .filter((u) => R.inNudgeWindow(u.createdAt, now.getTime()));
    await inBatches(recent, async (u) => { await nudgeIfUnfinished(u, now); });
    pageToken = page.pageToken;
  } while (pageToken);
});
