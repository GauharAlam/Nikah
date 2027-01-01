// The Team page of the app: everything that waits for a person, in one short
// list, and one member's profile as the team checks it. The decisions
// themselves are the same functions the admin website calls.
//
// Suspending, deleting, credits, roles and settings are not here on purpose:
// they stay on the website, where a wrong tap is harder.
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { publicReportId } from './safety';
import { accountRef, db, idArg, isOwnerRequest, limits, readUrl, reviewerUid, selfReview } from './shared';

const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);
type Data = Record<string, any>;

/** The same documents of a collection for many members, by member. */
async function readAll(path: (uid: string) => string, uids: string[]): Promise<Map<string, Data>> {
  if (uids.length === 0) return new Map();
  const snaps = await db.getAll(...uids.map((uid) => db.doc(path(uid))));
  return new Map(snaps.map((s, i) => [uids[i], s.data() ?? {}]));
}

const ageFrom = (dob: unknown): number | null => (typeof dob === 'number' ? R.ageOn(dob, new Date()) : null);

/** Name, age and city of members, from their profile, or their draft before it is live. */
async function peopleOf(ids: string[]) {
  const uids = [...new Set(ids)];
  const [profiles, drafts, experts] = await Promise.all([
    readAll((u) => `profiles/${u}`, uids), readAll((u) => `drafts/${u}`, uids), readAll((u) => `scholars/${u}`, uids),
  ]);
  return (uid: string) => {
    const [p, d, e] = [profiles.get(uid) ?? {}, drafts.get(uid) ?? {}, experts.get(uid) ?? {}];
    return {
      name: (p.name || d.fullName || (e.name ? `${e.title} ${e.name}` : '')) as string,
      age: ageFrom(p.dateOfBirth ?? d.dateOfBirth), city: (p.location || d.homeCity || '') as string,
      live: p.live === true, held: p.held === true, reports: (p.reportCount ?? 0) as number,
    };
  };
}

/** What waits for the team, oldest first in each list. Chats only for admins. */
export const teamInbox = onCall(async (req) => {
  const uid = reviewerUid(req);
  const admin = req.auth!.token.admin === true;
  const mine = (id: string) => id === uid && !isOwnerRequest(req);
  const [submissions, files, reports, questions, held, chats, lim] = await Promise.all([
    db.collection('submissions').orderBy('createdAt').limit(50).get(),
    db.collectionGroup('documents').where('status', 'in', ['pending', 'under_review']).limit(100).get(),
    db.collection('reports').where('status', '==', 'open').orderBy('createdAt').limit(50).get(),
    db.collection('qa').where('status', '==', 'review').limit(100).get(),
    db.collection('profiles').where('held', '==', true).limit(50).get(),
    admin ? db.collection('support').where('waiting', '==', true).limit(100).get() : null,
    limits(),
  ]);

  const waitingFiles = new Map<string, { types: string[]; at: number | null }>();
  for (const f of files.docs) {
    const owner = f.ref.parent.parent!.id;
    const at = millis(f.data().submittedAt);
    const seen = waitingFiles.get(owner);
    waitingFiles.set(owner, { types: [...(seen?.types ?? []), f.id], at: seen?.at != null && at !== null ? Math.min(seen.at, at) : seen?.at ?? at });
  }
  const queued = new Set(submissions.docs.map((s) => s.id));
  // Files of someone who has not sent their profile yet wait for the rest of it.
  const others = [...waitingFiles.keys()].filter((id) => !queued.has(id) && !mine(id));
  const accounts = await readAll((u) => `accounts/${u}`, others);
  const alone = others.filter((id) => accounts.get(id)?.stage === 'approved');

  const open = reports.docs.filter((d) => d.data().target !== uid);
  const heldIds = held.docs.map((d) => d.id).filter((id) => id !== uid);
  const waiting = chats?.docs ?? [];
  const person = await peopleOf([...open.map((d) => d.data().target as string), ...alone, ...heldIds, ...waiting.map((d) => d.id)]);
  const byAge = (a: { at: number | null }, b: { at: number | null }) => (a.at ?? 0) - (b.at ?? 0);

  return {
    admin,
    reports: await Promise.all(open.map(async (d) => {
      const r = d.data();
      return {
        id: await publicReportId(d), uid: r.target, ...person(r.target), reason: r.reason,
        // Each open report is from a different member.
        reports: open.filter((o) => o.data().target === r.target).length,
        details: r.details ?? '',
        // Who reported is left out, so a decision cannot be swayed by it.
        context: r.context ?? 'profile', high: R.REPORT_REASONS_HIGH.includes(r.reason), at: millis(r.createdAt),
      };
    })),
    profiles: [
      ...submissions.docs.filter((s) => !mine(s.id)).map((s) => {
        const { draft = {}, kind, live, holdReasons = [], createdAt } = s.data();
        return {
          uid: s.id, name: draft.fullName ?? '', age: ageFrom(draft.dateOfBirth), city: draft.homeCity ?? '', work: draft.profession ?? '',
          kind: kind === 'edit' ? 'edit' : 'new', live: live === true || kind === 'edit', holdReasons,
          files: waitingFiles.get(s.id)?.types ?? [], at: millis(createdAt),
        };
      }),
      ...alone.map((id) => {
        const { name, age, city, live } = person(id);
        const { types, at } = waitingFiles.get(id)!;
        return { uid: id, name, age, city, work: '', kind: 'files', live, holdReasons: [], files: types, at };
      }),
    ].sort(byAge),
    chats: waiting.map((d) => {
      const { name, age } = person(d.id);
      return { uid: d.id, name, age, text: d.data().lastText ?? '', at: millis(d.data().waitingSince) };
    }).sort(byAge),
    questions: questions.docs.map((d) => {
      const q = d.data();
      return { id: d.id, text: q.text, category: q.category, madhab: q.madhab, public: q.public === true, at: millis(q.askedAt) };
    }).sort(byAge),
    held: heldIds.map((id) => ({ uid: id, ...person(id) })),
    // This many different members reporting someone hides them by itself.
    reportsToHide: lim.reportHoldThreshold,
  };
});

