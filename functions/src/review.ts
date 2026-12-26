import { getAuth } from 'firebase-admin/auth';
import { FieldValue } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { tryBlurCopies } from './photos';
import * as R from './rules';
import {
  accountRef, adminUid, audit, checkUpload, db, idArg, isOwnerRequest, ledger, limits, logEvent, notify, readUrl, reviewerUid, selfReview, stringArg,
} from './shared';

/**
 * Partner preferences, copied once at first approval. After that they change
 * only through `updatePartnerPrefs`, so an older edit snapshot cannot undo them.
 */
function prefsFrom(d: Record<string, any>): Record<string, unknown> {
  const { prefs } = R.parsePartnerPrefs(d);
  return Object.fromEntries(R.PARTNER_PREF_KEYS.map((k) => [k, prefs[k] ?? FieldValue.delete()]));
}

/** The quiz result from the account, for the profile. Never the answers. */
function personalityOf(account: Record<string, any> | undefined): Record<string, unknown> {
  const x = account?.personality;
  if (!x || typeof x.type !== 'string') return {};
  return { personality: { type: x.type, e: x.e, p: x.p } };
}

/** What members may see of a reviewed draft. Partner preferences stay private. */
function cardFrom(
  uid: string, d: Record<string, any>, photoPaths: string[], approvedDocs: string[], live: boolean, blurPaths: string[],
) {
  const location = [d.homeCity, d.homeState].filter(Boolean).join(', ');
  const universities: string[] = d.almaMaters ?? [];
  return {
    id: uid, name: d.fullName, gender: d.gender, dateOfBirth: d.dateOfBirth, photoPaths,
    profession: d.profession, employer: d.company ?? '', education: d.qualification,
    university: universities.join(', '), location, country: d.homeCountry ?? '', caste: d.caste ?? '',
    maritalStatus: d.maritalStatus, marriageReadiness: d.marriageReadiness, height: d.height,
    aboutMe: d.aboutMe ?? '', selfManaged: d.managedBy !== 'family', verified: R.isVerified(approvedDocs), live,
    ...(approvedDocs.length > 0 ? { verifiedDocs: approvedDocs } : {}),
    sect: d.sect ?? '', madhab: d.madhab ?? '', prayer: d.prayer ?? '', practices: d.practices ?? [], children: d.children ?? '',
    languages: d.preferredLanguage ?? '', graduationYear: d.graduationYear ?? '', educationStatus: d.educationStatus ?? '',
    employmentStatus: d.employmentStatus ?? '', workCity: d.workCity ?? '', careerDescription: d.careerDescription ?? '',
    // The current address. An older draft has no state for it: then it is the permanent one, unless they said otherwise.
    currentState: d.currentState ?? (d.workSameAsHome === false ? '' : d.homeState ?? ''),
    currentCountry: d.currentCountry ?? (d.workSameAsHome === false ? '' : d.homeCountry ?? ''),
    family: {
      type: d.familyType ?? '', background: d.familyBackground ?? '', values: d.familyValues ?? '',
      location: d.familyLocation ?? '', siblings: d.siblings ?? '',
      brothers: d.brothers ?? '', sisters: d.sisters ?? '',
    },
    interests: Array.isArray(d.interests) ? d.interests : [], smoking: d.smoking ?? '', fitness: d.fitness ?? '',
    photoPrivacy: d.photoPrivacy === 'matches' ? 'matches' : 'everyone',
    // Blurred copies, shown instead of the photos while the profile is masked.
    blurPaths: blurPaths.length > 0 ? blurPaths : FieldValue.delete(),
    showCaste: d.showCaste !== false, allowFamilyShare: d.allowFamilyShare !== false,
    showOnline: d.showOnline !== false,
  };
}

/** A Premium end date bought before the profile was live, so its card shows the badge too. */
const premiumOf = (account: Record<string, any> | undefined) => (account?.premiumUntil ? { premiumUntil: account.premiumUntil } : {});

/** Blurred copies of [published], made only while the draft asks to mask the profile. */
const blurFor = (uid: string, draft: Record<string, any>, published: string[]) =>
  (draft.photoPrivacy === 'matches' ? tryBlurCopies(uid, published) : Promise.resolve([] as string[]));

