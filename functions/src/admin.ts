// The admin website. Every action is checked and logged here: the website
// holds no power of its own, it only asks.
//
// Roles: a reviewer decides profiles, documents and reports, and can hold a
// profile. An admin can also suspend, delete, grant, manage staff and change
// settings. The owners in ADMIN_EMAILS become admins on first sign-in.
//
// Private messages are never readable here. See docs/SAFETY_ESCALATION.md.
import { getAuth, UserRecord } from 'firebase-admin/auth';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { startDeletion } from './account';
import { legalHoldOf } from './legal';
import { takeUpExpertInvite } from './qa';
import { publicReportId } from './safety';
import * as R from './rules';
import { getStorage } from 'firebase-admin/storage';
import {
  accountRef, adminUid, anyUid, audit, banIdentities, closeMatch, db, idArg, isOwnerRequest, ledger, limits, mirrorPremium, notify, readUrl, reviewerUid,
  stringArg, uidOf,
} from './shared';

const DAY = 86400000;
const owners = (): string[] => R.parseAdminEmails(process.env.ADMIN_EMAILS);

/** Staff never act on their own account from here. */
function notSelf(actor: string, target: string): void {
  if (actor === target) throw new HttpsError('permission-denied', 'You cannot do this to your own account.');
}

const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);

async function setApprovedClaim(uid: string, approved: boolean): Promise<void> {
  const user = await getAuth().getUser(uid).catch(() => null);
  if (user) await getAuth().setCustomUserClaims(uid, { ...(user.customClaims ?? {}), approved });
}

/** An invitation to the team, kept under the email until its person proves it. An email may hold a slash. */
const inviteRef = (email: string) => db.doc(`staffInvites/${encodeURIComponent(email)}`);

