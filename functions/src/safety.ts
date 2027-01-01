import { randomBytes } from 'node:crypto';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { tryBlurCopies } from './photos';
import * as R from './rules';
import {
  accountRef, approvedUid, audit, blockRef, closeMatch, countAttention, db, idArg, limits, logEvent, notify, rateLimit, refundCredit,
  reviewerUid, stringArg, tellTeam, uidOf,
} from './shared';

export const updatePrivacy = onCall({ memory: '512MiB' }, async (req) => {
  const uid = approvedUid(req);
  const update: Record<string, unknown> = {};
  if (typeof req.data?.nearbyOptIn === 'boolean') update.nearbyOptIn = req.data.nearbyOptIn;
  if (typeof req.data?.allowContactRequests === 'boolean') update.allowContactRequests = req.data.allowContactRequests;
  if (req.data?.photoPrivacy === 'everyone' || req.data?.photoPrivacy === 'matches') update.photoPrivacy = req.data.photoPrivacy;
  if (typeof req.data?.showCaste === 'boolean') update.showCaste = req.data.showCaste;
  if (typeof req.data?.allowFamilyShare === 'boolean') update.allowFamilyShare = req.data.allowFamilyShare;
  if (typeof req.data?.showOnline === 'boolean') update.showOnline = req.data.showOnline;
  // Browsing privately belongs to the account: it is never part of the public card.
  const browse = typeof req.data?.browsePrivately === 'boolean' ? req.data.browsePrivately as boolean : undefined;
  if (Object.keys(update).length === 0 && browse === undefined) throw new HttpsError('invalid-argument', 'Nothing to change.');
  // Masking shows blurred copies to anyone not matched, so they are made now. Without them the photos stay hidden.
  const profileUpdate: Record<string, unknown> = { ...update };
  if (update.photoPrivacy === 'matches') {
    const paths: string[] = (await db.doc(`profiles/${uid}`).get()).data()?.photoPaths ?? [];
    const blur = await tryBlurCopies(uid, paths);
    profileUpdate.blurPaths = blur.length > 0 ? blur : FieldValue.delete();
  }
  await Promise.all([
    ...(Object.keys(update).length > 0
      ? [db.doc(`profiles/${uid}`).update(profileUpdate), db.doc(`drafts/${uid}`).set(update, { merge: true })]
      : []),
    ...(browse === undefined ? [] : [accountRef(uid).set({ browsePrivately: browse }, { merge: true })]),
  ]);
  return { ok: true };
});

/**
 * Who the member is looking for. Private, so it needs no review and takes
 * effect at once. The whole set is replaced: a field left out means any.
 */
export const updatePartnerPrefs = onCall(async (req) => {
  const uid = approvedUid(req);
  const { prefs, problems } = R.parsePartnerPrefs(req.data);
  if (problems.length > 0) throw new HttpsError('invalid-argument', problems[0]);
  const profile: Record<string, unknown> = {};
  const draft: Record<string, unknown> = {};
  for (const key of R.PARTNER_PREF_KEYS) {
    profile[key] = prefs[key] ?? FieldValue.delete();
    draft[key] = prefs[key] ?? null;
  }
  await Promise.all([db.doc(`profiles/${uid}`).update(profile), db.doc(`drafts/${uid}`).set(draft, { merge: true })]);
  return { ok: true };
});

/**
 * Called when the app opens and every two minutes while it is in use. Stale
 * profiles leave discovery, and a recent one shows as live.
 */
export const touchActive = onCall(async (req) => {
  const uid = approvedUid(req);
  const profile = db.doc(`profiles/${uid}`);
  const snap = await profile.get();
  if (snap.exists) await profile.update({ lastActiveAt: FieldValue.serverTimestamp() });
  // An app visit at most once an hour, so the history stays readable.
  const last = (snap.data()?.lastActiveAt as FirebaseFirestore.Timestamp | undefined)?.toMillis() ?? 0;
  if (Date.now() - last > 3600000) await logEvent(null, uid, 'app_opened');
  return { ok: true };
});

export const unmatch = onCall(async (req) => {
  const uid = approvedUid(req);
  const other = idArg(req.data?.other, 'other');
  const before = await closeMatch(uid, other, 'closed', uid);
  if (before === 'active' || before === 'waiting') {
    // A kind word, never a reason, and never that someone else took the place.
    const batch = db.batch();
    notify(batch, other, 'match', 'A conversation has ended',
      'It was closed with respect. May Allah write what is best for you.', `/chat/${uid}`);
    await batch.commit();
  }
  return { ok: true };
});

/** Whether these two have a match, a proposal or a contact request, in either direction. */
async function connected(uid: string, other: string): Promise<boolean> {
  const there = R.proposalId(uid, other);
  const back = R.proposalId(other, uid);
  const links = await db.getAll(...[
    `matches/${R.pairId(uid, other)}`, `proposals/${there}`, `proposals/${back}`, `contactRequests/${there}`, `contactRequests/${back}`,
  ].map((p) => db.doc(p)));
  return links.some((l) => l.exists);
}

