// People who arrange marriages and bring others to MyQalb. An agent writes a
// few details about someone and sends them a link. Nothing is made for that
// person until they sign in with their own number and say yes.
//
// What an agent never gets: a member's id, number, documents, chats, whom they
// proposed to, or that somebody refused them. The person chooses how much of
// the rest the agent sees, and may change it at any time.
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall, type CallableRequest } from 'firebase-functions/v2/https';
import * as R from './rules';
import { accountRef, adminUid, audit, db, idArg, isBanned, limits, notify, rateLimit, uidOf } from './shared';

const DAY = 86400000;
const agentRef = (uid: string) => db.doc(`agents/${uid}`);
/** Someone the team added whose number has not signed in yet, under that number. */
const agentInviteRef = (phone: string) => db.doc(`agentInvites/${phone}`);
/** One person an agent added. Under a hash of their number, so nobody can be added twice. */
const referralRef = (phone: string) => db.doc(`agentReferrals/${R.hashOf(phone)}`);
const referralsOf = (agent: string) => db.collection('agentReferrals').where('agent', '==', agent);
const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);

type Token = { phone_number?: string } & Record<string, unknown>;

/** The caller's own page, if they are an agent who is switched on. Read on every call: a sign-in can be an hour old. */
async function agentOf(req: CallableRequest): Promise<{ uid: string; me: FirebaseFirestore.DocumentData }> {
  const uid = uidOf(req);
  const me = (await agentRef(uid).get()).data();
  if (me?.active !== true) throw new HttpsError('permission-denied', 'Agents only.');
  return { uid, me };
}

/** Whether [uid] is here for themselves. One number is one thing: a member or an agent. */
async function isMember(uid: string): Promise<boolean> {
  const [draft, account, profile] = await Promise.all([db.doc(`drafts/${uid}`).get(), accountRef(uid).get(), db.doc(`profiles/${uid}`).get()]);
  return draft.data()?.quickStart === true || profile.exists || (account.data()?.stage ?? 'draft') !== 'draft';
}

// ─── The admin website ───────────────────────────────────────────────────────

/** Writes an agent's page and opens or closes it in the app. */
async function enroll(uid: string, fields: Omit<R.AgentInput, 'active'> & { active: boolean }, by: string, actor: string): Promise<void> {
  const before = await agentRef(uid).get();
  const { agent: _drop, ...rest } = (await getAuth().getUser(uid)).customClaims ?? {};
  // The claim first: the app fetches it again as soon as it sees the account change.
  await getAuth().setCustomUserClaims(uid, fields.active ? { ...rest, agent: true } : rest);
  const batch = db.batch();
  batch.set(agentRef(uid), {
    ...fields, updatedAt: FieldValue.serverTimestamp(),
    ...(before.exists ? {} : { addedAt: FieldValue.serverTimestamp(), addedBy: by, points: 0, live: 0 }),
  }, { merge: true });
  batch.set(accountRef(uid), { agent: fields.active }, { merge: true });
  batch.delete(agentInviteRef(fields.phone));
  audit(batch, actor, before.exists ? 'agent_update' : 'agent_add', uid, `${fields.name}, ${fields.city}${fields.active ? '' : ', off'}`);
  await batch.commit();
}

