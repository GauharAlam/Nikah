// Ask a scholar. Approved members ask about deen and marriage; only scholars
// the owner has verified answer, and every answer carries its references.
//
// A question is never shown with a name. Who asked is kept apart, in
// `qaOwners`, which only the server reads, so neither other members nor the
// scholar ever learn it. Members see published questions that were asked in
// public, and their own.
//
// The flow: the member asks (status `review`), the team checks it is in scope
// (`open`), a scholar of the same madhab takes it and answers. A trusted
// scholar's answer is published at once; a new scholar's waits for an admin
// to read it first (`answered`). The team can decline a question with a
// reason, return an answer to its scholar, or take a published one down.
//
// Everything here is read and written through these functions: the rules
// give clients no access to `qa`, `qaOwners` or `scholars`.
import { getAuth } from 'firebase-admin/auth';
import { DocumentSnapshot, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { CallableRequest, HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { accountRef, approvedUid, audit, db, idArg, notify, ownerUid, reviewerUid, stringArg, uidOf } from './shared';

const DAY = 86400000;
/** A scholar who took a question and went quiet frees it for others after this long. */
const CLAIM_DAYS = 3;

const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);
const qaRef = (id: string) => db.doc(`qa/${id}`);
const ownerRef = (id: string) => db.doc(`qaOwners/${id}`);
const scholarRef = (uid: string) => db.doc(`scholars/${uid}`);
const helpfulRef = (uid: string, id: string) => accountRef(uid).collection('qaHelpful').doc(id);

function trimmed(v: unknown, name: string, max: number): string {
  return stringArg(typeof v === 'string' ? v.trim() : v, name, max);
}

/** An answer as members see it: the scholar by name, title and madhab only. */
function answerOf(a: Record<string, unknown> | undefined) {
  if (!a) return null;
  return {
    body: a.body, references: a.references ?? [], name: a.name ?? null, title: a.title ?? null,
    madhab: a.madhab ?? null, at: millis(a.at),
  };
}

/** A question as a member sees it. [mine] adds what only the asker may know. */
function memberItem(d: DocumentSnapshot, mine: boolean, helpfulByMe = false) {
  const q = d.data()!;
  const done = q.status === 'published';
  return {
    id: d.id, category: q.category, madhab: q.madhab, text: q.text, public: q.public === true,
    status: q.status, askedAt: millis(q.askedAt), publishedAt: millis(q.publishedAt),
    answer: done ? answerOf(q.answer) : null,
    helpful: q.helpful ?? 0, helpfulByMe, mine,
    ...(mine ? { declineReason: q.declineReason ?? null } : {}),
  };
}

// ─── Members ─────────────────────────────────────────────────────────────────

export const qaAsk = onCall(async (req) => {
  const uid = approvedUid(req);
  const { category, madhab, text } = req.data ?? {};
  if (!R.isQaCategory(category)) throw new HttpsError('invalid-argument', 'Choose what your question is about.');
  if (!R.isQaMadhab(madhab)) throw new HttpsError('invalid-argument', 'Choose your madhab.');
  const problem = R.qaQuestionProblem(text);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const since = Date.now() - R.QA_WINDOW_DAYS * DAY;
  const ref = db.collection('qa').doc();
  // Counted inside the transaction, so parallel calls cannot pass the limit.
  await db.runTransaction(async (tx) => {
    const asked = await tx.get(db.collection('qaOwners').where('uid', '==', uid));
    if (asked.docs.filter((d) => (millis(d.data().at) ?? 0) >= since).length >= R.QA_PER_WEEK) {
      throw new HttpsError('resource-exhausted', `You can ask ${R.QA_PER_WEEK} questions a week. Please ask again in a few days.`);
    }
    tx.set(ref, {
      category, madhab, text: (text as string).trim(), public: req.data?.public !== false,
      status: 'review', askedAt: FieldValue.serverTimestamp(), helpful: 0, reports: 0, listed: false,
    });
    // Never in the member's history (`events`): staff read that, and the same
    // time on both would tell them who asked.
    tx.set(ownerRef(ref.id), { uid, at: FieldValue.serverTimestamp() });
  });
  return { id: ref.id };
});

/** Answered questions asked in public, newest first, narrowed by madhab, topic or words. */
export const qaList = onCall(async (req) => {
  approvedUid(req);
  const { madhab, category } = req.data ?? {};
  const query = typeof req.data?.query === 'string' ? req.data.query.trim().slice(0, 100) : '';
  const snap = await db.collection('qa').where('listed', '==', true).orderBy('publishedAt', 'desc').limit(500).get();
  const items = snap.docs.filter((d) => {
    const q = d.data();
    if (R.isQaMadhab(madhab) && q.madhab !== madhab) return false;
    if (R.isQaCategory(category) && q.category !== category) return false;
    return query === '' || R.qaMatches(`${q.text}\n${q.answer?.body ?? ''}`, query);
  });
  return { items: items.slice(0, 100).map((d) => memberItem(d, false)) };
});

export const qaGet = onCall(async (req) => {
  const uid = approvedUid(req);
  const id = idArg(req.data?.id, 'id');
  const [q, owner, helpful] = await Promise.all([qaRef(id).get(), ownerRef(id).get(), helpfulRef(uid, id).get()]);
  const mine = owner.data()?.uid === uid;
  if (!q.exists || (!mine && q.data()?.listed !== true)) throw new HttpsError('not-found', 'This question is not available.');
  return memberItem(q, mine, helpful.exists);
});

/** The member's own questions, newest first, in every state. */
export const qaMine = onCall(async (req) => {
  const uid = approvedUid(req);
  const owned = await db.collection('qaOwners').where('uid', '==', uid).limit(200).get();
  if (owned.empty) return { items: [] };
  const snaps = await db.getAll(...owned.docs.map((d) => qaRef(d.id)));
  const items = snaps.filter((s) => s.exists).map((s) => memberItem(s, true));
  return { items: items.sort((a, b) => (b.askedAt ?? 0) - (a.askedAt ?? 0)) };
});

/** Refuses an answer this member cannot read: one not published, or another member's private one. */
async function readable(tx: FirebaseFirestore.Transaction, uid: string, id: string): Promise<DocumentSnapshot> {
  const [q, owner] = await Promise.all([tx.get(qaRef(id)), tx.get(ownerRef(id))]);
  const d = q.data();
  if (d?.status !== 'published' || (d.listed !== true && owner.data()?.uid !== uid)) {
    throw new HttpsError('not-found', 'This question is not available.');
  }
  return q;
}

/** Marks an answer helpful, or takes the mark back. One mark per member. */
export const qaHelpful = onCall(async (req) => {
  const uid = approvedUid(req);
  const id = idArg(req.data?.id, 'id');
  const on = req.data?.on !== false;
  return db.runTransaction(async (tx) => {
    const [q, mark] = await Promise.all([readable(tx, uid, id), tx.get(helpfulRef(uid, id))]);
    let helpful = q.data()?.helpful ?? 0;
    if (on && !mark.exists) {
      tx.set(mark.ref, { at: FieldValue.serverTimestamp() });
      tx.update(q.ref, { helpful: FieldValue.increment(1) });
      helpful++;
    } else if (!on && mark.exists) {
      tx.delete(mark.ref);
      tx.update(q.ref, { helpful: FieldValue.increment(-1) });
      helpful = Math.max(0, helpful - 1);
    }
    return { helpful, helpfulByMe: on };
  });
});

/** Tells the team an answer seems wrong or unsuitable. Kept without the reporter's id. */
export const qaReport = onCall(async (req) => {
  const uid = approvedUid(req);
  const id = idArg(req.data?.id, 'id');
  const reason = trimmed(req.data?.reason, 'reason', R.QA_REASON_MAX);
  const reportRef = qaRef(id).collection('reports').doc(R.hashOf(uid));
  await db.runTransaction(async (tx) => {
    const [q, before] = await Promise.all([readable(tx, uid, id), tx.get(reportRef)]);
    tx.set(reportRef, { reason, at: FieldValue.serverTimestamp() });
    if (!before.exists) tx.update(q.ref, { reports: FieldValue.increment(1) });
  });
  return { ok: true };
});

// ─── Scholars ────────────────────────────────────────────────────────────────

/** A scholar the owner added and has not switched off. */
async function scholarOf(req: CallableRequest): Promise<{ uid: string; s: FirebaseFirestore.DocumentData }> {
  const uid = uidOf(req);
  if (req.auth?.token.scholar !== true) throw new HttpsError('permission-denied', 'Scholars only.');
  const s = (await scholarRef(uid).get()).data();
  if (!s || s.active !== true) throw new HttpsError('permission-denied', 'Your scholar access is switched off.');
  return { uid, s };
}

/** A question as a scholar sees it: never who asked. */
function scholarItem(d: DocumentSnapshot) {
  const q = d.data()!;
  return {
    id: d.id, category: q.category, madhab: q.madhab, text: q.text, public: q.public === true, status: q.status,
    askedAt: millis(q.askedAt), assignedTo: q.assignedTo ?? null, assignedAt: millis(q.assignedAt),
    returnNote: q.returnNote ?? null, draft: q.draft ?? null, answer: answerOf(q.answer),
    publishedAt: millis(q.publishedAt), helpful: q.helpful ?? 0,
  };
}

const claimLapsed = (q: FirebaseFirestore.DocumentData): boolean =>
  !q.assignedTo || (millis(q.assignedAt) ?? 0) < Date.now() - CLAIM_DAYS * DAY;

/** Open questions of the scholar's madhab, and the answers they have given. */
export const scholarQueue = onCall(async (req) => {
  const { uid, s } = await scholarOf(req);
  const [open, answered] = await Promise.all([
    db.collection('qa').where('status', '==', 'open').where('madhab', '==', s.madhab).limit(200).get(),
    db.collection('qa').where('answer.scholar', '==', uid).limit(200).get(),
  ]);
  const waiting = open.docs.filter((d) => d.data().assignedTo === uid || claimLapsed(d.data()));
  // A claim another scholar let lapse shows as free, without naming them.
  const own = (d: DocumentSnapshot) => {
    const item = scholarItem(d);
    return item.assignedTo === uid ? item : { ...item, assignedTo: null, assignedAt: null };
  };
  const byAge = (a: { askedAt: number | null }, b: { askedAt: number | null }) => (a.askedAt ?? 0) - (b.askedAt ?? 0);
  return {
    me: {
      name: s.name, title: s.title, madhab: s.madhab, trusted: s.trusted === true, answered: s.answered ?? 0,
    },
    open: waiting.map(own).sort(byAge),
    answered: answered.docs.map(own)
      .sort((a, b) => (b.answer?.at ?? 0) - (a.answer?.at ?? 0)),
  };
});

/** Takes a question, so two scholars do not write the same answer. */
export const scholarClaim = onCall(async (req) => {
  const { uid, s } = await scholarOf(req);
  const id = idArg(req.data?.id, 'id');
  const release = req.data?.release === true;
  await db.runTransaction(async (tx) => {
    const q = (await tx.get(qaRef(id))).data();
    if (!q || q.status !== 'open' || q.madhab !== s.madhab) throw new HttpsError('not-found', 'This question is not open for you.');
    if (release) {
      if (q.assignedTo === uid) tx.update(qaRef(id), { assignedTo: FieldValue.delete(), assignedAt: FieldValue.delete() });
      return;
    }
    if (q.assignedTo !== uid && !claimLapsed(q)) throw new HttpsError('failed-precondition', 'Another scholar is answering this one.');
    tx.update(qaRef(id), { assignedTo: uid, assignedAt: FieldValue.serverTimestamp() });
  });
  return { ok: true };
});

/** The asker learns their question was answered. Seeded questions have nobody to tell. */
async function tellAsker(tx: FirebaseFirestore.Transaction, id: string, title: string, body: string): Promise<void> {
  const owner = (await tx.get(ownerRef(id))).data()?.uid as string | undefined;
  if (owner) notify(tx, owner, 'qa', title, body, `/home/matches/qa/${id}`);
}

/** What publishing changes on a question. The scholar's count is raised separately. */
const published = (q: FirebaseFirestore.DocumentData) => ({
  status: 'published', publishedAt: FieldValue.serverTimestamp(), listed: q.public === true,
  draft: FieldValue.delete(), returnNote: FieldValue.delete(),
});
const countAnswer = (tx: FirebaseFirestore.Transaction, scholar: string) =>
  tx.set(scholarRef(scholar), { answered: FieldValue.increment(1) }, { merge: true });

export const scholarAnswer = onCall(async (req) => {
  const { uid, s } = await scholarOf(req);
  const id = idArg(req.data?.id, 'id');
  const body = typeof req.data?.body === 'string' ? req.data.body.trim() : '';
  if (body.length < R.QA_ANSWER_MIN) throw new HttpsError('invalid-argument', `Write at least ${R.QA_ANSWER_MIN} characters.`);
  if (body.length > R.QA_ANSWER_MAX) throw new HttpsError('invalid-argument', `Keep the answer under ${R.QA_ANSWER_MAX} characters.`);
  const { refs, problem } = R.parseQaReferences(req.data?.references);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const trusted = s.trusted === true;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(qaRef(id));
    const q = snap.data();
    if (!q || q.status !== 'open' || q.madhab !== s.madhab) throw new HttpsError('not-found', 'This question is not open for you.');
    if (q.assignedTo !== uid && !claimLapsed(q)) throw new HttpsError('failed-precondition', 'Another scholar is answering this one.');
    if (trusted) await tellAsker(tx, id, 'Your question was answered', 'A scholar answered your question with references.');
    tx.update(qaRef(id), {
      answer: { body, references: refs, scholar: uid, name: s.name, title: s.title, madhab: s.madhab, at: FieldValue.serverTimestamp() },
      status: 'answered', assignedTo: uid, ...(trusted ? published(q) : {}),
    });
    if (trusted) countAnswer(tx, uid);
    audit(tx, uid, trusted ? 'qa_answer_published' : 'qa_answer_sent', id);
  });
  return { published: trusted };
});

