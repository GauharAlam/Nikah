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
// Questions for legal experts and relationship advisors use the same road:
// `madhab` holds 'legal' or 'advisor' instead of a school, and only the people
// the owner added there answer them. An app that does not know a kind never
// gets it: `qaList` and `qaExperts` leave it out unless asked.
//
// The owner adds an expert by email. If nobody has proved that email yet, the
// page waits in `expertInvites` and is taken up by whoever proves it, in the
// app or on the website. In the app an expert gets a desk of their own.
//
// Everything here is read and written through these functions: the rules
// give clients no access to `qa`, `qaOwners`, `scholars` or `expertInvites`.
import { getAuth } from 'firebase-admin/auth';
import { DocumentSnapshot, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { CallableRequest, HttpsError, onCall } from 'firebase-functions/v2/https';
import { agentOffer, takeUpAgentInvite } from './agents';
import * as R from './rules';
import { accountRef, adminUid, approvedUid, audit, db, idArg, notify, ownerUid, reviewerUid, stringArg, tellTeam, uidOf } from './shared';
import { takeUpStaffRole } from './staff';

const DAY = 86400000;
/** A scholar who took a question and went quiet frees it for others after this long. */
const CLAIM_DAYS = 3;

const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);
const qaRef = (id: string) => db.doc(`qa/${id}`);
const ownerRef = (id: string) => db.doc(`qaOwners/${id}`);
const scholarRef = (uid: string) => db.doc(`scholars/${uid}`);
/** An expert's page, waiting under their email until they prove it. An email may hold a slash. */
const expertInviteRef = (email: string) => db.doc(`expertInvites/${encodeURIComponent(email)}`);
const helpfulRef = (uid: string, id: string) => accountRef(uid).collection('qaHelpful').doc(id);

function trimmed(v: unknown, name: string, max: number): string {
  return stringArg(typeof v === 'string' ? v.trim() : v, name, max);
}