export const blockProfile = onCall(async (req) => {
  const uid = uidOf(req);
  const target = idArg(req.data?.target, 'target');
  if (target === uid) throw new HttpsError('invalid-argument', 'You cannot block yourself.');
  await rateLimit(uid, 'block', 100, 86400000);
  // Someone without an approved profile may block only people they already have a connection with, such as a
  // member on hold ending a chat. Otherwise the blocked list would tell anyone a member's first name.
  if (req.auth?.token.approved !== true && !(await connected(uid, target))) {
    throw new HttpsError('not-found', 'This profile is unavailable.');
  }
  await blockRef(uid, target).set({ target, createdAt: FieldValue.serverTimestamp() });
  // Only in the history of the one who blocked.
  await logEvent(null, uid, 'blocked', target);
  // The other one can read their match, so it only says the conversation was ended, as when somebody unmatches.
  await closeMatch(uid, target, 'closed', uid);
  await Promise.all([
    accountRef(uid).collection('bookmarks').doc(target).delete(),
    accountRef(target).collection('bookmarks').doc(uid).delete(),
  ]);
  // Nothing already in flight may survive the block, in either direction.
  await Promise.all([R.proposalId(uid, target), R.proposalId(target, uid)].map((id) => db.runTransaction(async (tx) => {
    const ref = db.doc(`contactRequests/${id}`);
    const request = (await tx.get(ref)).data();
    if (request?.status !== 'pending') return;
    const acc = (await tx.get(accountRef(request.from))).data();
    tx.update(ref, { status: 'closed' });
    refundCredit(tx, request.from, acc, request, id);
  })));
  const pending = [R.proposalId(uid, target), R.proposalId(target, uid)];
  await Promise.all(pending.map((id) => db.runTransaction(async (tx) => {
    const ref = db.doc(`proposals/${id}`);
    const p = (await tx.get(ref)).data();
    if (p?.status !== 'pending') return;
    const recipient = await tx.get(db.doc(`profiles/${p.to}`));
    tx.update(ref, { status: 'declined' });
    countAttention(tx, recipient, { pendingIn: -1 });
  })));
  return { ok: true };
});

export const listBlocks = onCall(async (req) => {
  const uid = uidOf(req);
  const blocks = await accountRef(uid).collection('blocks').limit(200).get();
  const profiles = await Promise.all(blocks.docs.map((d) => db.doc(`profiles/${d.id}`).get()));
  return {
    blocks: blocks.docs.map((d, i) => ({ id: d.id, name: String(profiles[i].data()?.name ?? 'Member').split(' ')[0] })),
  };
});

/** Lifts the block only. A closed match or declined proposal stays closed. */
export const unblockProfile = onCall(async (req) => {
  const uid = uidOf(req);
  const target = idArg(req.data?.target, 'target');
  await blockRef(uid, target).delete();
  await logEvent(null, uid, 'unblocked', target);
  return { ok: true };
});

export const reportProfile = onCall(async (req) => {
  const uid = approvedUid(req);
  const target = idArg(req.data?.target, 'target');
  if (target === uid) throw new HttpsError('invalid-argument', 'You cannot report yourself.');
  const reason = req.data?.reason;
  if (!R.REPORT_REASONS.includes(reason)) throw new HttpsError('invalid-argument', 'Choose a reason.');
  const details = req.data?.details === undefined ? '' : stringArg(req.data.details, 'details', R.REPORT_DETAILS_MAX);
  const context = req.data?.context === 'conversation' ? 'conversation' : 'profile';
  await rateLimit(uid, 'report', 10, 86400000);
  const ref = db.doc(`reports/${R.proposalId(uid, target)}`);
  // One document per reporter and target, so one member cannot trigger a hold
  // alone, and a closed report stays closed.
  const created = await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return false;
    tx.set(ref, {
      reporter: uid, target, reason, details, context, status: 'open', ref: randomBytes(8).toString('hex'),
      createdAt: FieldValue.serverTimestamp(),
    });
    return true;
  });
  // Only in the reporter's history: the reported member never learns who.
  if (created) await logEvent(null, uid, 'reported', target, { reason, context });
  if (created) await applyReportCount(target);
  if (created) await tellOfReport(ref, reason);
  return { ok: true };
});

/** Tells the team about a new report. Its link never says who made it, and the reported person is never told. */
export async function tellOfReport(ref: FirebaseFirestore.DocumentReference, reason: string): Promise<void> {
  const doc = await ref.get();
  await tellTeam('report', R.REPORT_REASONS_HIGH.includes(reason) ? 'New report, high priority' : 'New report',
    'Open it to see what happened.', `/team/report/${await publicReportId(doc)}`, doc.data()?.target);
}

