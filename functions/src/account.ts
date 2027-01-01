import { getAuth, UserRecord } from 'firebase-admin/auth';
import { FieldValue, Query, Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { randomUUID } from 'node:crypto';
import { agentPageOf, forgetAgent } from './agents';
import { dropGuardian } from './family';
import { heldAmong, moveOldLegalHolds, recordChat } from './legal';
import { cleanOldPhotos } from './photos';
import { expertPageOf, forgetAsker, forgetScholar, questionsOf } from './qa';
import { forgetSupport, supportOf } from './support';
import * as R from './rules';
import { accountRef, approvedUid, audit, db, idArg, journeyRef, logEvent, mustStand, rateLimit, reviewerUid, stringArg, uidOf } from './shared';

/** Deletes everything a query matches, a page at a time. */
async function deleteAll(query: Query): Promise<void> {
  for (;;) {
    const page = await query.limit(200).get();
    const batch = db.batch();
    page.docs.forEach((d) => batch.delete(d.ref));
    if (page.size > 0) await batch.commit();
    if (page.size < 200) return;
  }
}

/** Each step is safe to repeat, so a failed job can simply run again. */
const STEPS: Record<string, (uid: string) => Promise<void>> = {
  hide: async (uid) => {
    if ((await db.doc(`profiles/${uid}`).get()).exists) await db.doc(`profiles/${uid}`).update({ live: false });
  },
  relations: async (uid) => {
    await Promise.all([
      deleteAll(db.collectionGroup('bookmarks').where('profileId', '==', uid)),
      deleteAll(db.collection('proposals').where('from', '==', uid)),
      deleteAll(db.collection('proposals').where('to', '==', uid)),
      deleteAll(db.collection('contactRequests').where('from', '==', uid)),
      deleteAll(db.collection('contactRequests').where('to', '==', uid)),
      deleteAll(db.collection('contactShares').where('users', 'array-contains', uid)),
    ]);
  },
  // Neither person can open a conversation once a match ends, so it goes with
  // the account. See the retention table in docs/FIREBASE_SECURITY.md. If
  // either person is under a legal hold, a legal record of it is kept first.
  conversations: async (uid) => {
    const matches = await db.collection('matches').where('users', 'array-contains', uid).get();
    const held = await heldAmong(matches.docs.flatMap((m) => m.data().users as string[]));
    for (const m of matches.docs) {
      const caseRef = (m.data().users as string[]).map((u) => held.get(u)).find((c) => c !== undefined);
      if (caseRef !== undefined) await recordChat(m.ref, 'legal_hold', 'Kept under a legal hold when an account was deleted.', caseRef || 'legal hold');
    }
    await Promise.all(matches.docs.map(async (m) => {
      const other = (m.data().users as string[]).find((u) => u !== uid);
      if (other) await journeyRef(other, uid).delete();
      await db.recursiveDelete(m.ref);
    }));
  },
  family: async (uid) => {
    const circles = await db.collection(`familyLinks/${uid}/circles`).get();
    await Promise.all(circles.docs.map((c) => dropGuardian(c.id, uid, 'deleted')));
    const own = (await db.doc(`family/${uid}`).get()).data();
    const guardians: string[] = own?.guardians ?? [];
    await Promise.all(guardians.map((g) => dropGuardian(uid, g, 'deleted')));
    await db.recursiveDelete(db.doc(`family/${uid}`));
    await db.recursiveDelete(db.doc(`familyLinks/${uid}`));
    await deleteAll(db.collection('familyInviteIndex').where('member', '==', uid));
    await deleteAll(db.collection('subjectConfirmations').where('member', '==', uid));
    await db.doc(`familySubjects/${uid}`).delete();
    await deleteAll(db.collectionGroup('shortlist').where('profileId', '==', uid));
  },
  derived: async (uid) => {
    await Promise.all([
      deleteAll(db.collectionGroup('blocks').where('target', '==', uid)),
      deleteAll(db.collectionGroup('hidden').where('target', '==', uid)),
      deleteAll(db.collectionGroup('viewed').where('target', '==', uid)),
      // Visits this member made to others. Visits to them go with their account.
      deleteAll(db.collectionGroup('visitors').where('viewer', '==', uid)),
      deleteAll(db.collectionGroup('potd').where('target', '==', uid)),
      deleteAll(db.collection('inviteCodes').where('uid', '==', uid)),
      db.doc(`inviteClaims/${uid}`).delete(),
    ]);
  },
  safety: async (uid) => {
    // A report about someone else stays for safety review, without the reporter.
    const made = await db.collection('reports').where('reporter', '==', uid).get();
    await Promise.all(made.docs.map((d) => d.ref.update({ reporter: FieldValue.delete() })));
  },
  // An answered public question stays without them; the rest of what they asked goes.
  questions: async (uid) => {
    await forgetAsker(uid);
    await forgetScholar(uid);
  },
  support: forgetSupport,
  agents: forgetAgent,
  // The member's own history, and every mention of them in anyone else's.
  history: async (uid) => {
    await Promise.all([
      deleteAll(db.collection('events').where('uid', '==', uid)),
      deleteAll(db.collection('events').where('other', '==', uid)),
    ]);
    const decks = await db.collection('events').where('ids', 'array-contains', uid).get();
    await Promise.all(decks.docs.map((d) => d.ref.update({
      ids: FieldValue.arrayRemove(uid), nearFit: FieldValue.arrayRemove(uid),
    })));
  },
  payments: async (uid) => {
    // Kept for payment law, with the member's identity replaced by a hash.
    const hash = R.hashOf(uid);
    for (const name of ['purchases', 'creditLedger']) {
      const docs = await db.collection(name).where('uid', '==', uid).get();
      await Promise.all(docs.docs.map((d) => d.ref.update({ uid: hash })));
    }
  },
  profile: async (uid) => {
    await Promise.all([
      db.doc(`profiles/${uid}`).delete(), db.doc(`drafts/${uid}`).delete(), db.doc(`submissions/${uid}`).delete(),
      db.doc(`legalHolds/${uid}`).delete(),
    ]);
    await db.recursiveDelete(accountRef(uid));
  },
  files: async (uid) => {
    const bucket = getStorage().bucket();
    await Promise.all(['photos', 'published', 'verification'].map((p) => bucket.deleteFiles({ prefix: `${p}/${uid}/` })));
  },
  auth: async (uid) => {
    await getAuth().deleteUser(uid).catch((e) => {
      if (e.code !== 'auth/user-not-found') throw e;
    });
  },
};

/** Runs the steps not yet done, recording each, so a retry resumes where it stopped. */
async function processDeletion(uid: string): Promise<void> {
  const ref = db.doc(`deletionRequests/${uid}`);
  const done: string[] = (await ref.get()).data()?.done ?? [];
  for (const step of Object.keys(STEPS)) {
    if (done.includes(step)) continue;
    await STEPS[step](uid);
    await ref.update({ done: FieldValue.arrayUnion(step), updatedAt: FieldValue.serverTimestamp() });
  }
  // Only the fact of completion stays.
  await ref.update({ status: 'done', completedAt: FieldValue.serverTimestamp() });
}

export const requestAccountDeletion = onCall(async (req) => {
  const uid = uidOf(req);
  const signedInAt = Number(req.auth?.token.auth_time ?? 0) * 1000;
  if (!R.recentlySignedIn(signedInAt, Date.now())) {
    throw new HttpsError('failed-precondition', 'Please verify it is you, then try again.', { reason: 'requires-recent-login' });
  }
  return { status: await startDeletion(uid, 'member') };
});

/**
 * Starts the full deletion of an account and runs as much as it can now. Used
 * by the member, and by an admin from the admin website. Returns the status.
 */
export async function startDeletion(uid: string, requestedBy: 'member' | 'admin'): Promise<string | undefined> {
  const ref = db.doc(`deletionRequests/${uid}`);
  await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return; // A repeat tap changes nothing.
    tx.set(ref, { status: 'pending', done: [], requestedBy, createdAt: FieldValue.serverTimestamp() });
    tx.set(accountRef(uid), { stage: 'deleting' }, { merge: true });
  });
  // Stops activity at once, even if the rest of the job is delayed.
  await getAuth().setCustomUserClaims(uid, {}).catch(ignoreMissingUser);
  await getAuth().revokeRefreshTokens(uid).catch(ignoreMissingUser);
  try {
    await processDeletion(uid);
  } catch {
    // The hourly job picks this up. The member has already been signed out.
  }
  return (await ref.get()).data()?.status;
}