/** Adds an agent by their mobile number, or changes one. A number that has not signed in yet waits as an invitation. */
export const adminAgentSave = onCall(async (req) => {
  const actor = adminUid(req);
  const input = R.parseAgent(req.data);
  if (typeof input === 'string') throw new HttpsError('invalid-argument', input);
  const user = await getAuth().getUserByPhoneNumber(input.phone).catch(() => null);
  if (!user) {
    const { active, ...fields } = input;
    const invite = await agentInviteRef(input.phone).get();
    if (!active && !invite.exists) throw new HttpsError('not-found', 'There is no agent with that number.');
    const batch = db.batch();
    if (active) {
      batch.set(invite.ref, {
        ...fields, ...(invite.exists ? {} : { addedAt: FieldValue.serverTimestamp(), addedBy: actor }),
      }, { merge: true });
    } else {
      batch.delete(invite.ref);
    }
    audit(batch, actor, active ? 'agent_invite' : 'agent_invite_withdrawn', 'agentInvites', `${input.name}, ${R.maskPhone(input.phone)}`);
    await batch.commit();
    return { uid: null, invited: active };
  }
  const known = (await agentRef(user.uid).get()).exists;
  if (input.active && !known) {
    if (R.roleOf(user.customClaims) !== 'none' || user.customClaims?.scholar === true) {
      throw new HttpsError('failed-precondition', 'This number belongs to someone on the team or an expert. Ask the agent for another number.');
    }
    if (await isMember(user.uid)) {
      throw new HttpsError('failed-precondition', 'This number already has a profile of its own on MyQalb. Ask the agent for another number.');
    }
  }
  if (!input.active && !known) {
    const invite = await agentInviteRef(input.phone).get();
    if (!invite.exists) throw new HttpsError('not-found', 'There is no agent with that number.');
    const batch = db.batch();
    batch.delete(invite.ref);
    audit(batch, actor, 'agent_invite_withdrawn', 'agentInvites', `${input.name}, ${R.maskPhone(input.phone)}`);
    await batch.commit();
    return { uid: null, invited: false };
  }
  await enroll(user.uid, input, actor, actor);
  return { uid: user.uid, invited: false };
});

/** Every agent and everyone invited, with how many people each has at every step. */
export const adminAgents = onCall(async (req) => {
  adminUid(req);
  const [agents, invites] = await Promise.all([db.collection('agents').get(), db.collection('agentInvites').get()]);
  const counts = await Promise.all(agents.docs.map(async (a) => {
    const of = (status: string) => referralsOf(a.id).where('status', '==', status).count().get().then((s) => s.data().count);
    const [waiting, joined, refused] = await Promise.all([of('waiting'), of('joined'), of('refused')]);
    return { waiting, joined, refused };
  }));
  const shown = (d: FirebaseFirestore.DocumentData) => ({
    name: d.name as string, phone: d.phone as string, city: d.city as string, gender: d.gender as string, note: d.note ?? '', addedAt: millis(d.addedAt),
  });
  return {
    agents: [
      ...agents.docs.map((a, i) => ({
        ...shown(a.data()), uid: a.id, invited: false, active: a.data().active === true, points: a.data().points ?? 0, live: a.data().live ?? 0, ...counts[i],
      })),
      ...invites.docs.map((d) => ({ ...shown(d.data()), uid: '', invited: true, active: true, points: 0, live: 0, waiting: 0, joined: 0, refused: 0 })),
    ].sort((a, b) => (b.addedAt ?? 0) - (a.addedAt ?? 0)),
  };
});

/** The people one agent brought who said yes, so the team can open each one and look for anything odd. */
export const adminAgentPeople = onCall(async (req) => {
  adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const joined = (await referralsOf(uid).where('status', '==', 'joined').limit(300).get()).docs;
  const accounts = joined.length ? await db.getAll(...joined.map((d) => accountRef(d.data().uid))) : [];
  return {
    people: joined.map((d, i) => ({
      uid: d.data().uid as string, name: d.data().name as string, city: d.data().city as string, step: R.agentStep(accounts[i].data()),
      joinedAt: millis(d.data().joinedAt), points: d.data().points ?? 0,
    })).sort((a, b) => (b.joinedAt ?? 0) - (a.joinedAt ?? 0)),
  };
});

/** Deletes an agent who is switched off, with every link to the people they brought. Those people keep their accounts. */
export const adminAgentDelete = onCall(async (req) => {
  const actor = adminUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const a = (await agentRef(uid).get()).data();
  if (!a) throw new HttpsError('not-found', 'They are not on the list any more.');
  if (a.active === true) throw new HttpsError('failed-precondition', 'Switch them off first, then delete them.');
  await forgetAgent(uid);
  const batch = db.batch();
  audit(batch, actor, 'agent_delete', uid, `${a.name}, ${a.city}`);
  await batch.commit();
  return { ok: true };
});

// ─── Signing in ──────────────────────────────────────────────────────────────

/**
 * Takes up the invitation waiting for the number in [token]. Whether this
 * person is an agent, now or already. Only an SMS code puts a number in a token.
 */