// ─── The team ────────────────────────────────────────────────────────────────

function adminUid(req: CallableRequest): string {
  const uid = uidOf(req);
  if (req.auth?.token.admin !== true) throw new HttpsError('permission-denied', 'Admins only.');
  return uid;
}

/** A question as the team sees it: the text and state, never who asked. */
function teamItem(d: DocumentSnapshot) {
  const q = d.data()!;
  return {
    ...scholarItem(d), scholar: q.answer?.scholar ?? null, reports: q.reports ?? 0, seeded: q.seeded === true,
    declineReason: q.declineReason ?? null,
  };
}

/** New questions to check, answers waiting to be read, and published answers members reported. */
export const adminQaQueue = onCall(async (req) => {
  reviewerUid(req);
  const [review, answered, reported, open] = await Promise.all([
    db.collection('qa').where('status', '==', 'review').limit(200).get(),
    db.collection('qa').where('status', '==', 'answered').limit(200).get(),
    db.collection('qa').where('reports', '>', 0).limit(100).get(),
    db.collection('qa').where('status', '==', 'open').limit(500).get(),
  ]);
  const oldestFirst = (a: { askedAt: number | null }, b: { askedAt: number | null }) => (a.askedAt ?? 0) - (b.askedAt ?? 0);
  const openByMadhab = Object.fromEntries(R.QA_MADHABS.map((m) => [m, open.docs.filter((d) => d.data().madhab === m).length]));
  return {
    review: review.docs.map(teamItem).sort(oldestFirst),
    answered: answered.docs.map(teamItem).sort(oldestFirst),
    reported: reported.docs.filter((d) => d.data().status === 'published').map(teamItem)
      .sort((a, b) => b.reports - a.reports),
    openByMadhab,
  };
});