/** Set when a profile first goes live, not on later changes, so an edit does not make it "new" again. */
const justLive = () => ({ approvedAt: FieldValue.serverTimestamp(), lastActiveAt: FieldValue.serverTimestamp() });

/** The documents of [uid] that passed review, such as `name-proof`. Not the live photo, which stays off the profile in every way. */
async function approvedDocsOf(uid: string): Promise<string[]> {
  const docs = await accountRef(uid).collection('documents').where('status', '==', 'approved').get();
  return docs.docs.map((d) => d.id).filter((id) => id !== R.LIVE_PHOTO).sort();
}

/**
 * Puts a just-submitted profile live before anyone reviews it. The submission
 * stays in the queue, marked live, so the team still checks it: approving then
 * marks it checked, and asking for changes or rejecting takes it down.
 */
export async function goLiveBeforeReview(uid: string, draft: Record<string, any>, version: number): Promise<void> {
  const paths = photosOf(uid, draft);
  const [published, approvedDocs] = await Promise.all([publishPhotos(uid, paths, version), approvedDocsOf(uid)]);
  const blur = await blurFor(uid, draft, published);
  const staff = await db.collection('staff').where('role', 'in', ['admin', 'reviewer']).get();
  // Suspended or held while the photos were copied: it waits in the queue instead.
  const account = (await accountRef(uid).get()).data();
  if (!R.inGoodStanding({ ...account, stage: 'approved' })) throw new Error('not in good standing');
  const batch = db.batch();
  batch.set(db.doc(`profiles/${uid}`), {
    ...cardFrom(uid, draft, published, approvedDocs, true, blur), ...justLive(), ...prefsFrom(draft), ...premiumOf(account),
    ...personalityOf(account),
  }, { merge: true });
  batch.set(accountRef(uid), {
    stage: 'approved', approvedAt: FieldValue.serverTimestamp(), reviewPending: true,
    rejectionReason: FieldValue.delete(), rejectedPhotos: FieldValue.delete(),
  }, { merge: true });
  batch.set(db.doc(`submissions/${uid}`), { live: true }, { merge: true });
  notify(batch, uid, 'review', 'Your profile is live', 'Members can now see you. Our team will also check it soon.', '/home/discovery');
  logEvent(batch, uid, 'profile_live', undefined, { version });
  for (const s of staff.docs) {
    if (s.id !== uid) notify(batch, s.id, 'review', 'New profile to check', 'A new member is live. Check them on the admin site.', '/notifications');
  }
  await batch.commit();
  await removeOldPublished(uid, [...published, ...blur]);
  const user = await getAuth().getUser(uid);
  await getAuth().setCustomUserClaims(uid, { ...(user.customClaims ?? {}), approved: true });
}

/** The draft's photos, refused if any is not this member's own upload. */
function photosOf(uid: string, draft: Record<string, any>): string[] {
  const own = R.ownPhotos(draft, uid);
  if (own.length !== (draft.photos ?? []).length) throw new HttpsError('failed-precondition', 'Photos must belong to this member.');
  return own;
}

/** A submission with warning signs: hidden until checked, and the team told why. */
export async function holdForReview(uid: string, reasons: string[]): Promise<void> {
  const staff = await db.collection('staff').where('role', 'in', ['admin', 'reviewer']).get();
  const batch = db.batch();
  batch.set(db.doc(`submissions/${uid}`), { holdReasons: reasons }, { merge: true });
  for (const s of staff.docs) {
    if (s.id !== uid) {
      notify(batch, s.id, 'review', 'Profile held for your check', 'A new profile has warning signs. It stays hidden until you check it.', '/notifications');
    }
  }
  await batch.commit();
}