/** Who is signed in to the admin website, and what they may do. */
export const adminSession = onCall(async (req) => {
  const uid = anyUid(req);
  const token = req.auth!.token;
  let role = R.roleOf(token as Record<string, unknown>);
  let promoted = false;
  if (role !== 'admin' && R.isOwner(token.email, token.email_verified, owners())) {
    const user = await getAuth().getUser(uid);
    await getAuth().setCustomUserClaims(uid, R.claimsForRole(user.customClaims, 'admin'));
    await db.doc(`staff/${uid}`).set({
      email: token.email, role: 'admin', owner: true, addedBy: 'ADMIN_EMAILS', updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    const batch = db.batch();
    audit(batch, uid, 'owner_promoted', uid);
    await batch.commit();
    role = 'admin';
    promoted = true;
  }
  // An invitation is taken up by whoever proves the address: Google, or the link in our email.
  if (role === 'none' && token.email && token.email_verified === true) {
    const email = token.email.toLowerCase();
    const invite = (await inviteRef(email).get()).data();
    const given = R.invitedRole(invite, Date.now());
    if (given) {
      const user = await getAuth().getUser(uid);
      await getAuth().setCustomUserClaims(uid, R.claimsForRole(user.customClaims, given));
      const batch = db.batch();
      batch.set(db.doc(`staff/${uid}`), { email, role: given, addedBy: invite!.by, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
      batch.delete(inviteRef(email));
      audit(batch, uid, 'invite_accepted', uid, `${email}, ${given}`);
      await batch.commit();
      role = given;
      promoted = true;
    }
  }
  // A scholar or other expert the owner added by email may start here as well as in the app.
  const scholar = token.scholar === true || (!R.isUnprovedPassword(token) && await takeUpExpertInvite(uid, token));
  if (scholar && token.scholar !== true) promoted = true;
  // The app reads the new claims after refreshing its token.
  return {
    uid, email: token.email ?? null, role, promoted, owner: R.isOwner(token.email, token.email_verified, owners()),
    scholar,
  };
});

async function count(query: FirebaseFirestore.Query): Promise<number> {
  return (await query.count().get()).data().count;
}

export const adminStats = onCall(async (req) => {
  reviewerUid(req);
  const now = Date.now();
  let users = 0;
  let newThisWeek = 0;
  let disabled = 0;
  const joined: number[] = [];
  let pageToken: string | undefined;
  // Counted from sign-in records, so people who never finished a profile count too.
  for (let page = 0; page < 20; page++) {
    const res = await getAuth().listUsers(1000, pageToken);
    for (const u of res.users) {
      users++;
      const created = Date.parse(u.metadata.creationTime);
      if (now - created < 7 * DAY) newThisWeek++;
      if (now - created < 15 * DAY) joined.push(created);
      if (u.disabled) disabled++;
    }
    pageToken = res.pageToken;
    if (!pageToken) break;
  }
  const since = Timestamp.fromMillis(now - 30 * DAY);
  const [
    submitted, approved, changes, rejected, live, held, queue, edits, reports, documents,
    activeMatches, pendingProposals, purchases, deletions, suspended, qaReview, qaAnswered, support,
  ] = await Promise.all([
    count(db.collection('accounts').where('stage', '==', 'submitted')),
    count(db.collection('accounts').where('stage', '==', 'approved')),
    count(db.collection('accounts').where('stage', '==', 'changes_requested')),
    count(db.collection('accounts').where('stage', '==', 'rejected')),
    count(db.collection('profiles').where('live', '==', true)),
    count(db.collection('profiles').where('held', '==', true)),
    count(db.collection('submissions')),
    count(db.collection('accounts').where('editsPending', '==', true)),
    count(db.collection('reports').where('status', '==', 'open')),
    count(db.collectionGroup('documents').where('status', 'in', ['pending', 'under_review'])),
    count(db.collection('matches').where('status', '==', 'active')),
    count(db.collection('proposals').where('status', '==', 'pending')),
    count(db.collection('purchases').where('createdAt', '>=', since)),
    count(db.collection('deletionRequests').where('status', '==', 'pending')),
    count(db.collection('accounts').where('suspended', '==', true)),
    count(db.collection('qa').where('status', '==', 'review')),
    count(db.collection('qa').where('status', '==', 'answered')),
    count(db.collection('support').where('waiting', '==', true)),
  ]);
  // The last two weeks, day by day, and how long the oldest profile has waited.
  const fortnight = Timestamp.fromMillis(now - 15 * DAY);
  const [approvals, reported, oldest] = await Promise.all([
    db.collection('profiles').where('approvedAt', '>=', fortnight).select('approvedAt').get(),
    db.collection('reports').where('createdAt', '>=', fortnight).select('createdAt').get(),
    db.collection('submissions').orderBy('createdAt').limit(1).get(),
  ]);
  const times = (snap: FirebaseFirestore.QuerySnapshot, field: string) =>
    snap.docs.map((d) => (d.get(field) as Timestamp | undefined)?.toMillis()).filter((t): t is number => t !== undefined);
  return {
    trend: {
      signups: R.dailyCounts(joined, now),
      approvals: R.dailyCounts(times(approvals, 'approvedAt'), now),
      reports: R.dailyCounts(times(reported, 'createdAt'), now),
    },
    oldestWaitingAt: (oldest.docs[0]?.get('createdAt') as Timestamp | undefined)?.toMillis() ?? null,
    users, newThisWeek, disabled,
    stages: { submitted, approved, changesRequested: changes, rejected },
    live, held, queue, edits, reports, documents, activeMatches, pendingProposals,
    purchasesLast30Days: purchases, deletionsPending: deletions, suspended,
    // Questions for the team to check, and new scholars' answers to read.
    qa: qaReview + qaAnswered,
    // Members waiting for the team to answer them.
    support,
  };
});

/** One line per member in a list. */
async function summary(uid: string, user?: UserRecord | null) {
  const [u, account, profile] = await Promise.all([
    user === undefined ? getAuth().getUser(uid).catch(() => null) : Promise.resolve(user),
    accountRef(uid).get(), db.doc(`profiles/${uid}`).get(),
  ]);
  const a = account.data() ?? {};
  const p = profile.data() ?? {};
  // Before a profile is live, the name they typed is only in their draft.
  const name: string | null = p.name ?? ((await db.doc(`drafts/${uid}`).get()).data()?.fullName || null);
  return {
    uid, name, email: u?.email ?? null, phone: u?.phoneNumber ?? a.phone ?? null,
    stage: a.stage ?? 'draft', live: p.live === true, held: p.held === true, suspended: a.suspended === true,
    disabled: u?.disabled ?? false, gender: p.gender ?? null, createdAt: u ? Date.parse(u.metadata.creationTime) : null,
  };
}

// Everyone who has signed in, newest first. Listing takes one call per thousand
// accounts, so one copy serves page after page for a minute; Refresh asks for a new one.
let signIns: { at: number; users: UserRecord[] } | null = null;
async function allSignIns(fresh: boolean): Promise<UserRecord[]> {
  if (!fresh && signIns && Date.now() - signIns.at < 60000) return signIns.users;
  const users: UserRecord[] = [];
  let token: string | undefined;
  do {
    const page = await getAuth().listUsers(1000, token);
    users.push(...page.users);
    token = page.pageToken;
  } while (token);
  const created = (u: UserRecord) => Date.parse(u.metadata.creationTime);
  users.sort((a, b) => created(b) - created(a) || a.uid.localeCompare(b.uid));
  signIns = { at: Date.now(), users };
  return users;
}

/** Every member, newest first, a page at a time. */
export const adminListMembers = onCall(async (req) => {
  reviewerUid(req);
  const users = await allSignIns(req.data?.fresh === true);
  const { items, ...paging } = R.pageOf(users, req.data?.page, req.data?.pageSize);
  return { members: await Promise.all(items.map((u) => summary(u.uid, u))), ...paging };
});

export const adminSearchMembers = onCall(async (req) => {
  reviewerUid(req);
  const q = R.classifyMemberQuery(req.data?.query);
  if (!q) throw new HttpsError('invalid-argument', 'Search for an email, phone number, account id or name.');
  const auth = getAuth();
  if (q.kind === 'email' || q.kind === 'phone' || q.kind === 'uid') {
    const user = await (q.kind === 'email' ? auth.getUserByEmail(q.value)
      : q.kind === 'phone' ? auth.getUserByPhoneNumber(q.value) : auth.getUser(q.value)).catch(() => null);
    if (user) return { members: [await summary(user.uid, user)] };
    // An account id may outlive its sign-in record, for example during deletion.
    if (q.kind === 'uid' && (await accountRef(q.value).get()).exists) return { members: [await summary(q.value, null)] };
    return { members: [] };
  }
  // Names are stored as written, so try the text as typed and with a capital.
  const variants = [...new Set([q.value, q.value[0].toUpperCase() + q.value.slice(1)])];
  const hits = await Promise.all(variants.map((v) => db.collection('profiles')
    .where('name', '>=', v).where('name', '<=', `${v}`).limit(20).get()));
  const ids = [...new Set(hits.flatMap((h) => h.docs.map((d) => d.id)))].slice(0, 20);
  return { members: await Promise.all(ids.map((id) => summary(id))) };
});

async function signalsFor(uid: string, created: number | null, lim: R.Limits): Promise<R.RiskSignals> {
  const day = R.dayKey(new Date());
  const [open, upheld, system, blockedBy, docs, account, profile] = await Promise.all([
    count(db.collection('reports').where('target', '==', uid).where('status', '==', 'open')),
    count(db.collection('reports').where('target', '==', uid).where('status', '==', 'upheld')),
    db.doc(`reports/system_${uid}`).get(),
    count(db.collectionGroup('blocks').where('target', '==', uid)),
    accountRef(uid).collection('documents').get(),
    accountRef(uid).get(), db.doc(`profiles/${uid}`).get(),
  ]);
  const a = account.data() ?? {};
  return {
    openReports: open, upheldReports: upheld, systemFlags: system.data()?.status === 'open' ? 1 : 0, blockedBy,
    rejectedDocuments: docs.docs.filter((d) => d.data().status === 'rejected').length,
    accountAgeDays: created === null ? null : Math.floor((Date.now() - created) / DAY),
    held: profile.data()?.held === true,
    messagesToday: R.countFor(a.messageDay, a.messageCount, day),
    proposalsToday: R.countFor(a.proposalDay, a.proposalCount, day),
  };
}

/** Everything staff may see about one member. Never their messages. */
export const adminGetMember = onCall(async (req) => {
  reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const lim = await limits();
  const [user, account, profile, draft, documents, reportsAbout, reportsMade, sent, received, matches, purchases, auditTrail, deletion, staff] =
    await Promise.all([
      getAuth().getUser(uid).catch(() => null),
      accountRef(uid).get(), db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get(),
      accountRef(uid).collection('documents').get(),
      db.collection('reports').where('target', '==', uid).limit(50).get(),
      count(db.collection('reports').where('reporter', '==', uid)),
      count(db.collection('proposals').where('from', '==', uid)),
      count(db.collection('proposals').where('to', '==', uid)),
      db.collection('matches').where('users', 'array-contains', uid).limit(200).get(),
      db.collection('purchases').where('uid', '==', uid).orderBy('createdAt', 'desc').limit(20).get(),
      db.collection('auditLogs').where('target', '==', uid).orderBy('at', 'desc').limit(30).get(),
      db.doc(`deletionRequests/${uid}`).get(),
      db.doc(`staff/${uid}`).get(),
    ]);
  // Open and waiting chats, with the other member's first name. Never a message.
  const openChats = matches.docs.filter((m) => ['active', 'waiting'].includes(m.data().status));
  const chatNames = await Promise.all(openChats.map(async (m) => {
    const other = (m.data().users as string[]).find((u) => u !== uid) ?? '';
    const name = (await db.doc(`profiles/${other}`).get()).data()?.name;
    return { other, name: typeof name === 'string' ? name.split(' ')[0] : null };
  }));
  if (!user && !account.exists && !profile.exists) throw new HttpsError('not-found', 'No such member.');
  const created = user ? Date.parse(user.metadata.creationTime) : null;
  const a = account.data() ?? {};
  const p = profile.data() ?? {};
  const [signals, legalHold] = await Promise.all([signalsFor(uid, created, lim), legalHoldOf(uid)]);
  const plain = (v: unknown): unknown => JSON.parse(JSON.stringify(v ?? null, (_, x) => {
    if (x && typeof x === 'object' && typeof x._seconds === 'number') return x._seconds * 1000;
    return x instanceof Timestamp ? x.toMillis() : x;
  }));
  return {
    uid,
    auth: user ? {
      email: user.email ?? null, phone: user.phoneNumber ?? null, disabled: user.disabled,
      providers: user.providerData.map((x) => x.providerId), createdAt: created,
      lastSignInAt: user.metadata.lastSignInTime ? Date.parse(user.metadata.lastSignInTime) : null,
      role: R.roleOf(user.customClaims), approvedClaim: user.customClaims?.approved === true,
    } : null,
    account: {
      stage: a.stage ?? 'draft', held: a.held === true, paused: a.paused === true, suspended: a.suspended === true,
      suspendedReason: a.suspendedReason ?? null, editsPending: a.editsPending === true,
      rejectionReason: a.rejectionReason ?? null, submittedAt: millis(a.submittedAt), approvedAt: millis(a.approvedAt),
      premiumUntil: millis(a.premiumUntil), plan: a.plan ?? null,
      purchasedCredits: a.purchasedCredits ?? 0, creditsSpentThisMonth: R.countFor(a.creditMonth, a.creditsSpent, R.monthKey(new Date())),
      invitedCount: a.invitedCount ?? 0, legalHold: legalHold !== undefined,
    },
    // The stored card holds date of birth and partner preferences. Staff see them; members never do.
    profile: profile.exists ? plain({ ...p, photoPaths: undefined, photoCount: (p.photoPaths ?? []).length }) : null,
    draft: draft.exists ? plain({ ...draft.data(), photos: undefined, photoCount: (draft.data()?.photos ?? []).length }) : null,
    documents: documents.docs.map((d) => ({
      type: d.id, status: d.data().status, count: (d.data().paths ?? []).length,
      submittedAt: millis(d.data().submittedAt), rejectionReason: d.data().rejectionReason ?? null, ...R.uploadList(d.data()),
    })),
    // Who reported stays hidden, as in the app.
    reports: await Promise.all(reportsAbout.docs.map(async (d) => ({
      id: await publicReportId(d), reason: d.data().reason, details: d.data().details ?? '', context: d.data().context ?? 'profile',
      status: d.data().status, system: d.data().reporter === 'system', createdAt: millis(d.data().createdAt),
    }))),
    activity: {
      reportsMade, proposalsSent: sent, proposalsReceived: received,
      proposalsWaitingForThem: p.pendingIn ?? 0, proposalsAnswered: p.answeredIn ?? 0, proposalsLeftToExpire: p.expiredIn ?? 0,
      matches: matches.size, activeMatches: matches.docs.filter((m) => m.data().status === 'active').length,
    },
    chats: openChats.map((m, i) => ({
      other: chatNames[i].other, otherName: chatNames[i].name, status: m.data().status,
      openedAt: millis(m.data().openedAt ?? m.data().createdAt), lastMessageAt: millis(m.data().lastMessageAt),
    })),
    purchases: purchases.docs.map((d) => ({
      id: d.id, productId: d.data().productId, kind: d.data().kind, state: d.data().state,
      platform: d.data().platform, createdAt: millis(d.data().createdAt), expiresAt: d.data().expiresAt ?? null,
    })),
    risk: { ...R.riskScore(signals, lim), signals },
    audit: auditTrail.docs.map((d) => ({ id: d.id, actor: d.data().actor, action: d.data().action, detail: d.data().detail ?? '', at: millis(d.data().at) })),
    deletion: deletion.exists ? { status: deletion.data()?.status, done: deletion.data()?.done ?? [] } : null,
    staffRole: staff.data()?.role ?? null,
  };
});

const HISTORY_PAGE = 50;

/**
 * One member's history, newest first, a page at a time. What they did and
 * what happened to them, with the other member's first name. Never the words
 * of a message or a phone number: the history does not hold them. Who a
 * member reported stays hidden, as everywhere else.
 */
export const adminMemberHistory = onCall(async (req) => {
  reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const before = req.data?.before;
  if (before !== undefined && before !== null && (typeof before !== 'number' || !Number.isSafeInteger(before))) {
    throw new HttpsError('invalid-argument', 'before is invalid.');
  }
  let q = db.collection('events').where('uid', '==', uid).orderBy('at', 'desc');
  if (typeof before === 'number') q = q.startAfter(Timestamp.fromMillis(before));
  const snap = await q.limit(HISTORY_PAGE).get();
  const others = [...new Set(snap.docs.map((d) => d.data()).filter((e) => e.type !== 'reported' && e.other).map((e) => e.other as string))];
  const names = new Map<string, string>();
  await Promise.all(others.map(async (o) => {
    const name = (await db.doc(`profiles/${o}`).get()).data()?.name;
    names.set(o, typeof name === 'string' ? name.split(' ')[0] : '');
  }));
  const events = snap.docs.map((d) => {
    const { uid: _u, type, other, at, ids, nearFit, ...data } = d.data();
    const hidden = type === 'reported';
    return {
      id: d.id, type, at: millis(at),
      other: hidden ? null : other ?? null, otherName: hidden || !other ? null : names.get(other) || null,
      ...(Array.isArray(ids) ? { shown: ids.length, nearFits: Array.isArray(nearFit) ? nearFit.length : 0 } : {}),
      data,
    };
  });
  const last = events[events.length - 1]?.at;
  return { events, before: snap.size === HISTORY_PAGE && last ? last : null };
});

/** A short-lived link to one of a member's profile photos. */
export const adminPhotoUrls = onCall(async (req) => {
  reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const [profile, draft] = await Promise.all([db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get()]);
  const published: string[] = profile.data()?.photoPaths ?? [];
  const pending = R.ownPhotos(draft.data(), uid);
  const sign = (paths: string[]) => Promise.all(paths.map((p) => readUrl(p, 15).catch(() => '')));
  const [pubUrls, draftUrls] = await Promise.all([sign(published), sign(pending)]);
  const pair = (paths: string[], urls: string[]) => paths.map((path, i) => ({ path, url: urls[i] })).filter((x) => x.url);
  return {
    published: pubUrls.filter(Boolean), draft: draftUrls.filter(Boolean),
    // With their paths, so one can be removed.
    items: { published: pair(published, pubUrls), draft: pair(pending, draftUrls) },
  };
});

/**
 * Takes one photo off a member's profile and draft, for a photo that breaks
 * the rules. The member is told why and adds another. Their other photos,
 * and everything else, stay as they are.
 */
export const adminRemovePhoto = onCall(async (req) => {
  const actor = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  notSelf(actor, uid);
  const path = stringArg(req.data?.path, 'path', 300);
  const reason = stringArg(req.data?.reason, 'reason', 300);
  if (path.includes('..') || !(path.startsWith(`photos/${uid}/`) || path.startsWith(`published/${uid}/`))) {
    throw new HttpsError('invalid-argument', 'That photo is not this member\'s.');
  }
  const [profile, draft] = await Promise.all([db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get()]);
  const onProfile = (profile.data()?.photoPaths ?? []).includes(path);
  const inDraft = (draft.data()?.photos ?? []).includes(path);
  if (!onProfile && !inDraft) throw new HttpsError('not-found', 'That photo is no longer there.');
  const batch = db.batch();
  if (onProfile) batch.update(profile.ref, { photoPaths: FieldValue.arrayRemove(path) });
  if (inDraft) batch.update(draft.ref, { photos: FieldValue.arrayRemove(path) });
  audit(batch, actor, 'photo_removed', uid, reason);
  notify(batch, uid, 'review', 'Our team removed a photo', reason, '/profile/edit');
  await batch.commit();
  await getStorage().bucket().file(path).delete().catch(() => undefined);
  return { ok: true };
});

/** Clears one piece of profile text, such as a phone number written in About me. */
export const adminClearField = onCall(async (req) => {
  const actor = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  notSelf(actor, uid);
  const field = R.REMOVABLE_FIELDS[req.data?.field as string];
  if (!field) throw new HttpsError('invalid-argument', 'That part cannot be cleared here.');
  const reason = stringArg(req.data?.reason, 'reason', 300);
  const [profile, draft] = await Promise.all([db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get()]);
  if (!profile.exists && !draft.exists) throw new HttpsError('not-found', 'This member has no profile.');
  const batch = db.batch();
  if (profile.exists) batch.update(profile.ref, { [field[0]]: '' });
  if (draft.exists) batch.update(draft.ref, { [field[1]]: '' });
  audit(batch, actor, 'field_cleared', uid, `${req.data.field}: ${reason}`);
  notify(batch, uid, 'review', 'Our team removed part of your profile', reason, '/profile/edit');
  await batch.commit();
  return { ok: true };
});

/**
 * Ends a conversation for safety, without anyone reading it. Both members
 * are told the team closed it, never who asked.
 */
export const adminCloseChat = onCall(async (req) => {
  const actor = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const other = idArg(req.data?.other, 'other');
  notSelf(actor, uid);
  notSelf(actor, other);
  const reason = stringArg(req.data?.reason, 'reason', 300);
  const before = await closeMatch(uid, other, 'closed', 'team', { closedReason: 'team' });
  if (before !== 'active' && before !== 'waiting') throw new HttpsError('failed-precondition', 'This conversation is not open.');
  const batch = db.batch();
  audit(batch, actor, 'chat_closed', uid, `with ${other}: ${reason}`);
  const text = 'Our team closed this conversation to keep Nikah safe.';
  notify(batch, uid, 'match', 'A conversation has ended', text, `/chat/${other}`);
  notify(batch, other, 'match', 'A conversation has ended', text, `/chat/${uid}`);
  await batch.commit();
  return { ok: true };
});

/** Takes a profile out of discovery for a closer look. Release it from the reports page. */
export const adminHoldProfile = onCall(async (req) => {
  const actor = reviewerUid(req);
  await holdMember(actor, idArg(req.data?.uid, 'uid'), stringArg(req.data?.reason, 'reason', 300));
  return { ok: true };
});

async function holdMember(actor: string, uid: string, reason: string): Promise<void> {
  notSelf(actor, uid);
  const profile = db.doc(`profiles/${uid}`);
  if (!(await profile.get()).exists) throw new HttpsError('failed-precondition', 'This member has no published profile.');
  const batch = db.batch();
  batch.update(profile, { live: false, held: true });
  batch.set(accountRef(uid), { held: true }, { merge: true });
  audit(batch, actor, 'hold_placed', uid, reason);
  notify(batch, uid, 'review', 'Your profile is being reviewed', 'Our team is taking a look. You will hear from us soon.', '/review/status');
  await batch.commit();
  await setApprovedClaim(uid, false);
}

/**
 * Stops a member signing in at all, and hides them. For clear abuse or fraud.
 * Undoing it restores exactly the state the member had.
 */
export const adminSetSuspended = onCall(async (req) => {
  const actor = adminUid(req);
  await suspendMember(
    actor, idArg(req.data?.uid, 'uid'), req.data?.suspended === true, stringArg(req.data?.reason, 'reason', 300),
    req.data?.ban === true,
  );
  return { ok: true };
});

/** With [ban], their phone number and email cannot be used to join again. */
async function suspendMember(actor: string, uid: string, suspend: boolean, reason: string, ban = false): Promise<void> {
  notSelf(actor, uid);
  const user = await getAuth().getUser(uid).catch(() => null);
  if (!user) throw new HttpsError('not-found', 'This member has no sign-in record.');
  if (R.roleOf(user.customClaims) !== 'none') throw new HttpsError('failed-precondition', 'Remove their staff role first.');
  const [account, profile] = await Promise.all([accountRef(uid).get(), db.doc(`profiles/${uid}`).get()]);
  const a = account.data() ?? {};
  const batch = db.batch();
  if (suspend) {
    batch.set(accountRef(uid), {
      suspended: true, suspendedReason: reason, suspendedBy: actor, suspendedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    if (profile.exists) batch.update(profile.ref, { live: false });
  } else {
    batch.set(accountRef(uid), {
      suspended: FieldValue.delete(), suspendedReason: FieldValue.delete(), suspendedBy: FieldValue.delete(), suspendedAt: FieldValue.delete(),
    }, { merge: true });
    if (profile.exists) batch.update(profile.ref, { live: R.showsProfile({ ...a, stage: a.stage ?? 'draft', suspended: false }) });
  }
  audit(batch, actor, suspend ? 'member_suspended' : 'member_unsuspended', uid, reason);
  await batch.commit();
  await getAuth().updateUser(uid, { disabled: suspend });
  if (suspend) {
    await getAuth().revokeRefreshTokens(uid);
    await setApprovedClaim(uid, false);
    if (ban) await banMember(actor, uid, reason);
  } else {
    await setApprovedClaim(uid, a.stage === 'approved' && a.held !== true);
  }
}

async function banMember(actor: string, uid: string, reason: string): Promise<void> {
  const count = await banIdentities(uid, actor, reason);
  const batch = db.batch();
  audit(batch, actor, 'member_banned', R.hashOf(uid), `${count} number${count === 1 ? '' : 's'} or emails: ${reason}`);
  await batch.commit();
}

/** Deletes an account completely, the same way a member's own request does. */
export const adminDeleteMember = onCall(async (req) => {
  const actor = adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  if (req.data?.confirm !== uid) throw new HttpsError('invalid-argument', 'Type the account id to confirm.');
  return { status: await deleteMember(actor, uid, stringArg(req.data?.reason, 'reason', 300), req.data?.ban === true) };
});

/** With [ban], what they signed up with is banned first, while it is still known. */
async function deleteMember(actor: string, uid: string, reason: string, ban = false): Promise<string | undefined> {
  notSelf(actor, uid);
  const user = await getAuth().getUser(uid).catch(() => null);
  if (user && R.roleOf(user.customClaims) !== 'none') throw new HttpsError('failed-precondition', 'Remove their staff role first.');
  if (ban) await banMember(actor, uid, reason);
  const batch = db.batch();
  // The log keeps a hash, so it outlives the account without naming it.
  audit(batch, actor, 'member_deleted', R.hashOf(uid), reason);
  await batch.commit();
  return startDeletion(uid, 'admin');
}

/** Support tool: contact credits and premium days, for a refund or a goodwill gesture. */
export const adminGrant = onCall(async (req) => {
  const actor = adminUid(req);
  await grantMember(
    actor, idArg(req.data?.uid, 'uid'), req.data?.credits ?? 0, req.data?.premiumDays ?? 0,
    stringArg(req.data?.reason, 'reason', 300),
  );
  return { ok: true };
});

async function grantMember(actor: string, uid: string, rawCredits: unknown, rawDays: unknown, reason: string): Promise<void> {
  const credits = rawCredits as number;
  const premiumDays = rawDays as number;
  notSelf(actor, uid);
  if (!Number.isInteger(credits) || credits < -100 || credits > 100) throw new HttpsError('invalid-argument', 'Credits must be from -100 to 100.');
  if (!Number.isInteger(premiumDays) || premiumDays < 0 || premiumDays > 366) throw new HttpsError('invalid-argument', 'Premium days must be from 0 to 366.');
  if (credits === 0 && premiumDays === 0) throw new HttpsError('invalid-argument', 'Nothing to grant.');
  await db.runTransaction(async (tx) => {
    const [acc, profile] = await Promise.all([tx.get(accountRef(uid)), tx.get(db.doc(`profiles/${uid}`))]);
    if (!acc.exists) throw new HttpsError('not-found', 'This member has no account record yet.');
    const a = acc.data() ?? {};
    const update: Record<string, unknown> = {};
    if (credits !== 0) {
      const balance = Math.max(0, a.purchasedCredits ?? 0);
      const delta = Math.max(credits, -balance);
      update.purchasedCredits = balance + delta;
      ledger(tx, uid, delta, 'admin_grant', { by: actor, reason });
    }
    if (premiumDays > 0) {
      const from = Math.max(Date.now(), millis(a.premiumUntil) ?? 0);
      update.premiumUntil = Timestamp.fromMillis(from + premiumDays * DAY);
      update.plan = a.plan ?? 'granted';
    }
    tx.set(accountRef(uid), update, { merge: true });
    if (update.premiumUntil) mirrorPremium(tx, profile, update.premiumUntil as Timestamp);
    audit(tx, actor, 'member_granted', uid, `credits ${credits}, premium days ${premiumDays}: ${reason}`);
    if (credits > 0 || premiumDays > 0) {
      notify(tx, uid, 'subscription', 'A gift from the team', 'Something was added to your account.', '/home/premium');
    }
  });
}

/**
 * One action for many members at once, each done exactly as on their own
 * page, one after another. A failure for one never stops the rest; the
 * result says what happened to each. Deleting asks for "DELETE <count>".
 */
export const adminBulk = onCall({ timeoutSeconds: 540 }, async (req) => {
  const actor = adminUid(req);
  const parsed = R.parseBulk(req.data);
  if (typeof parsed === 'string') throw new HttpsError('invalid-argument', parsed);
  const { uids, action } = parsed;
  const reason = stringArg(req.data?.reason, 'reason', 300);
  const ban = req.data?.ban === true;
  if (action === 'delete' && req.data?.confirm !== R.bulkDeleteWord(uids.length)) {
    throw new HttpsError('invalid-argument', `Type ${R.bulkDeleteWord(uids.length)} to confirm.`);
  }
  const results: { uid: string; ok: boolean; error?: string }[] = [];
  for (const uid of uids) {
    try {
      if (action === 'hold') await holdMember(actor, uid, reason);
      else if (action === 'suspend' || action === 'unsuspend') await suspendMember(actor, uid, action === 'suspend', reason, ban);
      else if (action === 'delete') await deleteMember(actor, uid, reason, ban);
      else await grantMember(actor, uid, req.data?.credits ?? 0, req.data?.premiumDays ?? 0, reason);
      results.push({ uid, ok: true });
    } catch (e) {
      results.push({ uid, ok: false, error: e instanceof HttpsError ? e.message : 'Something went wrong.' });
    }
  }
  const batch = db.batch();
  audit(batch, actor, `bulk_${action}`, `${uids.length} members`, `${results.filter((r) => r.ok).length} done: ${reason}`);
  await batch.commit();
  return { results };
});

/** The test accounts seeded for trying the app (`accounts.testData`), for removing them together. */
export const adminTestMembers = onCall(async (req) => {
  reviewerUid(req);
  const snap = await db.collection('accounts').where('testData', '==', true).limit(300).get();
  return { members: await Promise.all(snap.docs.map((d) => summary(d.id))) };
});

/** Banned numbers and emails, newest first. Only hints: the values are hashed. */
export const adminListBans = onCall(async (req) => {
  adminUid(req);
  const snap = await db.collection('bans').orderBy('at', 'desc').limit(300).get();
  return {
    bans: snap.docs.map((d) => ({ id: d.id, kind: d.data().kind, hint: d.data().hint, reason: d.data().reason ?? '', at: millis(d.data().at) })),
  };
});

export const adminUnban = onCall(async (req) => {
  const actor = adminUid(req);
  const id = idArg(req.data?.id, 'id');
  const reason = stringArg(req.data?.reason, 'reason', 300);
  const ref = db.doc(`bans/${id}`);
  if (!(await ref.get()).exists) throw new HttpsError('not-found', 'No such ban.');
  const batch = db.batch();
  batch.delete(ref);
  audit(batch, actor, 'ban_lifted', id.slice(0, 12), reason);
  await batch.commit();
  return { ok: true };
});

/** Documents waiting for a decision, from every member, oldest first. */
export const adminListDocuments = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const snap = await db.collectionGroup('documents').where('status', 'in', ['pending', 'under_review']).limit(100).get();
  const docs = snap.docs
    .map((d) => ({ uid: d.ref.parent.parent!.id, type: d.id, status: d.data().status, count: (d.data().paths ?? []).length, submittedAt: millis(d.data().submittedAt), ...R.uploadList(d.data()) }))
    .filter((d) => d.uid !== reviewer || isOwnerRequest(req))
    .sort((a, b) => (a.submittedAt ?? 0) - (b.submittedAt ?? 0));
  const names = await Promise.all(docs.map((d) => db.doc(`profiles/${d.uid}`).get()));
  const drafts = await Promise.all(docs.map((d, i) => (names[i].exists ? null : db.doc(`drafts/${d.uid}`).get())));
  return {
    documents: docs.map((d, i) => ({ ...d, name: names[i].data()?.name ?? drafts[i]?.data()?.fullName ?? null })),
  };
});

/** Members worth a closer look, highest risk first. Pointers, never verdicts. */
export const adminRiskList = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const lim = await limits();
  const [reported, flagged, held, upheld] = await Promise.all([
    db.collection('reports').where('status', '==', 'open').limit(200).get(),
    db.collection('reports').where('reporter', '==', 'system').where('status', '==', 'open').limit(50).get(),
    db.collection('profiles').where('held', '==', true).limit(50).get(),
    db.collection('reports').where('status', '==', 'upheld').limit(200).get(),
  ]);
  const ids = [...new Set([
    ...reported.docs.map((d) => d.data().target), ...flagged.docs.map((d) => d.data().target),
    ...held.docs.map((d) => d.id), ...upheld.docs.map((d) => d.data().target),
  ])].filter((id): id is string => typeof id === 'string' && id !== reviewer).slice(0, 60);
  const rows = await Promise.all(ids.map(async (uid) => {
    const user = await getAuth().getUser(uid).catch(() => null);
    const created = user ? Date.parse(user.metadata.creationTime) : null;
    const [signals, base] = await Promise.all([signalsFor(uid, created, lim), summary(uid, user)]);
    return { ...base, ...R.riskScore(signals, lim), signals };
  }));
  return { members: rows.filter((r) => r.score > 0).sort((a, b) => b.score - a.score) };
});

export const adminListPurchases = onCall(async (req) => {
  adminUid(req);
  const snap = await db.collection('purchases').orderBy('createdAt', 'desc').limit(100).get();
  return {
    purchases: snap.docs.map((d) => ({
      id: d.id, uid: d.data().uid, productId: d.data().productId, kind: d.data().kind, state: d.data().state,
      platform: d.data().platform, createdAt: millis(d.data().createdAt), expiresAt: d.data().expiresAt ?? null,
    })),
  };
});

export const adminListTeam = onCall(async (req) => {
  adminUid(req);
  const [staff, invites] = await Promise.all([
    db.collection('staff').limit(200).get(), db.collection('staffInvites').limit(200).get(),
  ]);
  const ownerList = owners();
  return {
    invites: invites.docs.map((d) => ({
      email: d.data().email, role: d.data().role, at: millis(d.data().at), expiresAt: d.data().expiresAt,
    })),
    team: staff.docs
      .filter((d) => d.data().role !== 'none')
      .map((d) => ({
        uid: d.id, email: d.data().email ?? null, role: d.data().role,
        owner: ownerList.includes(String(d.data().email ?? '').toLowerCase()),
        updatedAt: millis(d.data().updatedAt),
      })),
  };
});

/**
 * Gives or removes a staff role. Anyone can type an address and only its owner
 * can prove it, so a role for an address nobody has proved yet waits as an
 * invitation. It is given when they sign in with Google, or set a password from
 * the link in our email. See [adminSession].
 */
export const adminSetRole = onCall(async (req) => {
  const actor = adminUid(req);
  const email = stringArg(req.data?.email, 'email', 254).trim().toLowerCase();
  const role = req.data?.role as R.StaffRole;
  if (!R.STAFF_ROLES.includes(role)) throw new HttpsError('invalid-argument', 'Unknown role.');
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new HttpsError('invalid-argument', 'That is not an email address.');
  const user = await getAuth().getUserByEmail(email).catch(() => null);
  if (user) notSelf(actor, user.uid);
  if (role !== 'admin' && owners().includes(email)) {
    throw new HttpsError('failed-precondition', 'This person is an owner. Remove them from ADMIN_EMAILS first.');
  }
  if (!user?.emailVerified) return role === 'none' ? withdrawInvite(actor, email, user) : invite(actor, email, role, user);
  await getAuth().setCustomUserClaims(user.uid, R.claimsForRole(user.customClaims, role));
  // A removed role ends their sessions now, not when their token expires.
  if (role === 'none') await getAuth().revokeRefreshTokens(user.uid);
  const batch = db.batch();
  batch.set(db.doc(`staff/${user.uid}`), { email, role, addedBy: actor, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  batch.delete(inviteRef(email));
  audit(batch, actor, `role_${role}`, user.uid, email);
  await batch.commit();
  return { ok: true, uid: user.uid, invited: false };
});

/** Keeps the role for [email] until they prove it. The account is made now, with no way in, so our email can reach it. */
async function invite(actor: string, email: string, role: 'admin' | 'reviewer', user: UserRecord | null) {
  const before = (await inviteRef(email).get()).data();
  if (!user) await getAuth().createUser({ email });
  const batch = db.batch();
  batch.set(inviteRef(email), {
    email, role, by: actor, at: FieldValue.serverTimestamp(), expiresAt: Date.now() + R.STAFF_INVITE_DAYS * DAY,
    madeAccount: !user || before?.madeAccount === true,
  });
  audit(batch, actor, `invite_${role}`, 'staffInvites', email);
  await batch.commit();
  return { ok: true, uid: null, invited: true };
}

/** Takes an invitation back, with the empty account made for it. */
async function withdrawInvite(actor: string, email: string, user: UserRecord | null) {
  const before = (await inviteRef(email).get()).data();
  if (!before) throw new HttpsError('not-found', 'There is no invitation for that email.');
  if (user && before.madeAccount === true && user.providerData.length === 0) await getAuth().deleteUser(user.uid);
  const batch = db.batch();
  batch.delete(inviteRef(email));
  audit(batch, actor, 'invite_withdrawn', 'staffInvites', email);
  await batch.commit();
  return { ok: true, uid: null, invited: false };
}

export const adminGetConfig = onCall(async (req) => {
  adminUid(req);
  const config = (await db.doc('config/app').get()).data() ?? {};
  return {
    limits: { ...R.DEFAULT_LIMITS, ...(config.limits ?? {}) },
    overrides: config.limits ?? {},
    defaults: R.DEFAULT_LIMITS,
    rules: R.LIMIT_RULES,
    // What the app offers. Granting a paid purchase still knows the defaults.
    products: config.products ?? R.DEFAULT_PRODUCTS,
    policyVersion: config.policyVersion ?? R.POLICY_VERSION,
  };
});

/** Changes some limits. Anything not sent keeps its value. */
export const adminUpdateLimits = onCall(async (req) => {
  const actor = adminUid(req);
  const { changes, problems } = R.parseLimitChanges(req.data?.limits);
  if (problems.length > 0) throw new HttpsError('invalid-argument', problems[0], { problems });
  if (Object.keys(changes).length === 0) throw new HttpsError('invalid-argument', 'Nothing to change.');
  const batch = db.batch();
  batch.set(db.doc('config/app'), { limits: changes }, { merge: true });
  // The update and maintenance switches are read before sign-in, from a public copy.
  if ('minAppBuild' in changes || 'maintenance' in changes) {
    batch.set(db.doc('config/status'), { ...R.appStatus({ ...(await limits()), ...changes }), updatedAt: FieldValue.serverTimestamp() });
  }
  audit(batch, actor, 'limits_changed', 'config/app', JSON.stringify(changes).slice(0, 500));
  await batch.commit();
  // Switched off: chats still waiting for a wali open at once, so nobody stays stuck.
  if (changes.requireWali === false) await openChatsWithoutWali();
  return { ok: true };
});

async function openChatsWithoutWali(): Promise<void> {
  for (;;) {
    const stuck = await db.collection('matches').where('waliIn', '==', false).limit(400).get();
    if (stuck.empty) return;
    const batch = db.batch();
    stuck.docs.forEach((d) => batch.update(d.ref, { waliFor: FieldValue.delete(), waliIn: FieldValue.delete() }));
    await batch.commit();
  }
}

export const adminAuditLog = onCall(async (req) => {
  adminUid(req);
  const target = req.data?.target === undefined || req.data?.target === '' ? null : idArg(req.data.target, 'target');
  const before = typeof req.data?.before === 'number' ? Timestamp.fromMillis(req.data.before) : null;
  let query = db.collection('auditLogs').orderBy('at', 'desc');
  if (target) query = db.collection('auditLogs').where('target', '==', target).orderBy('at', 'desc');
  if (before) query = query.startAfter(before);
  const snap = await query.limit(100).get();
  const actors = [...new Set(snap.docs.map((d) => d.data().actor as string))];
  const staff = await Promise.all(actors.map((a) => db.doc(`staff/${a}`).get()));
  const names = new Map(actors.map((a, i) => [a, (staff[i].data()?.email as string | undefined) ?? null]));
  return {
    entries: snap.docs.map((d) => ({
      id: d.id, actor: d.data().actor, actorEmail: names.get(d.data().actor) ?? null,
      action: d.data().action, target: d.data().target, detail: d.data().detail ?? '', at: millis(d.data().at),
    })),
  };
});

// ─── Announcements ─────────────────────────────────────────────────────────

/**
 * A notification to every live member who fits the audience. With `dryRun`,
 * only counts them. At most ANNOUNCE_PER_DAY a day. Each member can turn
 * these off with their suggestions notifications.
 */
export const adminAnnounce = onCall({ timeoutSeconds: 540 }, async (req) => {
  const actor = adminUid(req);
  const audience = R.parseAudience(req.data?.audience);
  if (typeof audience === 'string') throw new HttpsError('invalid-argument', audience);
  const dryRun = req.data?.dryRun === true;
  const title = dryRun ? '' : stringArg(req.data?.title, 'title', R.ANNOUNCE_TITLE_MAX);
  const body = dryRun ? '' : stringArg(req.data?.body, 'body', R.ANNOUNCE_BODY_MAX);
  const link = req.data?.deepLink ?? '/notifications';
  if (!R.ANNOUNCE_LINKS.includes(link)) throw new HttpsError('invalid-argument', 'Choose where it opens.');
  const day = R.dayKey(new Date());
  if (!dryRun) {
    const today = await db.collection('announcements').where('day', '==', day).count().get();
    if (today.data().count >= R.ANNOUNCE_PER_DAY) {
      throw new HttpsError('resource-exhausted', `At most ${R.ANNOUNCE_PER_DAY} announcements a day.`);
    }
  }
  const live = await db.collection('profiles').where('live', '==', true).select('gender', 'location').get();
  const fits = live.docs.filter((d) => R.inAudience(audience, d.data(), true));
  let targets = fits.map((d) => d.id);
  if (audience.premium) {
    const accounts = fits.length ? await db.getAll(...fits.map((d) => accountRef(d.id))) : [];
    const now = Date.now();
    targets = accounts.filter((a) => (millis(a.data()?.premiumUntil) ?? 0) > now).map((a) => a.id);
  }
  if (dryRun) return { count: targets.length };
  for (let i = 0; i < targets.length; i += 400) {
    const batch = db.batch();
    for (const uid of targets.slice(i, i + 400)) notify(batch, uid, 'announcement', title, body, link);
    await batch.commit();
  }
  const batch = db.batch();
  batch.set(db.collection('announcements').doc(), {
    title, body, audience, deepLink: link, by: actor, day, sent: targets.length, at: FieldValue.serverTimestamp(),
  });
  audit(batch, actor, 'announcement_sent', `${targets.length} members`, title);
  await batch.commit();
  return { count: targets.length };
});

export const adminAnnouncements = onCall(async (req) => {
  adminUid(req);
  const snap = await db.collection('announcements').orderBy('at', 'desc').limit(50).get();
  return {
    announcements: snap.docs.map((d) => ({
      id: d.id, title: d.data().title, body: d.data().body, audience: d.data().audience ?? {},
      deepLink: d.data().deepLink, sent: d.data().sent ?? 0, at: millis(d.data().at),
    })),
    perDay: R.ANNOUNCE_PER_DAY,
  };
});

// ─── Funnel ────────────────────────────────────────────────────────────────

/**
 * How many members reached each step in the last [days], from the history:
 * joined, sent a profile, went live, looked, proposed, matched, shared
 * numbers. Each member counts once per step. Counts only, never names.
 */
export const adminFunnel = onCall({ timeoutSeconds: 120 }, async (req) => {
  reviewerUid(req);
  const days = R.FUNNEL_DAYS.includes(req.data?.days) ? req.data.days as number : 30;
  const since = Date.now() - days * DAY;
  const users = await allSignIns(false);
  const joined = users.filter((u) => Date.parse(u.metadata.creationTime) >= since).length;
  const steps = await Promise.all(R.FUNNEL_STEPS.map(async (step) => {
    const snaps = await Promise.all(step.events.map((type) => db.collection('events').where('type', '==', type)
      .where('at', '>=', Timestamp.fromMillis(since)).select('uid').limit(20000).get()));
    return { key: step.key, label: step.label, members: new Set(snaps.flatMap((s) => s.docs.map((d) => d.data().uid))).size };
  }));
  const [sent, accepted, oldest] = await Promise.all([
    db.collection('events').where('type', '==', 'proposal_sent').where('at', '>=', Timestamp.fromMillis(since)).count().get(),
    db.collection('events').where('type', '==', 'proposal_accepted').where('at', '>=', Timestamp.fromMillis(since)).count().get(),
    db.collection('events').orderBy('at', 'asc').limit(1).get(),
  ]);
  return {
    days, steps: [{ key: 'joined', label: 'Signed up', members: joined }, ...steps],
    // Each accept is written for both members, so it is halved.
    proposals: { sent: sent.data().count, accepted: Math.round(accepted.data().count / 2) },
    historySince: millis(oldest.docs[0]?.data().at),
  };
});

// ─── Products and universities ─────────────────────────────────────────────

/** Replaces the product table. Prices stay in Play Console; this says what each id grants. */
export const adminUpdateProducts = onCall(async (req) => {
  const actor = adminUid(req);
  const products = R.parseProducts(req.data?.products);
  if (typeof products === 'string') throw new HttpsError('invalid-argument', products);
  const batch = db.batch();
  // Set as a whole, so a product taken out is really gone.
  batch.set(db.doc('config/app'), { products }, { mergeFields: ['products'] });
  audit(batch, actor, 'products_changed', 'config/app', JSON.stringify(products).slice(0, 500));
  await batch.commit();
  return { ok: true };
});

export const adminGetUniversities = onCall(async (req) => {
  reviewerUid(req);
  const d = (await db.doc('config/universities').get()).data() ?? {};
  return { added: d.added ?? [], hidden: d.hidden ?? [] };
});

/**
 * Universities added to the app's list, or hidden from it, without a new
 * app. An added one shows its short form on a crest; a logo still needs a
 * build. Hiding one removes it from the pickers and its seal.
 */
export const adminUpdateUniversities = onCall(async (req) => {
  const actor = adminUid(req);
  const changes = R.parseUniversities(req.data);
  if (typeof changes === 'string') throw new HttpsError('invalid-argument', changes);
  const batch = db.batch();
  batch.set(db.doc('config/universities'), { ...changes, updatedAt: FieldValue.serverTimestamp() });
  audit(batch, actor, 'universities_changed', 'config/universities', `${changes.added.length} added, ${changes.hidden.length} hidden`);
  await batch.commit();
  return { ok: true };
});