/** An answer as members see it: the scholar by name, title and madhab, and the id of their page. */
function answerOf(a: Record<string, unknown> | undefined) {
  if (!a) return null;
  return {
    body: a.body, references: a.references ?? [], name: a.name ?? null, title: a.title ?? null,
    madhab: a.madhab ?? null, at: millis(a.at),
    expert: typeof a.scholar === 'string' ? R.expertId(a.scholar) : null,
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

/** A question for a legal expert or an advisor is only taken while somebody is there to answer it. */
async function needExpert(desk: typeof R.QA_LEGAL | typeof R.QA_ADVISOR): Promise<void> {
  const experts = await db.collection('scholars').where('madhab', '==', desk).get();
  if (experts.docs.some((d) => d.data().active === true)) return;
  throw new HttpsError('failed-precondition', desk === R.QA_LEGAL
    ? 'There is no legal expert here yet. Please check again later.'
    : 'There is no relationship advisor here yet. Please check again later.');
}

// ─── Members ─────────────────────────────────────────────────────────────────

export const qaAsk = onCall(async (req) => {
  const uid = approvedUid(req);
  const { category, madhab, text } = req.data ?? {};
  if (!R.isQaDesk(madhab)) throw new HttpsError('invalid-argument', 'Choose your madhab.');
  if (!R.isDeskCategory(madhab, category)) throw new HttpsError('invalid-argument', 'Choose what your question is about.');
  const problem = R.qaQuestionProblem(text);
  if (problem) throw new HttpsError('invalid-argument', problem);
  if (madhab === R.QA_LEGAL || madhab === R.QA_ADVISOR) await needExpert(madhab);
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
  // Not left out if they are on the team themselves: that would tell the others who asked.
  await tellTeam('question', 'New community question', 'Read it before an expert sees it.', `/team/question/${ref.id}`);
  return { id: ref.id };
});

/**
 * Answered questions asked in public, newest first, narrowed by madhab, topic
 * or words. Answers of legal experts and advisors come only to an app that
 * asks for them.
 */
export const qaList = onCall(async (req) => {
  approvedUid(req);
  const { madhab, category } = req.data ?? {};
  const legal = req.data?.legal === true || madhab === R.QA_LEGAL;
  const advisor = req.data?.advisor === true || madhab === R.QA_ADVISOR;
  const query = typeof req.data?.query === 'string' ? req.data.query.trim().slice(0, 100) : '';
  // Opening the page needs only the newest. Looking for something reads further back.
  const narrowed = query !== '' || R.isQaDesk(madhab) || (typeof category === 'string' && category !== '');
  const snap = await db.collection('qa').where('listed', '==', true).orderBy('publishedAt', 'desc').limit(narrowed ? 500 : 120).get();
  const items = snap.docs.filter((d) => {
    const q = d.data();
    if (q.madhab === R.QA_LEGAL && !legal) return false;
    if (q.madhab === R.QA_ADVISOR && !advisor) return false;
    if (R.isQaDesk(madhab) && q.madhab !== madhab) return false;
    if (typeof category === 'string' && category !== '' && q.category !== category) return false;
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

/** A scholar, legal expert or relationship advisor as members see them in a list. */
function expertItem(uid: string, s: FirebaseFirestore.DocumentData) {
  const legal = s.madhab === R.QA_LEGAL;
  return {
    id: R.expertId(uid), name: s.name, title: s.title, madhab: s.madhab, languages: s.languages ?? [],
    // No count for a legal expert: advocates may not be ranked or promoted.
    answered: legal ? null : s.answered ?? 0,
    city: s.city ?? '',
  };
}

async function activeExperts(): Promise<FirebaseFirestore.QueryDocumentSnapshot[]> {
  const snap = await db.collection('scholars').where('active', '==', true).limit(200).get();
  return snap.docs;
}

/** Everyone who answers, by name. Relationship advisors come only to an app that knows them, from build 18. */
export const qaExperts = onCall(async (req) => {
  approvedUid(req);
  const advisor = req.data?.advisor === true;
  const experts = (await activeExperts()).map((d) => expertItem(d.id, d.data())).filter((e) => advisor || e.madhab !== R.QA_ADVISOR);
  return { items: experts.sort((a, b) => String(a.name).localeCompare(String(b.name))) };
});

/** One expert's page: who they are and the public questions they answered, newest first. */
export const qaExpert = onCall(async (req) => {
  approvedUid(req);
  const id = idArg(req.data?.id, 'id');
  const doc = (await activeExperts()).find((d) => R.expertId(d.id) === id);
  if (!doc) throw new HttpsError('not-found', 'This page is not available any more.');
  const s = doc.data();
  const legal = s.madhab === R.QA_LEGAL;
  // Where they studied and work is theirs to show or keep.
  const showPlaces = s.showInstitution === true;
  const answers = await db.collection('qa').where('answer.scholar', '==', doc.id).where('listed', '==', true).limit(200).get();
  return {
    ...expertItem(doc.id, s),
    about: s.about ?? '', since: millis(s.addedAt),
    studies: showPlaces ? s.studies ?? [] : [],
    // Never for an advocate: their qualifications may be listed, their career may not be advertised.
    work: showPlaces && !legal ? s.work ?? [] : [],
    // Builds before 18 know only this one line.
    institution: showPlaces && !legal ? s.institution ?? '' : '',
    enrolment: legal ? s.enrolment ?? '' : '', barCouncil: legal ? s.barCouncil ?? '' : '',
    answers: answers.docs.map((d) => memberItem(d, false))
      .sort((a, b) => (b.publishedAt ?? 0) - (a.publishedAt ?? 0)).slice(0, 20),
  };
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
  if (req.auth?.token.scholar !== true) throw new HttpsError('permission-denied', 'Only the people our team added can answer.');
  const s = (await scholarRef(uid).get()).data();
  if (!s || s.active !== true) throw new HttpsError('permission-denied', 'Your right to answer is switched off.');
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

/** Tells everyone who can answer [desk] that a question waits. Reads before it writes, so call it first in [tx]. */
async function tellDesk(tx: FirebaseFirestore.Transaction, desk: string, id: string): Promise<void> {
  const experts = await tx.get(db.collection('scholars').where('madhab', '==', desk).limit(200));
  for (const e of experts.docs) {
    if (e.data().active === true) notify(tx, e.id, 'expert', 'A new question for you', 'Open it to read it and answer.', `/expert/q/${id}`);
  }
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
  // A claim another scholar let lapse shows as free, without naming them or what they wrote.
  const own = (d: DocumentSnapshot) => {
    const item = scholarItem(d);
    if (item.assignedTo !== uid) return { ...item, assignedTo: null, assignedAt: null, dueAt: null, returnNote: null, draft: null };
    // When it goes back to the others if they do not answer.
    return { ...item, dueAt: item.status === 'open' && item.assignedAt !== null ? item.assignedAt + CLAIM_DAYS * DAY : null };
  };
  const byAge = (a: { askedAt: number | null }, b: { askedAt: number | null }) => (a.askedAt ?? 0) - (b.askedAt ?? 0);
  return {
    me: {
      name: s.name, title: s.title, madhab: s.madhab, trusted: s.trusted === true, answered: s.answered ?? 0,
      // Their own page, in full: what members see of it depends on showInstitution.
      about: s.about ?? '', languages: s.languages ?? [], city: s.city ?? '', studies: s.studies ?? [], work: s.work ?? [],
      showInstitution: s.showInstitution === true, enrolment: s.enrolment ?? '', barCouncil: s.barCouncil ?? '', since: millis(s.addedAt),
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
    if (q.assignedTo !== uid && !claimLapsed(q)) throw new HttpsError('failed-precondition', 'Someone else is answering this one.');
    tx.update(qaRef(id), {
      assignedTo: uid, assignedAt: FieldValue.serverTimestamp(),
      // What the last person wrote, and the team's note on it, was for them alone.
      ...(q.assignedTo === uid ? {} : { returnNote: FieldValue.delete(), draft: FieldValue.delete() }),
    });
  });
  return { ok: true };
});

/** A question nobody has taken. What the last person wrote goes too: it was for them alone. */
const unclaimed = {
  assignedTo: FieldValue.delete(), assignedAt: FieldValue.delete(), returnNote: FieldValue.delete(), draft: FieldValue.delete(),
};

/** What the asker reads when their question is answered. */
const answeredText = (desk: unknown): string =>
  desk === R.QA_LEGAL ? 'A legal expert answered your question.'
    : desk === R.QA_ADVISOR ? 'A relationship advisor answered your question.' : 'A scholar answered your question with references.';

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
  const { refs, problem } = R.parseQaReferences(req.data?.references, s.madhab);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const trusted = s.trusted === true;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(qaRef(id));
    const q = snap.data();
    if (!q || q.status !== 'open' || q.madhab !== s.madhab) throw new HttpsError('not-found', 'This question is not open for you.');
    if (q.assignedTo !== uid && !claimLapsed(q)) throw new HttpsError('failed-precondition', 'Someone else is answering this one.');
    if (trusted) await tellAsker(tx, id, 'Your question was answered', answeredText(q.madhab));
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
  const openByMadhab = Object.fromEntries(R.QA_DESKS.map((m) => [m, open.docs.filter((d) => d.data().madhab === m).length]));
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
  if (madhab !== undefined && !R.isQaDesk(madhab)) throw new HttpsError('invalid-argument', 'Unknown madhab.');
  await db.runTransaction(async (tx) => {
    const q = (await tx.get(qaRef(id))).data();
    if (!q || q.status !== 'review') throw new HttpsError('failed-precondition', 'This question was already decided.');
    if (action === 'decline') {
      await tellAsker(tx, id, 'Your question could not be taken', 'Open it to see why.');
      tx.update(qaRef(id), { status: 'declined', declineReason: reason, reviewedBy: actor, reviewedAt: FieldValue.serverTimestamp() });
    } else {
      if (!R.isDeskCategory(madhab ?? q.madhab, category ?? q.category)) {
        throw new HttpsError('invalid-argument', 'That topic does not go with who should answer. Choose another topic.');
      }
      await tellDesk(tx, madhab ?? q.madhab, id);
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
    // The owner may have deleted them since. Nothing may bring their entry back.
    const here = (await tx.get(scholarRef(q.answer.scholar))).exists;
    if (action === 'publish') {
      await tellAsker(tx, id, 'Your question was answered', answeredText(q.madhab));
      if (here) notify(tx, q.answer.scholar, 'expert', 'Your answer is published', 'Our team read it and sent it on.', '/expert/answers');
      tx.update(qaRef(id), published(q));
      if (here) countAnswer(tx, q.answer.scholar);
    } else if (!here) {
      // Nobody is left to change it, so another expert may take the question.
      tx.update(qaRef(id), { status: 'open', answer: FieldValue.delete(), ...unclaimed });
    } else {
      notify(tx, q.answer.scholar, 'expert', 'Your answer came back', 'Read the note from our team, then send it again.', `/expert/q/${id}`);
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
    if (q.answer?.scholar) {
      notify(tx, q.answer.scholar, 'expert', 'Your answer was taken down', 'Write to our team if you want to know more.', '/expert/answers');
    }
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
  if (!R.isQaDesk(madhab)) throw new HttpsError('invalid-argument', 'Choose a madhab.');
  if (!R.isDeskCategory(madhab, category)) throw new HttpsError('invalid-argument', 'Choose a topic.');
  const problem = R.qaQuestionProblem(text);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const ref = db.collection('qa').doc();
  await db.runTransaction(async (tx) => {
    await tellDesk(tx, madhab, ref.id);
    tx.set(ref, {
      category, madhab, text: (text as string).trim(), public: true, seeded: true, status: 'open',
      askedAt: FieldValue.serverTimestamp(), helpful: 0, reports: 0, listed: false, reviewedBy: actor,
    });
    audit(tx, actor, 'qa_seed', ref.id);
  });
  return { id: ref.id };
});

// ─── The owner's list of scholars ─────────────────────────────────────────────

export const adminScholars = onCall(async (req) => {
  ownerUid(req);
  const [added, invited] = await Promise.all([
    db.collection('scholars').limit(200).get(), db.collection('expertInvites').limit(200).get(),
  ]);
  return {
    scholars: [...added.docs, ...invited.docs].map((d) => {
      const s = d.data();
      // An invited person has no account yet, so no id.
      const waits = d.ref.parent.id === 'expertInvites';
      return {
        uid: waits ? '' : d.id, invited: waits, email: s.email ?? null, name: s.name, title: s.title, madhab: s.madhab, institution: s.institution ?? '',
        paid: s.paid === true, trusted: s.trusted === true, active: s.active === true, answered: s.answered ?? 0,
        addedAt: millis(s.addedAt), about: s.about ?? '', languages: s.languages ?? [],
        studies: s.studies ?? [], work: s.work ?? [], showInstitution: s.showInstitution === true, enrolment: s.enrolment ?? '', barCouncil: s.barCouncil ?? '', city: s.city ?? '',
      };
    }).sort((a, b) => a.name.localeCompare(b.name)),
  };
});

/** The words an expert's page shows, checked. A field an older website leaves out keeps what it was. */
function pageFields(d: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  const text = (key: string, max: number) => {
    if (typeof d[key] === 'string') out[key] = (d[key] as string).trim().slice(0, max);
  };
  text('about', R.EXPERT_ABOUT_MAX);
  text('enrolment', 40);
  text('barCouncil', 80);
  text('city', 60);
  if (Array.isArray(d.languages)) {
    const langs = d.languages.filter((l): l is string => typeof l === 'string').map((l) => l.trim().slice(0, 30)).filter((l) => l !== '');
    out.languages = [...new Set(langs)].slice(0, R.EXPERT_LANGUAGES_MAX);
  }
  if (typeof d.showInstitution === 'boolean') out.showInstitution = d.showInstitution;
  if (d.studies !== undefined) {
    const studies = R.expertStudies(d.studies, new Date());
    if (typeof studies === 'string') throw new HttpsError('invalid-argument', studies);
    out.studies = studies;
    // The places in one line, for builds before 18.
    if (studies.length > 0) out.institution = [...new Set(studies.map((s) => s.place))].join(', ').slice(0, 120);
  }
  if (d.work !== undefined) {
    const work = R.expertWork(d.work, new Date());
    if (typeof work === 'string') throw new HttpsError('invalid-argument', work);
    out.work = work;
  }
  return out;
}

/**
 * Adds a scholar, legal expert or relationship advisor, or changes one. They
 * sign in to the app (or the admin website) with this email and see only
 * their own questions. An email nobody has proved yet becomes an invitation,
 * so they need not sign in first. Members see
 * their page: name, title, madhab, languages and a few words about them, and
 * where they studied and work only if they agreed. Email and payment stay here.
 */
export const adminScholarSave = onCall(async (req) => {
  const owner = ownerUid(req);
  const d = req.data ?? {};
  const email = trimmed(d.email, 'email', 254).toLowerCase();
  const name = trimmed(d.name, 'name', 80);
  const institution = typeof d.institution === 'string' ? d.institution.trim().slice(0, 120) : '';
  if (!R.isQaDesk(d.madhab)) throw new HttpsError('invalid-argument', 'Choose a madhab.');
  const legal = d.madhab === R.QA_LEGAL;
  if (!R.isDeskTitle(d.madhab, d.title)) throw new HttpsError('invalid-argument', 'Choose a title.');
  const page = pageFields(d);
  if (legal && (!page.enrolment || !page.barCouncil)) {
    throw new HttpsError('invalid-argument', 'Write their bar council enrolment number and which bar council it is.');
  }
  // Anyone may call themselves an advisor, so what they studied is what the team checks.
  if (d.madhab === R.QA_ADVISOR && !(Array.isArray(page.studies) && page.studies.length > 0)) {
    throw new HttpsError('invalid-argument', 'Write what they studied, such as a degree in psychology or a course in counselling.');
  }
  const active = d.active !== false;
  const fields = {
    email, name, title: d.title, madhab: d.madhab, institution, paid: d.paid === true, trusted: d.trusted === true, active, ...page,
  };
  const user = await getAuth().getUserByEmail(email).catch(() => null);
  // Anyone can type an address. Only its owner can prove it, so until then it stays an invitation.
  // An account made only to prove an email for someone (`proofFor`) goes away again, so it never counts.
  const known = user !== null && user.customClaims?.proofFor === undefined
    && (user.emailVerified || (await scholarRef(user.uid).get()).exists);
  if (!known || (active && !user.emailVerified)) {
    const invite = await expertInviteRef(email).get();
    const batch = db.batch();
    if (active) {
      batch.set(invite.ref, {
        ...fields, updatedAt: FieldValue.serverTimestamp(),
        ...(invite.exists ? {} : { addedAt: FieldValue.serverTimestamp(), addedBy: owner }),
      }, { merge: true });
    } else {
      if (!invite.exists) throw new HttpsError('not-found', 'There is nobody with that email here yet.');
      batch.delete(invite.ref);
    }
    audit(batch, owner, active ? 'scholar_invite' : 'scholar_invite_withdrawn', 'expertInvites', `${email}, ${d.title} ${name}, ${d.madhab}`);
    await batch.commit();
    return { uid: null, invited: active };
  }
  await enroll(user.uid, fields, owner, owner);
  return { uid: user.uid, invited: false };
});

/**
 * Deletes an expert who is switched off: their page, email and everything
 * written about them. Published answers stay, with the name they were given
 * under. A question they had taken goes back to the others.
 */
export const adminScholarDelete = onCall(async (req) => {
  const owner = ownerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  await db.runTransaction(async (tx) => {
    const s = (await tx.get(scholarRef(uid))).data();
    if (!s) throw new HttpsError('not-found', 'They are not on the list any more.');
    // Switching off is what takes their right to answer away, so it comes first.
    if (s.active === true) throw new HttpsError('failed-precondition', 'Switch them off first, then delete them.');
    const taken = await tx.get(db.collection('qa').where('assignedTo', '==', uid).where('status', '==', 'open'));
    taken.docs.forEach((d) => tx.update(d.ref, unclaimed));
    tx.delete(scholarRef(uid));
    audit(tx, owner, 'scholar_delete', uid, `${s.title} ${s.name}, ${s.madhab}`);
  });
  return { ok: true };
});

/** Writes an expert's page and gives or takes the right to answer. [by] is the owner who added them. */
async function enroll(uid: string, fields: Record<string, unknown> & { email: string; active: boolean }, by: string, actor: string): Promise<void> {
  const { active, email } = fields;
  const before = await scholarRef(uid).get();
  const batch = db.batch();
  batch.set(scholarRef(uid), {
    ...fields, updatedAt: FieldValue.serverTimestamp(),
    ...(before.exists ? {} : { addedAt: FieldValue.serverTimestamp(), addedBy: by, answered: 0 }),
  }, { merge: true });
  // The app watches this, so the desk opens or closes at once. The claim is what counts.
  batch.set(accountRef(uid), { expert: active }, { merge: true });
  batch.delete(expertInviteRef(email));
  audit(batch, actor, before.exists ? 'scholar_update' : 'scholar_add', uid, `${fields.title} ${fields.name}, ${fields.madhab}${active ? '' : ', off'}`);
  const { scholar: _drop, ...rest } = (await getAuth().getUser(uid)).customClaims ?? {};
  // The claim first: the app fetches it again as soon as it sees the account change.
  await getAuth().setCustomUserClaims(uid, active ? { ...rest, scholar: true } : rest);
  await batch.commit();
  // No session is ended when they are switched off: every call of theirs reads `active` first,
  // and they may be a member too.
}

/**
 * Takes up the invitation waiting for the email in [token], once it is proved.
 * Whether this person answers questions, now or already.
 */
export async function takeUpExpertInvite(uid: string, token: { email?: string; email_verified?: boolean }): Promise<boolean> {
  if (token.email && token.email_verified === true) {
    const invite = (await expertInviteRef(token.email.toLowerCase()).get()).data();
    if (invite) {
      const { addedBy, addedAt: _at, updatedAt: _updated, ...fields } = invite;
      await enroll(uid, fields as Parameters<typeof enroll>[1], addedBy, uid);
      return true;
    }
  }
  return (await scholarRef(uid).get()).data()?.active === true;
}

/**
 * Asked by the app when someone new signs in: whether the owner added them as
 * an expert, or to the team, whether the team added them as an agent, and
 * whether an agent added them.
 */
export const expertJoin = onCall(async (req) => {
  const uid = uidOf(req);
  const token = req.auth!.token;
  const expert = await takeUpExpertInvite(uid, token);
  const team = (await takeUpStaffRole(uid, token)).role;
  if (expert || team !== 'none') return { expert, team, agent: false, addedBy: null };
  const agent = await takeUpAgentInvite(uid, token);
  return { expert, team, agent, addedBy: agent ? null : await agentOffer(token) };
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
  const gone = ['email', 'institution', 'studies', 'work', 'about', 'languages', 'enrolment', 'barCouncil', 'city'];
  await scholarRef(uid).update({ active: false, ...Object.fromEntries(gone.map((f) => [f, FieldValue.delete()])) });
}

/** An expert's own page, for their data export. */
export async function expertPageOf(uid: string): Promise<Record<string, unknown> | null> {
  const { addedBy: _by, ...page } = (await scholarRef(uid).get()).data() ?? {};
  return page.name ? page : null;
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