export const listReviewQueue = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const submissions = await db.collection('submissions').orderBy('createdAt').limit(50).get();
  const held = await db.collection('profiles').where('held', '==', true).limit(50).get();
  // Nobody sees their own submission in the queue, except the owner.
  const queued = submissions.docs.filter((d) => d.id !== reviewer || isOwnerRequest(req));
  const items = await Promise.all(queued.map(async (s) => {
    const draft = s.data().draft ?? {};
    const docs = await accountRef(s.id).collection('documents').get();
    const paths = R.ownPhotos(draft, s.id);
    const photoUrls = await Promise.all(paths.map((p) => readUrl(p, 15).catch(() => '')));
    return {
      uid: s.id, draft, version: s.data().version, isEdit: s.data().kind === 'edit', live: s.data().live === true,
      holdReasons: (s.data().holdReasons as string[] | undefined) ?? [],
      photos: paths.map((path, i) => ({ path, url: photoUrls[i] })),
      documents: docs.docs.map((x) => ({
        type: x.id, status: x.data().status, count: (x.data().paths ?? []).length, ...R.uploadList(x.data()),
      })),
    };
  }));
  return {
    items,
    held: held.docs.map((d) => ({ uid: d.id, name: d.data().name, reports: d.data().reportCount ?? 0 })),
  };
});

const FILE_CHANGED = 'The member has changed this file. Refresh the page and look again.';

/** Links to a document's files. With `upload`, to that upload, which may be an earlier one. */
export const getDocumentUrl = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const type = idArg(req.data?.type, 'type');
  selfReview(req, reviewer, uid, 'documents');
  if (!R.DOC_TYPES.includes(type)) throw new HttpsError('invalid-argument', 'Unknown document type.');
  const ref = db.doc(`accounts/${uid}/documents/${type}`);
  const snap = await ref.get();
  const upload = req.data?.upload == null ? null : idArg(req.data.upload, 'upload');
  const earlier = upload === null || upload === R.uploadId(snap.data()?.paths) ? null : R.earlierUpload(snap.data(), upload);
  if (earlier === undefined) throw new HttpsError('failed-precondition', FILE_CHANGED);
  const paths: string[] = earlier?.paths ?? snap.data()?.paths ?? [];
  const urls = await Promise.all(paths.map((p) => readUrl(p, 5)));
  const batch = db.batch();
  audit(batch, reviewer, 'document_viewed', uid, earlier ? `${type} (earlier upload)` : type);
  if (!earlier && snap.data()?.status === 'pending') batch.update(ref, { status: 'under_review' });
  await batch.commit();
  return { urls };
});

/** Copies reviewed photos to a path no client can write, so approval cannot be bypassed. */
async function publishPhotos(uid: string, paths: string[], version: number): Promise<string[]> {
  const bucket = getStorage().bucket();
  return Promise.all(paths.map(async (path, i) => {
    await checkUpload(path, R.PHOTO_TYPES);
    const target = `published/${uid}/${version}-${i}.jpg`;
    await bucket.file(path).copy(bucket.file(target));
    return target;
  }));
}

async function removeOldPublished(uid: string, keep: string[]): Promise<void> {
  const [files] = await getStorage().bucket().getFiles({ prefix: `published/${uid}/` });
  await Promise.all(files.filter((f) => !keep.includes(f.name)).map((f) => f.delete().catch(() => undefined)));
}