export async function takeUpAgentInvite(uid: string, token: Token): Promise<boolean> {
  const me = (await agentRef(uid).get()).data();
  if (me) return me.active === true;
  const invite = token.phone_number ? (await agentInviteRef(token.phone_number).get()).data() : undefined;
  if (!invite || await isMember(uid)) return false;
  const { addedBy, addedAt: _at, ...fields } = invite;
  await enroll(uid, { ...(fields as Omit<R.AgentInput, 'active'>), active: true }, addedBy, uid);
  return true;
}

/** The referral waiting for the number in [token], while it can still be answered and its agent is switched on. */
async function offerFor(token: Token): Promise<{ ref: FirebaseFirestore.DocumentReference; agent: string } | null> {
  if (!token.phone_number) return null;
  const snap = await referralRef(token.phone_number).get();
  const d = snap.data();
  if (d?.status !== 'waiting' || (millis(d.expiresAt) ?? 0) <= Date.now()) return null;
  const agent = (await agentRef(d.agent).get()).data();
  return agent?.active === true ? { ref: snap.ref, agent: agent.name } : null;
}

/** What someone new is asked about when an agent added them: who it was, and what they wrote. */
export async function agentOffer(token: Token): Promise<{ agent: string; name: string; gender: string; city: string; state: string } | null> {
  const offer = await offerFor(token);
  if (!offer) return null;
  const d = (await offer.ref.get()).data()!;
  return { agent: offer.agent, name: d.name, gender: d.gender, city: d.city, state: d.state ?? '' };
}

/**
 * The person's own answer. Yes joins them to the agent and remembers what they
 * agreed to. No deletes what the agent wrote, and the agent is not told who.
 * Either way they can go on and make their own profile.
 */
export const answerAgentOffer = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'agent_answer', 10, 3600000);
  const offer = await offerFor(req.auth!.token);
  if (!offer) throw new HttpsError('not-found', 'This is not open any more.');
  const agree = req.data?.agree === true;
  const share: R.AgentShare = req.data?.counts === true ? 'counts' : 'status';
  await db.runTransaction(async (tx) => {
    const d = (await tx.get(offer.ref)).data();
    if (d?.status !== 'waiting') throw new HttpsError('not-found', 'This is not open any more.');
    if (!agree) {
      tx.set(offer.ref, {
        agent: d.agent, status: 'refused', createdAt: d.createdAt, expiresAt: Timestamp.fromMillis(Date.now() + R.AGENT_REFUSED_DAYS * DAY),
      });
      return;
    }
    tx.set(offer.ref, {
      agent: d.agent, status: 'joined', uid, name: d.name, city: d.city, share, createdAt: d.createdAt,
      joinedAt: FieldValue.serverTimestamp(), done: false, points: 0,
    });
    tx.set(accountRef(uid), { agentLink: { name: offer.agent, share } }, { merge: true });
    tx.set(accountRef(uid).collection('consents').doc('agent_added'), {
      category: 'agent_added', purpose: R.CONSENTS.agent_added, policyVersion: R.POLICY_VERSION,
      acceptedAt: FieldValue.serverTimestamp(), revokedAt: null,
    });
    notify(tx, d.agent, 'agent', 'Someone you added said yes', 'They are now filling in their profile.', '/agent');
  });
  return { ok: true };
});

/** The person changes how much their agent sees. `none` leaves the agent only the name they wrote. */
export const setAgentShare = onCall(async (req) => {
  const uid = uidOf(req);
  const share = req.data?.share;
  if (!R.isAgentShare(share)) throw new HttpsError('invalid-argument', 'Choose what your agent sees.');
  const mine = await db.collection('agentReferrals').where('uid', '==', uid).get();
  if (mine.empty) throw new HttpsError('not-found', 'No agent is connected to your profile.');
  const batch = db.batch();
  mine.docs.forEach((d) => batch.update(d.ref, { share }));
  batch.update(accountRef(uid), { 'agentLink.share': share });
  batch.set(accountRef(uid).collection('consents').doc('agent_added'), {
    revokedAt: share === 'none' ? FieldValue.serverTimestamp() : null,
  }, { merge: true });
  await batch.commit();
  return { share };
});

