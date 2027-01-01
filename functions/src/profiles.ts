import { FieldValue, Transaction } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { issueSubjectCode } from './family';
import { goLiveBeforeReview, holdForReview } from './review';
import * as R from './rules';
import { accountRef, activeUid, checkUpload, db, isBanned, limits, logEvent, rateLimit, stringArg, tellTeam, uidOf } from './shared';

async function policyVersion(): Promise<string> {
  return (await db.doc('config/app').get()).data()?.policyVersion ?? R.POLICY_VERSION;
}

function recordConsents(tx: Transaction, uid: string, draft: R.Draft, version: string): void {
  const given = ['data_processing', 'marriage_intent', ...(draft.managedBy === 'family' ? ['family_authorised'] : [])];
  for (const category of given) {
    tx.set(accountRef(uid).collection('consents').doc(category), {
      category, purpose: R.CONSENTS[category], policyVersion: version,
      acceptedAt: FieldValue.serverTimestamp(), revokedAt: null,
    });
  }
}

/**
 * Validates the draft and freezes a copy. Reviewers decide on that copy, so a
 * later draft edit cannot reach members.
 */
export const submitProfile = onCall({ memory: '512MiB' }, async (req) => {
  const uid = uidOf(req);
  const phone = req.auth?.token.phone_number as string | undefined;
  await rateLimit(uid, 'submit', 10, 86400000);
  const [lim, version] = await Promise.all([limits(), policyVersion()]);
  if (lim.requirePhone && !phone) throw new HttpsError('failed-precondition', 'Verify your phone number first.');
  // A member removed by the team cannot come back with a new account.
  const typedEmail = (await db.doc(`drafts/${uid}`).get()).data()?.email;
  if (await isBanned([phone], [req.auth?.token.email as string | undefined, typedEmail])) {
    throw new HttpsError('permission-denied', 'This number or email cannot be used to join MyQalb.', { reason: 'banned' });
  }
  const sent = async (type: string) =>
    ['pending', 'under_review', 'approved'].includes((await db.doc(`accounts/${uid}/documents/${type}`).get()).data()?.status);
  if (lim.requireIdProof && !(await sent('name-proof'))) {
    throw new HttpsError('failed-precondition', 'Upload your ID before submitting.');
  }
  // An app from before the live photo has no way to take one, so the message says to update.
  if (lim.requireLivePhoto && !(await sent(R.LIVE_PHOTO))) {
    throw new HttpsError('failed-precondition', 'Take a live photo on the photos step before submitting. If you do not see it, update the app.');
  }
  let needsSubjectCode: string | undefined;
  let submitted: Record<string, any> | undefined;
  let takenDown = false;
  const result = await db.runTransaction(async (tx) => {
    const [draftSnap, accSnap] = await Promise.all([tx.get(db.doc(`drafts/${uid}`)), tx.get(accountRef(uid))]);
    const draft = draftSnap.data() as R.Draft | undefined;
    const acc = accSnap.data() ?? {};
    const stage: string = acc.stage ?? 'draft';
    // Their sign-in can outlive a suspension by up to an hour.
    if (acc.suspended === true) throw new HttpsError('permission-denied', 'This account is suspended.');
    needsSubjectCode = draft?.managedBy === 'family' && acc.subjectConfirmed !== true ? draft.subjectPhone : undefined;
    if (stage === 'submitted') return { stage, version: acc.submissionVersion as number };
    if (!R.canSubmit(stage)) throw new HttpsError('failed-precondition', 'Your profile is already approved.');
    if (!draft) throw new HttpsError('failed-precondition', 'Complete your profile first.');
    // School of thought is asked of everyone who sends, new or editing.
    const madhab = R.madhabProblem(draft);
    const problems = [...R.draftProblems(draft, lim, new Date()), ...(madhab ? [madhab] : [])];
    if (problems.length > 0) throw new HttpsError('failed-precondition', problems[0], { problems });
    const next = (acc.submissionVersion ?? 0) + 1;
    tx.set(db.doc(`submissions/${uid}`), { kind: 'new', version: next, draft, createdAt: FieldValue.serverTimestamp() });
    logEvent(tx, uid, 'profile_submitted', undefined, { version: next });
    tx.set(accountRef(uid), {
      stage: 'submitted', submittedAt: FieldValue.serverTimestamp(), submissionVersion: next,
      // Shared only when they accept a contact request. Without a number, the email is shared.
      phone: phone ?? FieldValue.delete(), email: R.contactEmail(draft.email, req.auth?.token.email) ?? FieldValue.delete(),
      rejectionReason: FieldValue.delete(), rejectedPhotos: FieldValue.delete(),
    }, { merge: true });
    recordConsents(tx, uid, draft, version);
    submitted = draft as Record<string, any>;
    takenDown = R.needsReviewFirst(stage) || acc.held === true;
    return { stage: 'submitted', version: next };
  });
  // Live at once, reviewed after, unless the setting asks for review first or
  // the person the profile is about has not confirmed it yet.
  // Warning signs keep a profile hidden until a person has checked it. So does
  // having been taken down before: the team decides whether it is right now.
  const hold = submitted ? [...(takenDown ? ['Sent again after it was taken down'] : []), ...R.holdReasons(submitted)] : [];
  if (result.stage === 'submitted' && hold.length > 0 && !lim.reviewBeforeLive) {
    await holdForReview(uid, hold);
  }
  if (result.stage === 'submitted' && submitted && !lim.reviewBeforeLive && !needsSubjectCode && hold.length === 0) {
    try {
      await goLiveBeforeReview(uid, submitted, result.version);
      return { stage: 'approved', version: result.version, live: true };
    } catch (e) {
      // Saved and in the queue either way: if publishing fails, it waits for review as before.
      console.error('go live failed', uid, e);
      await tellTeam('profile', 'New profile to check', 'It stays hidden until you check it.', `/team/profile/${uid}`, uid);
    }
  }
  // Every profile waits for the team while the setting asks for review first.
  if (result.stage === 'submitted' && submitted && lim.reviewBeforeLive && !needsSubjectCode) {
    await tellTeam('profile', 'New profile to check', 'It stays hidden until you check it.', `/team/profile/${uid}`, uid);
  }
  // The person the profile is about confirms from their own phone.
  if (result.stage === 'submitted' && needsSubjectCode) {
    const subjectCode = await issueSubjectCode(uid, needsSubjectCode);
    await accountRef(uid).set({ subjectCode }, { merge: true });
    return { ...result, subjectCode };
  }
  return result;
});