function ignoreMissingUser(e: { code?: string }): void {
  if (e.code !== 'auth/user-not-found') throw e;
}

export const retryDeletions = onSchedule({ schedule: 'every 1 hours', memory: '512MiB', timeoutSeconds: 300 }, async () => {
  const stuck = await db.collection('deletionRequests').where('status', '==', 'pending').limit(50).get();
  for (const doc of stuck.docs) await processDeletion(doc.id).catch(() => undefined);
  // Last, so a problem here never stops a deletion.
  await moveOldLegalHolds();
  await cleanOldPhotos();
});

/** Reviewer tool for a job that needs attention now. */
export const resumeDeletion = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  if (!(await db.doc(`deletionRequests/${uid}`).get()).exists) throw new HttpsError('not-found', 'No such request.');
  await processDeletion(uid);
  const batch = db.batch();
  audit(batch, reviewer, 'deletion_resumed', R.hashOf(uid));
  await batch.commit();
  return { ok: true };
});

/**
 * True while an account has nothing of its own: no quick start, no profile,
 * not under review, not a family member's account. Only such an account is
 * ever matched against another or removed by its owner here.
 */
async function isEmptyAccount(uid: string): Promise<boolean> {
  const [draft, account, published] = await Promise.all([
    db.doc(`drafts/${uid}`).get(), accountRef(uid).get(), db.doc(`profiles/${uid}`).get(),
  ]);
  const a = account.data() ?? {};
  return draft.data()?.quickStart !== true && !published.exists && !a.familyOf && a.expert !== true && a.agent !== true
    && (a.stage === undefined || a.stage === 'draft');
}