// ─── The agent's own pages ───────────────────────────────────────────────────

/** Adds someone. The full number is used once, for its hash: the agent's own phone sends the link. */
export const agentAdd = onCall(async (req) => {
  const { uid } = await agentOf(req);
  const lim = await limits();
  const p = R.parseAgentPerson(req.data, lim);
  if (typeof p === 'string') throw new HttpsError('invalid-argument', p);
  if (p.phone === req.auth?.token.phone_number) throw new HttpsError('invalid-argument', 'This is your own number. Write theirs.');
  await rateLimit(uid, 'agent_add', R.AGENT_ADDS_PER_DAY, DAY);
  // The same words whether another agent has them, they said no, or the team banned the number.
  // A number that already has an account is taken without a word, so nobody can find out who is a member.
  const refuse = () => new HttpsError('failed-precondition', 'This person cannot be added now.');
  if (await isBanned([p.phone], [])) throw refuse();
  const ref = referralRef(p.phone);
  await db.runTransaction(async (tx) => {
    const [before, waiting] = await Promise.all([tx.get(ref), tx.get(referralsOf(uid).where('status', '==', 'waiting'))]);
    const d = before.data();
    const over = d !== undefined && d.status !== 'joined' && (millis(d.expiresAt) ?? 0) <= Date.now();
    if (d && !over) {
      if (d.agent === uid && d.status !== 'refused') throw new HttpsError('already-exists', 'You have already added this number.');
      throw refuse();
    }
    const open = waiting.docs.filter((w) => (millis(w.data().expiresAt) ?? 0) > Date.now()).length;
    if (open >= lim.agentWaitingMax) {
      throw new HttpsError('resource-exhausted', 'Too many people are still waiting to say yes. Remind them first, or remove someone.');
    }
    tx.set(ref, {
      agent: uid, status: 'waiting', name: p.name, gender: p.gender, age: p.age, city: p.city, state: p.state, hint: p.phone.slice(-4),
      createdAt: FieldValue.serverTimestamp(), expiresAt: Timestamp.fromMillis(Date.now() + R.AGENT_WAIT_DAYS * DAY),
    });
  });
  return { id: ref.id };
});

/** Takes out someone who has not said yes yet, such as a wrong number. */
export const agentRemove = onCall(async (req) => {
  const { uid } = await agentOf(req);
  const ref = db.doc(`agentReferrals/${idArg(req.data?.id, 'id')}`);
  await db.runTransaction(async (tx) => {
    const d = (await tx.get(ref)).data();
    if (d?.agent !== uid || d.status !== 'waiting') throw new HttpsError('not-found', 'They are not on your list any more.');
    tx.delete(ref);
  });
  return { ok: true };
});

/** The agent's page: their points, and everyone they added with the step each is at. */
export const agentHome = onCall(async (req) => {
  const { uid, me } = await agentOf(req);
  const [lim, snap, refused] = await Promise.all([
    limits(), referralsOf(uid).orderBy('createdAt', 'desc').limit(500).get(),
    referralsOf(uid).where('status', '==', 'refused').count().get(),
  ]);
  const now = Date.now();
  const rows = snap.docs.filter((d) => d.data().status === 'joined' || (d.data().status === 'waiting' && (millis(d.data().expiresAt) ?? 0) > now));
  const joined = rows.filter((d) => d.data().status === 'joined' && d.data().share !== 'none');
  const accounts = new Map(joined.length
    ? (await db.getAll(...joined.map((d) => accountRef(d.data().uid)), { fieldMask: ['stage', 'held', 'suspended'] })).map((a) => [a.id, a.data()])
    : []);
  return {
    me: { name: me.name, city: me.city, phone: me.phone, since: millis(me.addedAt), points: me.points ?? 0, live: me.live ?? 0 },
    pointsEach: lim.agentPoints, liveDays: R.AGENT_LIVE_DAYS, waitDays: R.AGENT_WAIT_DAYS, waitingMax: lim.agentWaitingMax,
    graduatesOnly: lim.graduatesOnly, refused: refused.data().count,
    people: rows.map((r) => {
      const d = r.data();
      const base = { id: r.id, name: d.name, city: d.city };
      if (d.status === 'waiting') {
        return { ...base, step: 'waiting', gender: d.gender, age: d.age, hint: d.hint, addedAt: millis(d.createdAt), expiresAt: millis(d.expiresAt) };
      }
      if (d.share === 'none') return { ...base, step: 'private' };
      return { ...base, step: R.agentStep(accounts.get(d.uid)), addedAt: millis(d.createdAt), joinedAt: millis(d.joinedAt), points: d.points ?? 0, counts: d.share === 'counts' };
    }),
  };
});