/** A published profile in the words of a draft, so the app reads both the same way. */
const asDraft = (p: Data): Data => ({
  managedBy: p.selfManaged === false ? 'family' : 'self', gender: p.gender, maritalStatus: p.maritalStatus,
  marriageReadiness: p.marriageReadiness, height: p.height, homeCity: p.location, homeCountry: p.country, workSameAsHome: !p.workCity,
  workCity: p.workCity, currentState: p.currentState, currentCountry: p.currentCountry, qualification: p.education,
  almaMaters: p.university ? [p.university] : [], profession: p.profession, company: p.employer, careerDescription: p.careerDescription,
  sect: p.sect, madhab: p.madhab, caste: p.caste, familyLocation: p.family?.location, familyValues: p.family?.values,
  familyBackground: p.family?.background, aboutMe: p.aboutMe, fullName: p.name, dateOfBirth: p.dateOfBirth,
});

/**
 * One member as the team checks them: what they sent and is waiting, or else
 * the profile members see. Never their email or phone number.
 */
export const teamProfile = onCall(async (req) => {
  const reviewer = reviewerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  selfReview(req, reviewer, uid, 'profile');
  const [submission, profile, draft, documents] = await Promise.all([
    db.doc(`submissions/${uid}`).get(), db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get(),
    accountRef(uid).collection('documents').get(),
  ]);
  const sent = submission.data();
  const shown = sent?.draft ?? (profile.exists ? asDraft(profile.data()!) : draft.data());
  if (!shown) throw new HttpsError('not-found', 'This member is not here any more.');
  const paths: string[] = !sent && profile.exists ? profile.data()!.photoPaths ?? [] : R.ownPhotos(shown, uid);
  const urls = await Promise.all(paths.map((p) => readUrl(p, 15).catch(() => '')));
  const isEdit = sent?.kind === 'edit';
  return {
    uid, name: shown.fullName ?? '', age: ageFrom(shown.dateOfBirth), born: shown.dateOfBirth ?? null,
    // The version they are looking at: a decision about an older one is refused.
    waiting: sent ? { version: sent.version, kind: isEdit ? 'edit' : 'new', at: millis(sent.createdAt), holdReasons: sent.holdReasons ?? [] } : null,
    live: profile.data()?.live === true, held: profile.data()?.held === true,
    facts: R.teamFacts(shown),
    checks: sent ? R.thingsToCheck(shown, documents.docs.map((d) => d.id), isEdit, new Date()) : [],
    photos: paths.map((path, i) => ({ path, url: urls[i] })),
    documents: documents.docs.map((d) => {
      const { upload, previous, capture } = R.uploadList(d.data()) as Data;
      return {
        type: d.id, status: d.data().status, waiting: R.documentAwaitsReview(d.data().status), count: (d.data().paths ?? []).length,
        at: millis(d.data().submittedAt), upload, earlier: (previous ?? []).length, ...(capture ? { capture } : {}),
      };
    }),
  };
});