interface OtherAccount { uid: string; method: 'phone' | 'google'; hint: string }

/**
 * The account someone already made, found from the email they proved just
 * now with Google: it was typed at quick start on an account they made with
 * their mobile number (or another Google address). Only a verified email
 * counts, and only a hint of the other sign-in is returned, never the account.
 */
async function otherAccountFor(uid: string, token: { email?: unknown; email_verified?: unknown }): Promise<OtherAccount | null> {
  if (typeof token.email !== 'string' || token.email_verified !== true) return null;
  const drafts = await db.collection('drafts').where('email', 'in', R.emailVariants(token.email)).limit(10).get();
  for (const d of drafts.docs) {
    if (d.id === uid || d.data().quickStart !== true) continue;
    const other = await getAuth().getUser(d.id).catch(() => null);
    if (!other || other.disabled) continue;
    if (other.phoneNumber) return { uid: d.id, method: 'phone', hint: R.maskPhone(other.phoneNumber) };
    const google = other.providerData.find((p) => p.providerId === 'google.com');
    const email = google?.email ?? other.email;
    if (google && email) return { uid: d.id, method: 'google', hint: R.maskEmail(email) };
  }
  return null;
}

/** Says how the caller signed up before, when this new account is a second one by mistake. */
export const findMyAccount = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'findAccount', 20, 3600000);
  if (!(await isEmptyAccount(uid))) return { found: false };
  const other = await otherAccountFor(uid, req.auth!.token);
  return other ? { found: true, method: other.method, hint: other.hint } : { found: false };
});

/**
 * Removes the caller's empty, mistaken account so they can sign in to the one
 * they made before, and so their Google sign-in can be added to it.
 */