/** How many proposals and matches someone has, when they allowed it. Numbers only, never who. */
export const agentPerson = onCall(async (req) => {
  const { uid } = await agentOf(req);
  const d = (await db.doc(`agentReferrals/${idArg(req.data?.id, 'id')}`).get()).data();
  if (d?.agent !== uid || d.status !== 'joined') throw new HttpsError('not-found', 'They are not on your list any more.');
  if (d.share !== 'counts') return { counts: null };
  const count = (q: FirebaseFirestore.Query) => q.count().get().then((s) => s.data().count);
  const [sent, received, matches] = await Promise.all([
    count(db.collection('proposals').where('from', '==', d.uid)), count(db.collection('proposals').where('to', '==', d.uid)),
    count(db.collection('matches').where('users', 'array-contains', d.uid)),
  ]);
  return { counts: { sent, received, matches } };
});

// ─── Every morning ───────────────────────────────────────────────────────────

/** Deletes what an agent wrote about people who never answered, and old refusals. */
export async function tidyAgentReferrals(now: Date): Promise<void> {
  for (;;) {
    const page = await db.collection('agentReferrals').where('expiresAt', '<=', Timestamp.fromDate(now)).limit(200).get();
    if (page.empty) return;
    const batch = db.batch();
    page.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
}

/** Gives the points for every profile that has now been live for a week. Each is given once. */
export async function giveAgentPoints(now: Date): Promise<void> {
  const lim = await limits();
  const open = await db.collection('agentReferrals').where('done', '==', false).get();
  for (let i = 0; i < open.size; i += 200) {
    const page = open.docs.slice(i, i + 200);
    const accounts = await db.getAll(...page.map((d) => accountRef(d.data().uid)));
    for (const [j, row] of page.entries()) {
      const a = accounts[j].data();
      if (!R.agentEarned(a, millis(a?.approvedAt) ?? undefined, now.getTime())) continue;
      await db.runTransaction(async (tx) => {
        const [d, agent] = await Promise.all([tx.get(row.ref), tx.get(agentRef(row.data().agent))]);
        if (d.data()?.done !== false || agent.data()?.active !== true) return;
        tx.update(row.ref, { done: true, points: lim.agentPoints, pointsAt: FieldValue.serverTimestamp() });
        tx.update(agent.ref, { points: FieldValue.increment(lim.agentPoints), live: FieldValue.increment(1) });
        if (lim.agentPoints > 0) notify(tx, agent.id, 'agent', 'You earned points', 'A profile you brought has been live for a week.', '/agent');
      });
    }
  }
}

// ─── Deleting ────────────────────────────────────────────────────────────────

/** Everything about [uid] here, as an agent and as someone an agent brought. Points already given stay with the agent. */
export async function forgetAgent(uid: string): Promise<void> {
  const [brought, mine] = await Promise.all([referralsOf(uid).get(), db.collection('agentReferrals').where('uid', '==', uid).get()]);
  for (const d of brought.docs) {
    const person = d.data().uid as string | undefined;
    if (person && (await accountRef(person).get()).exists) await accountRef(person).update({ agentLink: FieldValue.delete() });
    await d.ref.delete();
  }
  await Promise.all(mine.docs.map((d) => d.ref.delete()));
  await agentRef(uid).delete();
}

/** For *Download my data*: an agent's own page, without the team's note about them. */
export async function agentPageOf(uid: string): Promise<Record<string, unknown> | null> {
  const a = (await agentRef(uid).get()).data();
  if (!a) return null;
  const { note: _note, addedBy: _by, ...page } = a;
  return { ...page, peopleAdded: (await referralsOf(uid).count().get()).data().count };
}