/** Lets a new question through to the scholars, or declines it with a reason the asker sees. */
export const adminQaDecide = onCall(async (req) => {
  const actor = reviewerUid(req);
  const id = idArg(req.data?.id, 'id');
  const action = req.data?.action;
  if (action !== 'accept' && action !== 'decline') throw new HttpsError('invalid-argument', 'Unknown action.');
  const reason = action === 'decline' ? trimmed(req.data?.reason, 'reason', R.QA_REASON_MAX) : '';
  const { category, madhab } = req.data ?? {};
  if (category !== undefined && !R.isQaCategory(category)) throw new HttpsError('invalid-argument', 'Unknown topic.');
  if (madhab !== undefined && !R.isQaMadhab(madhab)) throw new HttpsError('invalid-argument', 'Unknown madhab.');
  await db.runTransaction(async (tx) => {
    const q = (await tx.get(qaRef(id))).data();
    if (!q || q.status !== 'review') throw new HttpsError('failed-precondition', 'This question was already decided.');
    if (action === 'decline') {
      await tellAsker(tx, id, 'Your question could not be taken', 'Open it to see why.');
      tx.update(qaRef(id), { status: 'declined', declineReason: reason, reviewedBy: actor, reviewedAt: FieldValue.serverTimestamp() });
    } else {
      tx.update(qaRef(id), {
        status: 'open', reviewedBy: actor, reviewedAt: FieldValue.serverTimestamp(),
        ...(category ? { category } : {}), ...(madhab ? { madhab } : {}),
      });
    }
    audit(tx, actor, `qa_${action}`, id, reason);
  });
  return { ok: true };
});