/** Holds a profile once enough different members have reported it. */
async function applyReportCount(target: string): Promise<void> {
  const reports = await db.collection('reports').where('target', '==', target).where('status', '==', 'open').count().get();
  const count = reports.data().count;
  const profile = db.doc(`profiles/${target}`);
  const snap = await profile.get();
  if (!snap.exists) return;
  const hold = R.shouldHold(count, await limits());
  if (!hold || snap.data()?.held === true) {
    await profile.update({ reportCount: count });
    return;
  }
  const batch = db.batch();
  batch.update(profile, { live: false, held: true, reportCount: count });
  batch.set(accountRef(target), { held: true }, { merge: true });
  notify(batch, target, 'review', 'Your profile is being reviewed', 'Our team is taking a look. You will hear from us soon.', '/review/status');
  await batch.commit();
  await setApproved(target, false);
}

async function setApproved(uid: string, approved: boolean): Promise<void> {
  const user = await getAuth().getUser(uid).catch(() => null);
  if (user) await getAuth().setCustomUserClaims(uid, { ...(user.customClaims ?? {}), approved });
}

/**
 * The id staff see for a report. A report's document id is `reporter_target`,
 * so it would name the reporter. This is the target plus a random reference
 * stored on the report, which says nothing about who made it.
 */
export async function publicReportId(doc: FirebaseFirestore.QueryDocumentSnapshot | FirebaseFirestore.DocumentSnapshot): Promise<string> {
  let ref = doc.data()?.ref as string | undefined;
  if (!ref) {
    // In a transaction, so two staff opening the list at once agree on one reference.
    ref = await db.runTransaction(async (tx) => {
      const existing = (await tx.get(doc.ref)).data()?.ref as string | undefined;
      if (existing) return existing;
      const fresh = randomBytes(8).toString('hex');
      tx.update(doc.ref, { ref: fresh });
      return fresh;
    });
  }
  return `${doc.data()?.target}.${ref}`;
}

/** Finds a report by its public id, or by its document id for older callers. */
async function reportRef(id: unknown): Promise<FirebaseFirestore.DocumentReference> {
  const raw = stringArg(id, 'id', 200);
  const m = /^([A-Za-z0-9_-]{1,128})\.([0-9a-f]{16})$/.exec(raw);
  if (!m) return db.doc(`reports/${idArg(raw, 'id')}`);
  const hit = await db.collection('reports').where('target', '==', m[1]).where('ref', '==', m[2]).limit(1).get();
  if (hit.empty) throw new HttpsError('not-found', 'Report not found.');
  return hit.docs[0].ref;
}

export const listReports = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const open = await db.collection('reports').where('status', '==', 'open').orderBy('createdAt').limit(50).get();
  const visible = open.docs.filter((d) => d.data().target !== reviewer);
  const profiles = await Promise.all(visible.map((d) => db.doc(`profiles/${d.data().target}`).get()));
  return {
    // The reporter stays out of this list, so a decision cannot be swayed by who reported.
    reports: await Promise.all(visible.map(async (d, i) => ({
      id: await publicReportId(d), target: d.data().target, name: profiles[i].data()?.name ?? '', reason: d.data().reason,
      details: d.data().details ?? '', context: d.data().context ?? 'profile', held: profiles[i].data()?.held === true,
      count: profiles[i].data()?.reportCount ?? 0,
    }))),
  };
});

export const resolveReport = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const ref = await reportRef(req.data?.id);
  const status = R.REPORT_DECISIONS[req.data?.decision];
  if (!status) throw new HttpsError('invalid-argument', 'Unknown decision.');
  const note = req.data?.note === undefined ? '' : stringArg(req.data.note, 'note', 300);
  await db.runTransaction(async (tx) => {
    const report = (await tx.get(ref)).data();
    if (!report) throw new HttpsError('not-found', 'Report not found.');
    if (report.target === reviewer) throw new HttpsError('permission-denied', 'You cannot decide a report about yourself.');
    if (report.status !== 'open') throw new HttpsError('failed-precondition', 'This report was already decided.');
    tx.update(ref, { status, note, resolvedAt: FieldValue.serverTimestamp() });
    // The document id names the reporter, so the log keeps only the public reference.
    audit(tx, reviewer, `report_${req.data.decision}`, report.target, report.ref ?? '');
  });
  return { ok: true };
});

export const releaseHold = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  if (uid === reviewer) throw new HttpsError('permission-denied', 'You cannot release your own hold.');
  const account = (await accountRef(uid).get()).data() ?? {};
  // A suspended member stays hidden. Lifting the suspension restores them.
  if (account.suspended === true) {
    throw new HttpsError('failed-precondition', 'This member is suspended. An admin must lift the suspension.');
  }
  // Only the hold goes. A profile the team rejected, or its owner paused, stays hidden.
  const released: R.Standing = { ...account, held: false };
  const live = R.showsProfile(released);
  const batch = db.batch();
  batch.update(db.doc(`profiles/${uid}`), { live, held: FieldValue.delete(), reportCount: 0 });
  batch.set(accountRef(uid), { held: FieldValue.delete() }, { merge: true });
  audit(batch, reviewer, 'hold_released', uid);
  if (live) notify(batch, uid, 'review', 'Your profile is live again', 'Our review is finished.', '/home/discovery');
  await batch.commit();
  await setApproved(uid, R.inGoodStanding(released));
  return { ok: true };
});