/** An approved member's changes stay private until a reviewer publishes them. */
export const submitEdits = onCall(async (req) => {
  const uid = await activeUid(req);
  const lim = await limits();
  // Sent again before the team looked: they were told already.
  const waiting = (await db.doc(`submissions/${uid}`).get()).exists;
  await db.runTransaction(async (tx) => {
    const [draftSnap, accSnap] = await Promise.all([tx.get(db.doc(`drafts/${uid}`)), tx.get(accountRef(uid))]);
    const draft = draftSnap.data() as R.Draft | undefined;
    if (!draft) throw new HttpsError('failed-precondition', 'Nothing to submit.');
    // School of thought is asked of everyone who sends, new or editing.
    const madhab = R.madhabProblem(draft);
    const problems = [...R.draftProblems(draft, lim, new Date()), ...(madhab ? [madhab] : [])];
    if (problems.length > 0) throw new HttpsError('failed-precondition', problems[0], { problems });
    const next = (accSnap.data()?.submissionVersion ?? 0) + 1;
    // A profile still waiting for its first check stays a first check, with these edits in it.
    const unchecked = accSnap.data()?.reviewPending === true;
    tx.set(db.doc(`submissions/${uid}`), {
      kind: unchecked ? 'new' : 'edit', live: unchecked, version: next, draft, createdAt: FieldValue.serverTimestamp(),
    });
    tx.set(accountRef(uid), {
      editsPending: true, editsAt: FieldValue.serverTimestamp(), submissionVersion: next,
      rejectionReason: FieldValue.delete(), rejectedPhotos: FieldValue.delete(),
    }, { merge: true });
  });
  if (!waiting) await tellTeam('profile', 'Changes to check', 'A member changed their live profile.', `/team/profile/${uid}`, uid);
  return { ok: true };
});