export const leaveEmptyAccount = onCall(async (req) => {
  const uid = uidOf(req);
  if (!(await isEmptyAccount(uid))) throw new HttpsError('failed-precondition', 'This account already has a profile.');
  if (!(await otherAccountFor(uid, req.auth!.token))) throw new HttpsError('not-found', 'We could not find another account for you.');
  await forgetAgent(uid);
  await db.recursiveDelete(accountRef(uid));
  await db.doc(`drafts/${uid}`).delete();
  await db.doc(`rateLimits/findAccount_${uid}`).delete();
  await getAuth().deleteUser(uid).catch(ignoreMissingUser);
  return { ok: true };
});

/** Whether [user] was only made to prove an email for someone, and nobody has used it since. */
async function isProofAccount(user: UserRecord): Promise<boolean> {
  return typeof user.customClaims?.proofFor === 'string' && user.providerData.every((p) => p.providerId === 'password')
    && isEmptyAccount(user.uid);
}

/**
 * The first step of adding an email to an account made with a phone number.
 * A typed address may be a stranger's, and whoever owns the address on an
 * account can open it. So it never goes on the account before it is proved:
 * a separate, empty account is made with it, and the app signs in to that one
 * beside the real one, with [key], to have the link sent. `proved` when the
 * address is on the caller's account already and only the password is missing.
 */
export const startLoginEmail = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'loginEmail', 10, 3600000);
  const email = R.cleanEmail(req.data?.email);
  if (!email) throw new HttpsError('invalid-argument', 'Enter a valid email address.');
  const me = await getAuth().getUser(uid);
  if (me.email && me.emailVerified) {
    if (me.email.toLowerCase() === email) return { proved: true };
    throw new HttpsError('failed-precondition', 'This account already has an email.');
  }
  const owner = await getAuth().getUserByEmail(email).catch(ignoreMissingUser);
  if (owner) {
    if (!(await isProofAccount(owner))) {
      throw new HttpsError('already-exists', 'This email already has another account. Use a different email, or sign in with that one.');
    }
    await getAuth().deleteUser(owner.uid).catch(ignoreMissingUser);
  }
  const key = `Aa1-${randomUUID()}`;
  const proof = await getAuth().createUser({ email, password: key });
  await getAuth().setCustomUserClaims(proof.uid, { proofFor: uid });
  return { proved: false, key };
});

/**
 * Sets the caller's password, so they can also sign in with their email. The
 * email is proved by Google, or by [proof]: the sign-in to the account of
 * [startLoginEmail], after its link was opened. Firebase ends every session
 * when a password changes, so the app signs in with it straight after.
 */
export const setLoginPassword = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'loginPassword', 20, 3600000);
  const problem = R.passwordProblem(req.data?.password);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const password = req.data.password as string;
  const me = await getAuth().getUser(uid);
  if (me.email && me.emailVerified) {
    // Adding a first password is part of signing up. Replacing one needs a fresh sign-in.
    const signedInAt = Number(req.auth?.token.auth_time ?? 0) * 1000;
    if (me.providerData.some((p) => p.providerId === 'password') && !R.recentlySignedIn(signedInAt, Date.now())) {
      throw new HttpsError('failed-precondition', 'Please verify it is you, then try again.', { reason: 'requires-recent-login' });
    }
    await getAuth().updateUser(uid, { password });
    return { email: me.email };
  }
  const refuse = () => new HttpsError('failed-precondition', 'Open the link we emailed you first.');
  // Checked against Firebase too: if the owner of the address has taken it since, this sign-in has ended.
  const proof = await getAuth().verifyIdToken(stringArg(req.data?.proof, 'proof', 5000), true).catch(() => { throw refuse(); });
  if (proof.proofFor !== uid || proof.email_verified !== true || !proof.email) throw refuse();
  if (!(await isProofAccount(await getAuth().getUser(proof.uid)))) throw refuse();
  await getAuth().deleteUser(proof.uid);
  await getAuth().updateUser(uid, { email: proof.email, emailVerified: true, password });
  return { email: proof.email };
});