/** Publishes a new scholar's answer after reading it, or sends it back with a note. */
export const adminQaCheck = onCall(async (req) => {
  const actor = adminUid(req);
  const id = idArg(req.data?.id, 'id');
  const action = req.data?.action;
  if (action !== 'publish' && action !== 'return') throw new HttpsError('invalid-argument', 'Unknown action.');
  const note = action === 'return' ? trimmed(req.data?.note, 'note', R.QA_REASON_MAX) : '';
  await db.runTransaction(async (tx) => {
    const q = (await tx.get(qaRef(id))).data();
    if (!q || q.status !== 'answered' || !q.answer) throw new HttpsError('failed-precondition', 'There is no answer waiting here.');
    if (action === 'publish') {
      await tellAsker(tx, id, 'Your question was answered', 'A scholar answered your question with references.');
      tx.update(qaRef(id), published(q));
      countAnswer(tx, q.answer.scholar);
    } else {
      // Back to the same scholar, with their words kept as a draft to edit.
      tx.update(qaRef(id), {
        status: 'open', returnNote: note, assignedAt: FieldValue.serverTimestamp(),
        draft: { body: q.answer.body, references: q.answer.references ?? [] }, answer: FieldValue.delete(),
      });
    }
    audit(tx, actor, `qa_${action}`, id, note);
  });
  return { ok: true };
});