export const reviewProfile = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const self = selfReview(req, reviewer, uid, 'profile');
  const decision = req.data?.decision;
  if (!R.isReviewDecision(decision)) throw new HttpsError('invalid-argument', 'Unknown decision.');
  const approve = decision === 'approve';
  const reason = approve ? '' : stringArg(req.data?.reason, 'reason', 300);
  const rejectedPhotos: string[] = Array.isArray(req.data?.rejectedPhotos)
    ? req.data.rejectedPhotos.filter((p: unknown) => typeof p === 'string').slice(0, 6) : [];

  const [subSnap, accSnap] = await Promise.all([db.doc(`submissions/${uid}`).get(), accountRef(uid).get()]);
  const sub = subSnap.data();
  const account = accSnap.data() ?? {};
  if (!sub || (account.stage !== 'submitted' && account.editsPending !== true && account.reviewPending !== true)) {
    throw new HttpsError('failed-precondition', 'This profile is not waiting for review.');
  }
  if (req.data?.version !== sub.version) {
    throw new HttpsError('failed-precondition', 'This profile changed. Reload the queue.');
  }
  const draft = sub.draft as Record<string, any>;
  const isEdit = sub.kind === 'edit';
  // Already live before review: approving only marks it checked.
  const wasLive = sub.live === true;
  const lim = await limits();
  let approved = false;
  let shown = false;

  const batch = db.batch();
  audit(batch, reviewer, `profile_${decision}`, uid, self ? `${sub.version} (owner, own profile)` : String(sub.version));
  logEvent(batch, uid, `review_${decision}`, undefined, { edit: isEdit, version: sub.version });
  batch.delete(subSnap.ref);
  if (!approve && isEdit) {
    batch.set(accountRef(uid), { editsPending: false, rejectionReason: reason, rejectedPhotos, reviewedBy: reviewer }, { merge: true });
    notify(batch, uid, 'review', 'Your changes were not published', reason, '/profile/edit');
    await batch.commit();
    return { ok: true };
  }
  if (approve) {
    const problems = R.draftProblems(draft as R.Draft, lim, new Date());
    if (problems.length > 0) throw new HttpsError('failed-precondition', problems[0], { problems });
    const paths = photosOf(uid, draft);
    if (draft.managedBy === 'family' && account.subjectConfirmed !== true) {
      throw new HttpsError('failed-precondition', 'The person has not confirmed this profile from their own phone.');
    }
    const [published, approvedDocs] = await Promise.all([publishPhotos(uid, paths, sub.version), approvedDocsOf(uid)]);
    const blur = await blurFor(uid, draft, published);
    // Approving what someone wrote never lifts a hold, a suspension or their own
    // pause. Read again here, since copying the photos took a moment.
    const fresh = (await accountRef(uid).get()).data();
    const now = { ...fresh, stage: 'approved' } as R.Standing;
    approved = R.inGoodStanding(now);
    shown = R.showsProfile(now);
    batch.set(db.doc(`profiles/${uid}`), {
      ...cardFrom(uid, draft, published, approvedDocs, shown, blur), ...(isEdit ? {} : prefsFrom(draft)),
      ...(isEdit || wasLive ? {} : justLive()), ...premiumOf(fresh), ...personalityOf(fresh),
    }, { merge: true });
    batch.set(accountRef(uid), {
      stage: 'approved', ...(wasLive ? {} : { approvedAt: FieldValue.serverTimestamp() }), reviewedBy: reviewer,
      editsPending: false, reviewPending: FieldValue.delete(),
      rejectionReason: FieldValue.delete(), rejectedPhotos: FieldValue.delete(),
    }, { merge: true });
    if (wasLive || !shown) {
      notify(batch, uid, 'review', 'Your profile was checked', 'Our team checked your profile. Thank you.', '/home/discovery');
    } else {
      notify(batch, uid, 'review', isEdit ? 'Your changes are live' : 'Your profile is approved',
        isEdit ? 'Your profile was updated.' : 'Your profile is now live.', '/home/discovery');
    }
    await batch.commit();
    await removeOldPublished(uid, [...published, ...blur]);
  } else {
    const stage = decision === 'changes' ? 'changes_requested' : 'rejected';
    batch.set(accountRef(uid), {
      stage, rejectionReason: reason, rejectedPhotos, reviewedBy: reviewer, reviewPending: FieldValue.delete(),
    }, { merge: true });
    if ((await db.doc(`profiles/${uid}`).get()).exists) batch.update(db.doc(`profiles/${uid}`), { live: false });
    notify(batch, uid, 'review', 'Your profile needs changes', reason, '/review/status');
    await batch.commit();
  }
  // The claim opens member-only rules, so it follows the committed decision.
  const user = await getAuth().getUser(uid);
  await getAuth().setCustomUserClaims(uid, { ...(user.customClaims ?? {}), approved });
  if (approve && !isEdit) await rewardInviter(uid, draft.inviteCode);
  return { ok: true };
});

/**
 * Paid once, only when the invited member passes review, so fake sign-ups
 * earn nothing. Both are rewarded: the inviter up to their lifetime cap, the
 * friend with a welcome amount.
 */