export const submitDocument = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'document', 20, 86400000);
  const type = stringArg(req.data?.type, 'type');
  if (!R.DOC_TYPES.includes(type)) throw new HttpsError('invalid-argument', 'Unknown document type.');
  const paths = req.data?.paths;
  if (!Array.isArray(paths) || paths.length === 0 || paths.length > 2) {
    throw new HttpsError('invalid-argument', 'Upload one or two files.');
  }
  const prefix = `verification/${uid}/${type}/`;
  if (!paths.every((p) => typeof p === 'string' && p.startsWith(prefix) && !p.includes('..'))) {
    throw new HttpsError('permission-denied', 'That file does not belong to you.');
  }
  const live = type === R.LIVE_PHOTO;
  const capture = live ? R.parseLiveCapture(req.data?.capture, Date.now()) : null;
  if (typeof capture === 'string') throw new HttpsError('failed-precondition', capture);
  if (live && paths.length !== 1) throw new HttpsError('invalid-argument', 'Send one live photo.');
  const version = live ? await policyVersion() : '';
  const ref = db.doc(`accounts/${uid}/documents/${type}`);
  if (!R.canUploadDocument((await ref.get()).data()?.status)) {
    throw new HttpsError('failed-precondition', 'This document is already approved.');
  }
  await Promise.all(paths.map((p: string) => checkUpload(p, live ? R.PHOTO_TYPES : R.DOCUMENT_TYPES)));
  // The upload before this one stays, so staff can compare the two. Read again
  // here: a reviewer may have approved it while the file was being checked.
  await db.runTransaction(async (tx) => {
    const before = (await tx.get(ref)).data();
    if (!R.canUploadDocument(before?.status)) {
      throw new HttpsError('failed-precondition', 'This document is already approved.');
    }
    tx.set(ref, {
      status: 'pending', paths, previous: R.uploadsAfter(before, paths), submittedAt: FieldValue.serverTimestamp(),
      rejectionReason: FieldValue.delete(), ...(capture ? { capture } : {}),
    }, { merge: true });
    // The app says what is recorded and why just before the camera opens.
    if (live) {
      tx.set(accountRef(uid).collection('consents').doc('live_photo'), {
        category: 'live_photo', purpose: R.CONSENTS.live_photo, policyVersion: version,
        acceptedAt: FieldValue.serverTimestamp(), revokedAt: null,
      });
    }
  });
  // Files sent with a new profile are looked at together with it.
  const [account, submission] = await Promise.all([accountRef(uid).get(), db.doc(`submissions/${uid}`).get()]);
  if (account.data()?.stage === 'approved' && !submission.exists) {
    await tellTeam('profile', 'A document to check', 'A member sent a new file.', `/team/profile/${uid}`, uid);
  }
  return { status: 'pending' };
});

/**
 * The personality quiz. Only the answer numbers are sent; the server scores
 * them, so the result on a profile is always one the quiz can give. It needs
 * no review: it changes no facts, only a short description of temperament.
 * Kept on the account (with the answers, private) and on the profile (the
 * result, which other members see).
 */
export const savePersonality = onCall(async (req) => {
  const uid = await activeUid(req);
  const { result, problem } = R.scorePersonality(req.data?.answers);
  if (!result) throw new HttpsError('invalid-argument', problem ?? 'Answer all the questions.');
  await rateLimit(uid, 'personality', 20, 24 * 3600 * 1000);
  const personality = { ...result, at: FieldValue.serverTimestamp() };
  const profile = db.doc(`profiles/${uid}`);
  const batch = db.batch();
  batch.set(accountRef(uid), { personality: { ...personality, answers: req.data.answers } }, { merge: true });
  if ((await profile.get()).exists) batch.update(profile, { personality: result });
  logEvent(batch, uid, 'personality_saved', undefined, { type: result.type });
  await batch.commit();
  return result;
});