/** Takes a published answer down. The asker still sees their own question. */
export const adminQaRemove = onCall(async (req) => {
  const actor = adminUid(req);
  const id = idArg(req.data?.id, 'id');
  const reason = trimmed(req.data?.reason, 'reason', R.QA_REASON_MAX);
  await db.runTransaction(async (tx) => {
    const q = (await tx.get(qaRef(id))).data();
    if (!q || q.status !== 'published') throw new HttpsError('failed-precondition', 'Only a published answer can be taken down.');
    tx.update(qaRef(id), { status: 'removed', listed: false, removedReason: reason, removedAt: FieldValue.serverTimestamp() });
    audit(tx, actor, 'qa_remove', id, reason);
  });
  return { ok: true };
});

/**
 * A common question the team asks itself, so the section is not empty on day
 * one. It goes straight to the scholars and is answered in public.
 */
export const adminQaSeed = onCall(async (req) => {
  const actor = adminUid(req);
  const { category, madhab, text } = req.data ?? {};
  if (!R.isQaCategory(category)) throw new HttpsError('invalid-argument', 'Choose a topic.');
  if (!R.isQaMadhab(madhab)) throw new HttpsError('invalid-argument', 'Choose a madhab.');
  const problem = R.qaQuestionProblem(text);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const ref = db.collection('qa').doc();
  const batch = db.batch();
  batch.set(ref, {
    category, madhab, text: (text as string).trim(), public: true, seeded: true, status: 'open',
    askedAt: FieldValue.serverTimestamp(), helpful: 0, reports: 0, listed: false, reviewedBy: actor,
  });
  audit(batch, actor, 'qa_seed', ref.id);
  await batch.commit();
  return { id: ref.id };
});

// ─── The owner's list of scholars ─────────────────────────────────────────────