async function rewardInviter(uid: string, rawCode: unknown): Promise<void> {
  const code = R.normalizeCode(rawCode);
  if (!code) return;
  const lim = await limits();
  if (!lim.featureInvites) return;
  await db.runTransaction(async (tx) => {
    const invite = await tx.get(db.doc(`inviteCodes/${code}`));
    const inviter = invite.data()?.uid as string | undefined;
    const claim = db.doc(`inviteClaims/${uid}`);
    if (!inviter || inviter === uid || (await tx.get(claim)).exists) return;
    const acc = (await tx.get(accountRef(inviter))).data() ?? {};
    const reward = R.inviteReward(acc.inviteCredits, lim);
    const welcome = Math.max(0, lim.inviteFriendCredits);
    tx.set(claim, { inviter, reward, welcome, createdAt: FieldValue.serverTimestamp() });
    tx.set(accountRef(inviter), {
      invitedCount: FieldValue.increment(1), inviteCredits: FieldValue.increment(reward),
      purchasedCredits: FieldValue.increment(reward),
    }, { merge: true });
    if (reward > 0) ledger(tx, inviter, reward, 'invite_reward', { friend: uid });
    if (reward > 0) notify(tx, inviter, 'contact', 'You earned contact credits', 'Someone you invited was approved.', '/invite');
    logEvent(tx, inviter, 'invite_rewarded', uid, { credits: reward });
    logEvent(tx, uid, 'joined_by_invite', inviter, { credits: welcome });
    if (welcome > 0) {
      tx.set(accountRef(uid), { purchasedCredits: FieldValue.increment(welcome), inviteWelcome: welcome }, { merge: true });
      ledger(tx, uid, welcome, 'invite_welcome', { inviter });
      notify(tx, uid, 'contact', 'You got free contact credits', 'A gift for joining with a friend\'s invite.', '/invite');
    }
  });
}

/**
 * Decides on a document. With `upload`, the decision is about that file and no
 * other, so a file sent in the meantime is never approved unseen. An admin may
 * also approve an earlier upload, or one that was turned down.
 */
export const reviewDocument = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const type = idArg(req.data?.type, 'type');
  if (!R.DOC_TYPES.includes(type)) throw new HttpsError('invalid-argument', 'Unknown document type.');
  const self = selfReview(req, reviewer, uid, 'documents');
  const decision = req.data?.decision as R.DocDecision;
  const outcome = R.DOC_OUTCOME[decision];
  if (!outcome) throw new HttpsError('invalid-argument', 'Unknown decision.');
  const approve = decision === 'approve';
  const reason = approve ? '' : stringArg(req.data?.reason, 'reason', 300);
  const ref = db.doc(`accounts/${uid}/documents/${type}`);

  const upload = req.data?.upload == null ? null : idArg(req.data.upload, 'upload');

  await db.runTransaction(async (tx) => {
    const d = (await tx.get(ref)).data();
    const isCurrent = upload === null || upload === R.uploadId(d?.paths);
    const earlier = isCurrent ? undefined : R.earlierUpload(d, upload!);
    if (!isCurrent && !earlier) throw new HttpsError('failed-precondition', FILE_CHANGED);
    if (earlier) {
      if (!approve) throw new HttpsError('failed-precondition', 'An earlier file can only be approved.');
      if (d?.status === 'approved') throw new HttpsError('failed-precondition', 'This document is already approved.');
      adminUid(req);
    } else if (approve && upload !== null && R.documentTurnedDown(d?.status)) {
      adminUid(req);
    } else if (!R.documentAwaitsReview(d?.status)) {
      throw new HttpsError('failed-precondition', 'This document is not waiting for review.');
    }
    tx.set(ref, {
      status: outcome, reviewedBy: reviewer, reviewedAt: FieldValue.serverTimestamp(),
      rejectionReason: approve ? FieldValue.delete() : reason,
      // The approved file becomes the document, and the newer one joins the earlier uploads.
      ...(earlier ? { paths: earlier.paths, submittedAt: earlier.submittedAt, previous: R.uploadsAfter(d, earlier.paths),
        ...(earlier.capture ? { capture: earlier.capture } : {}) } : {}),
    }, { merge: true });
    const notes = [
      earlier ? 'earlier upload' : R.documentTurnedDown(d?.status) ? 'turned down before' : '', self ? 'owner, own document' : '',
    ].filter(Boolean).join(', ');
    audit(tx, reviewer, `document_${decision}`, uid, notes ? `${type} (${notes})` : type);
    notify(tx, uid, 'verification', approve ? 'Document approved' : 'Document needs attention',
      approve ? 'Your document passed review.' : reason, '/profile/verify');
  });

  const approved = await approvedDocsOf(uid);
  const profile = db.doc(`profiles/${uid}`);
  if ((await profile.get()).exists) await profile.update({ verified: R.isVerified(approved), verifiedDocs: approved });
  return { ok: true };
});