/** Takes the profile out of every list without losing anything. */
export const setAccountPaused = onCall(async (req) => {
  const uid = approvedUid(req);
  const paused = req.data?.paused === true;
  await db.runTransaction(async (tx) => {
    const account = (await tx.get(accountRef(uid))).data();
    if (account?.suspended === true) throw new HttpsError('permission-denied', 'This account is suspended.');
    // Resuming must not bring back a profile the team has hidden.
    mustStand(account);
    tx.update(db.doc(`profiles/${uid}`), { live: !paused, paused, lastActiveAt: FieldValue.serverTimestamp() });
    tx.set(accountRef(uid), { paused }, { merge: true });
    logEvent(tx, uid, paused ? 'account_paused' : 'account_resumed');
  });
  return { paused };
});

/** The member's own records, as a single document. Never another member's private data. */
export const exportMyData = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'export', 3, 86400000);
  const [account, draft, profile, consents, documents, sent, received, matches] = await Promise.all([
    accountRef(uid).get(), db.doc(`drafts/${uid}`).get(), db.doc(`profiles/${uid}`).get(),
    accountRef(uid).collection('consents').get(), accountRef(uid).collection('documents').get(),
    db.collection('proposals').where('from', '==', uid).limit(1000).get(),
    db.collection('proposals').where('to', '==', uid).limit(1000).get(),
    db.collection('matches').where('users', 'array-contains', uid).limit(500).get(),
  ]);
  const messages = await Promise.all(matches.docs.map((m) => m.ref.collection('messages')
    .where('sender', '==', uid).orderBy('sentAt', 'desc').limit(1000).get()));
  // Notes the team keeps for itself stay out: who decided, and how many members reported.
  const { reviewedBy, suspendedBy, suspendedReason, legalHold, testData, ...ownAccount } = account.data() ?? {};
  const { reportCount, held, ...ownProfile } = profile.data() ?? {};
  const [bookmarks, events, questions, support, journeys, expertPage, agentPage] = await Promise.all([
    accountRef(uid).collection('bookmarks').limit(200).get(),
    db.collection('events').where('uid', '==', uid).orderBy('at', 'desc').limit(2000).get(),
    questionsOf(uid), supportOf(uid), accountRef(uid).collection('journeys').limit(500).get(), expertPageOf(uid), agentPageOf(uid),
  ]);
  const plain = (v: unknown): unknown => JSON.parse(JSON.stringify(v, (_, x) => (x instanceof Timestamp ? x.toDate().toISOString() : x)));
  return plain({
    exportedAt: new Date().toISOString(), account: ownAccount, draft: draft.data() ?? null,
    profile: profile.exists ? ownProfile : null,
    consents: consents.docs.map((d) => d.data()),
    documents: documents.docs.map((d) => ({ type: d.id, status: d.data().status, capture: d.data().capture })),
    proposals: [...sent.docs, ...received.docs].map((d) => ({
      direction: d.data().from === uid ? 'sent' : 'received', status: d.data().status,
    })),
    savedProfiles: bookmarks.docs.map((d) => d.id),
    // Your own istikhara and decisions, without who they were about.
    journeys: journeys.docs.map((d) => ({ istikhara: d.data().istikhara === true, decision: d.data().decision ?? null })),
    expertPage, agentPage, questionsToScholars: questions, chatWithTheTeam: support,
    messages: messages.flatMap((q) => q.docs.map((d) => ({ text: d.data().text, sentAt: d.data().sentAt }))),
    // What happened and when, without who: other members' ids stay out, as above.
    history: events.docs.map((d) => {
      const { uid: _u, other, ids, nearFit, by, waitingFor, endedBy, ...rest } = d.data();
      // Written so before 29 December 2026. It would tell someone they were blocked.
      if (rest.type === 'chat_closed' && rest.reason === 'blocked') rest.reason = 'closed';
      return { ...rest, ...(other ? { withAnotherMember: true } : {}), ...(ids ? { profilesShown: ids.length } : {}) };
    }),
  });
});