export const adminScholars = onCall(async (req) => {
  ownerUid(req);
  const snap = await db.collection('scholars').limit(200).get();
  return {
    scholars: snap.docs.map((d) => {
      const s = d.data();
      return {
        uid: d.id, email: s.email ?? null, name: s.name, title: s.title, madhab: s.madhab, institution: s.institution ?? '',
        paid: s.paid === true, trusted: s.trusted === true, active: s.active === true, answered: s.answered ?? 0,
        addedAt: millis(s.addedAt),
      };
    }).sort((a, b) => a.name.localeCompare(b.name)),
  };
});

/**
 * Adds a scholar or changes one. They sign in to the admin website with this
 * email, where they see only their own queue. Their institution is for the
 * owner's records; members see only the name, title and madhab.
 */
export const adminScholarSave = onCall(async (req) => {
  const owner = ownerUid(req);
  const d = req.data ?? {};
  const email = trimmed(d.email, 'email', 254).toLowerCase();
  const name = trimmed(d.name, 'name', 80);
  const institution = typeof d.institution === 'string' ? d.institution.trim().slice(0, 120) : '';
  if (!R.isQaTitle(d.title)) throw new HttpsError('invalid-argument', 'Choose a title.');
  if (!R.isQaMadhab(d.madhab)) throw new HttpsError('invalid-argument', 'Choose a madhab.');
  const user = await getAuth().getUserByEmail(email).catch(() => null);
  if (!user) throw new HttpsError('not-found', 'Nobody has signed in with that email yet. Ask them to sign in to this website once.');
  const active = d.active !== false;
  // Anyone can type an address. Only its owner can prove it.
  if (active && !user.emailVerified) throw new HttpsError('failed-precondition', 'That email is not verified yet. Ask them to sign in to this website with Google.');
  const { scholar: _drop, ...rest } = user.customClaims ?? {};
  await getAuth().setCustomUserClaims(user.uid, active ? { ...rest, scholar: true } : rest);
  if (!active) await getAuth().revokeRefreshTokens(user.uid);
  const before = await scholarRef(user.uid).get();
  const batch = db.batch();
  batch.set(scholarRef(user.uid), {
    email, name, title: d.title, madhab: d.madhab, institution, paid: d.paid === true, trusted: d.trusted === true, active,
    updatedAt: FieldValue.serverTimestamp(),
    ...(before.exists ? {} : { addedAt: FieldValue.serverTimestamp(), addedBy: owner, answered: 0 }),
  }, { merge: true });
  audit(batch, owner, before.exists ? 'scholar_update' : 'scholar_add', user.uid, `${d.title} ${name}, ${d.madhab}${active ? '' : ', off'}`);
  await batch.commit();
  return { uid: user.uid };
});

/**
 * On account deletion. An answered public question stays, since it never
 * named them; only the link to them goes. Everything else they asked goes.
 */
export async function forgetAsker(uid: string): Promise<void> {
  const owned = await db.collection('qaOwners').where('uid', '==', uid).get();
  for (const o of owned.docs) {
    const q = (await qaRef(o.id).get()).data();
    if (!(q?.status === 'published' && q.public === true)) await db.recursiveDelete(qaRef(o.id));
    await o.ref.delete();
  }
}

/**
 * On account deletion of a scholar. Answers stay with the name they were given
 * under; the contact details and the right to answer go.
 */
export async function forgetScholar(uid: string): Promise<void> {
  if (!(await scholarRef(uid).get()).exists) return;
  await scholarRef(uid).update({ active: false, email: FieldValue.delete(), institution: FieldValue.delete() });
}

/** The member's own questions, for their data export. */
export async function questionsOf(uid: string): Promise<Record<string, unknown>[]> {
  const owned = await db.collection('qaOwners').where('uid', '==', uid).limit(500).get();
  if (owned.empty) return [];
  const snaps = await db.getAll(...owned.docs.map((d) => qaRef(d.id)));
  return snaps.filter((s) => s.exists).map((s) => {
    const q = s.data()!;
    return {
      category: q.category, madhab: q.madhab, text: q.text, public: q.public, status: q.status,
      askedAt: q.askedAt, answer: q.status === 'published' ? q.answer?.body ?? null : null,
    };
  });
}
