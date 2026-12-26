import { getAuth } from 'firebase-admin/auth';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { moveProposal } from './proposals';
import * as R from './rules';
import {
  accountRef, activeUid, approvedUid, audit, blockedEitherWay, chatWaliQuery, db, idArg, isPremium, newUniqueCode, notify, rateLimit, stringArg, uidOf,
} from './shared';

// A family member sees only what the owner grants, one permission at a time.
// See docs/FAMILY_ACCESS_MODEL.md. Chats only with read_chats, and both people in
// the chat are told. Nothing here reaches documents, contact details or the account.

const familyRef = (member: string) => db.doc(`family/${member}`);
const membershipRef = (member: string, guardian: string) => familyRef(member).collection('memberships').doc(guardian);
const linkRef = (guardian: string, member: string) => db.doc(`familyLinks/${guardian}/circles/${member}`);
const inviteIndex = (code: string) => db.doc(`familyInviteIndex/${R.hashOf(code)}`);

function history(writer: FirebaseFirestore.Transaction | FirebaseFirestore.WriteBatch, member: string, actor: string, action: string, detail = ''): void {
  (writer as FirebaseFirestore.WriteBatch).set(familyRef(member).collection('history').doc(), {
    actor, action, detail, at: FieldValue.serverTimestamp(),
  });
}

function phoneArg(value: unknown): string {
  const phone = stringArg(value, 'phone', 20);
  if (!/^\+[1-9]\d{6,14}$/.test(phone)) throw new HttpsError('invalid-argument', 'Enter a valid phone number.');
  return phone;
}

function permissionsArg(value: unknown): string[] {
  const list = value === undefined ? R.DEFAULT_FAMILY_PERMISSIONS : value;
  if (!R.validPermissions(list)) throw new HttpsError('invalid-argument', 'Unknown permission.');
  return [...new Set(list)];
}

function verifiedPhone(req: { auth?: { token: { phone_number?: string } } }): string {
  const phone = req.auth?.token.phone_number;
  if (!phone) throw new HttpsError('failed-precondition', 'Verify your phone number first.');
  return phone;
}

/** The member's grant to this guardian, or a refusal. Checked on every call. */
async function requirePermission(member: string, guardian: string, permission: string): Promise<void> {
  const granted = (await membershipRef(member, guardian).get()).data()?.permissions as string[] | undefined;
  if (!granted?.includes(permission)) throw new HttpsError('permission-denied', 'Not allowed.');
}

export const createFamilyInvite = onCall(async (req) => {
  const uid = approvedUid(req);
  const name = stringArg(req.data?.name, 'name', 40);
  const relationship = stringArg(req.data?.relationship, 'relationship', 20);
  if (!R.FAMILY_RELATIONSHIPS.includes(relationship)) throw new HttpsError('invalid-argument', 'Unknown relationship.');
  const phoneHash = R.hashOf(phoneArg(req.data?.phone));
  const permissions = permissionsArg(req.data?.permissions);
  await rateLimit(uid, 'family_invite', 10, 86400000);

  const ref = familyRef(uid).collection('invitations').doc();
  const expiresAt = Timestamp.fromMillis(Date.now() + R.FAMILY_INVITE_DAYS * 86400000);
  const code = await newUniqueCode((c) => inviteIndex(c), () => ({ member: uid, invitation: ref.id }));
  const batch = db.batch();
  batch.set(ref, {
    name, relationship, phoneHash, permissions, status: 'pending', expiresAt, resends: 0,
    codeHash: R.hashOf(code), createdAt: FieldValue.serverTimestamp(),
  });
  history(batch, uid, uid, 'invited', relationship);
  await batch.commit();
  return { code, id: ref.id };
});

async function openInvite(tx: FirebaseFirestore.Transaction, code: string, phone: string) {
  const index = inviteIndex(code);
  const entry = (await tx.get(index)).data();
  const unavailable = new HttpsError('not-found', 'That code did not work. Check it, and that you use the phone number it was sent to.');
  if (!entry) throw unavailable;
  const ref = familyRef(entry.member).collection('invitations').doc(entry.invitation);
  const invite = (await tx.get(ref)).data();
  // The same answer for a wrong phone, so a code cannot be probed.
  if (!invite || invite.status !== 'pending' || invite.phoneHash !== R.hashOf(phone) ||
      (invite.expiresAt as Timestamp).toMillis() < Date.now()) throw unavailable;
  return { index, ref, invite, member: entry.member as string };
}

export const joinFamily = onCall(async (req) => {
  const uid = uidOf(req);
  const phone = verifiedPhone(req);
  const code = R.normalizeCode(req.data?.code);
  if (!code) throw new HttpsError('invalid-argument', 'That code is not valid.');
  await rateLimit(uid, 'family_join', 5, 3600000);
  const joined = await db.runTransaction(async (tx) => {
    const { index, ref, invite, member } = await openInvite(tx, code, phone);
    if (member === uid) throw new HttpsError('invalid-argument', 'You cannot join your own family circle.');
    tx.delete(index); // Single use, so a forwarded code cannot admit anyone else.
    tx.update(ref, { status: 'accepted', respondedAt: FieldValue.serverTimestamp() });
    tx.set(membershipRef(member, uid), {
      name: invite.name, relationship: invite.relationship, permissions: invite.permissions,
      status: 'active', joinedAt: FieldValue.serverTimestamp(),
    });
    tx.set(familyRef(member), {
      guardians: FieldValue.arrayUnion(uid), names: { [uid]: invite.name },
    }, { merge: true });
    tx.set(linkRef(uid, member), { member, relationship: invite.relationship, joinedAt: FieldValue.serverTimestamp() });
    tx.set(accountRef(uid), { familyOf: member }, { merge: true });
    history(tx, member, uid, 'joined', invite.relationship);
    notify(tx, member, 'family', 'Family update', 'Someone accepted your family invitation.', '/family/circle');
    return { member, chats: (invite.permissions as string[]).includes('read_chats'), relationship: invite.relationship as string };
  });
  if (joined.chats) await noteChatAccess(joined.member, joined.relationship, true);
  return { member: joined.member };
});

export const rejectFamilyInvite = onCall(async (req) => {
  const uid = uidOf(req);
  const phone = verifiedPhone(req);
  const code = R.normalizeCode(req.data?.code);
  if (!code) throw new HttpsError('invalid-argument', 'That code is not valid.');
  await rateLimit(uid, 'family_join', 5, 3600000);
  await db.runTransaction(async (tx) => {
    const { index, ref, member } = await openInvite(tx, code, phone);
    tx.delete(index);
    tx.update(ref, { status: 'rejected', respondedAt: FieldValue.serverTimestamp() });
    history(tx, member, uid, 'rejected');
  });
  return { ok: true };
});

export const cancelFamilyInvite = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = familyRef(uid).collection('invitations').doc(idArg(req.data?.id, 'id'));
  await db.runTransaction(async (tx) => {
    const invite = (await tx.get(ref)).data();
    if (invite?.status !== 'pending') throw new HttpsError('failed-precondition', 'This invitation is closed.');
    tx.delete(db.doc(`familyInviteIndex/${invite.codeHash}`));
    tx.update(ref, { status: 'cancelled' });
    history(tx, uid, uid, 'cancelled', invite.relationship);
  });
  return { ok: true };
});

export const resendFamilyInvite = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = familyRef(uid).collection('invitations').doc(idArg(req.data?.id, 'id'));
  const invite = (await ref.get()).data();
  if (invite?.status !== 'pending') throw new HttpsError('failed-precondition', 'This invitation is closed.');
  if ((invite.resends ?? 0) >= R.FAMILY_INVITE_RESENDS) throw new HttpsError('resource-exhausted', 'Send a new invitation instead.');
  const code = await newUniqueCode((c) => inviteIndex(c), () => ({ member: uid, invitation: ref.id }));
  const batch = db.batch();
  batch.delete(db.doc(`familyInviteIndex/${invite.codeHash}`));
  batch.update(ref, {
    codeHash: R.hashOf(code), resends: FieldValue.increment(1),
    expiresAt: Timestamp.fromMillis(Date.now() + R.FAMILY_INVITE_DAYS * 86400000),
  });
  history(batch, uid, uid, 'resent', invite.relationship);
  await batch.commit();
  return { code };
});

export const updateGuardianPermissions = onCall(async (req) => {
  const uid = uidOf(req);
  const guardian = idArg(req.data?.guardian, 'guardian');
  const permissions = permissionsArg(req.data?.permissions);
  const change = await db.runTransaction(async (tx) => {
    const ref = membershipRef(uid, guardian);
    const before = (await tx.get(ref)).data();
    if (!before) throw new HttpsError('not-found', 'That person is not in your family circle.');
    tx.update(ref, { permissions });
    history(tx, uid, uid, 'permissions_changed', permissions.join(','));
    notify(tx, guardian, 'family', 'Family update', 'Your access was updated.', '/family/view');
    const had = ((before.permissions ?? []) as string[]).includes('read_chats');
    const has = permissions.includes('read_chats');
    return { had, has, relationship: String(before.relationship ?? 'other') };
  });
  if (change.had !== change.has) await noteChatAccess(uid, change.relationship, change.has);
  return { ok: true };
});

/** Removes a guardian from one circle. Takes effect on their next request. */
export async function dropGuardian(member: string, guardian: string, actor: string): Promise<void> {
  const membership = (await membershipRef(member, guardian).get()).data();
  const others = await db.collection(`familyLinks/${guardian}/circles`).limit(10).get();
  const next = others.docs.map((d) => d.id).find((id) => id !== member);
  const batch = db.batch();
  batch.delete(membershipRef(member, guardian));
  batch.delete(linkRef(guardian, member));
  batch.set(familyRef(member), { guardians: FieldValue.arrayRemove(guardian), names: { [guardian]: FieldValue.delete() } }, { merge: true });
  batch.set(accountRef(guardian), { familyOf: next ?? FieldValue.delete() }, { merge: true });
  history(batch, member, actor, 'removed');
  await batch.commit();
  if (((membership?.permissions ?? []) as string[]).includes('read_chats')) {
    await noteChatAccess(member, String(membership?.relationship ?? 'other'), false);
  }
}

export const removeGuardian = onCall(async (req) => {
  const uid = uidOf(req);
  const guardian = idArg(req.data?.guardian, 'guardian');
  const member = req.data?.member === undefined ? uid : idArg(req.data.member, 'member');
  if (uid !== member && uid !== guardian) throw new HttpsError('permission-denied', 'Not allowed.');
  // Already gone, or never there: nothing to change on anyone's account.
  if (!(await membershipRef(member, guardian).get()).exists) return { ok: true };
  await dropGuardian(member, guardian, uid);
  return { ok: true };
});

export const shareWithFamily = onCall(async (req) => {
  const uid = await activeUid(req);
  const id = idArg(req.data?.profile, 'profile');
  const [snap, blocked, viewed] = await Promise.all([
    db.doc(`profiles/${id}`).get(), blockedEitherWay(uid, id),
    accountRef(uid).collection('viewed').doc(id).get(),
  ]);
  const d = snap.data();
  if (!d || d.live !== true || blocked || !viewed.exists && !(await isPremium(uid))) throw new HttpsError('not-found', 'This profile is unavailable.');
  if (d.allowFamilyShare === false) throw new HttpsError('permission-denied', 'This member has turned off sharing.');
  await familyRef(uid).collection('shortlist').doc(id).set({
    profileId: id, firstName: String(d.name).split(' ')[0], age: R.ageOn(d.dateOfBirth, new Date()), education: d.education ?? '',
    university: d.university ?? '', profession: d.profession ?? '', location: d.location ?? '',
    maritalStatus: d.maritalStatus ?? '', sharedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

export const giveFamilyOpinion = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  const id = idArg(req.data?.profile, 'profile');
  const opinion = req.data?.opinion;
  if (!R.FAMILY_OPINIONS.includes(opinion)) throw new HttpsError('invalid-argument', 'Unknown opinion.');
  await requirePermission(member, uid, 'view_shortlist');
  await familyRef(member).collection('shortlist').doc(id).update({ [`opinions.${uid}`]: opinion });
  return { ok: true };
});

/** What this guardian may see of the member, decided per permission. */
export const familyOverview = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  const granted = ((await membershipRef(member, uid).get()).data()?.permissions ?? null) as string[] | null;
  if (!granted) throw new HttpsError('permission-denied', 'Not allowed.');
  const out: Record<string, unknown> = { permissions: granted };
  if (granted.includes('view_profile')) {
    const p = (await db.doc(`profiles/${member}`).get()).data();
    out.profile = p ? {
      name: String(p.name).split(' ')[0], education: p.education ?? '', profession: p.profession ?? '',
      location: p.location ?? '', live: p.live === true,
    } : null;
  }
  if (granted.includes('view_proposals') || granted.includes('manage_proposals')) {
    const received = await db.collection('proposals').where('to', '==', member).where('status', '==', 'pending').limit(30).get();
    const profiles = await Promise.all(received.docs.map((d) => db.doc(`profiles/${d.data().from}`).get()));
    out.proposals = received.docs.map((d, i) => {
      const p = profiles[i].data();
      return {
        from: d.data().from, firstName: String(p?.name ?? '').split(' ')[0],
        education: p?.education ?? '', profession: p?.profession ?? '', location: p?.location ?? '',
      };
    });
  }
  return out;
});

/** A guardian answers a proposal for the member, only with that grant. */
export const familyRespondProposal = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  const from = idArg(req.data?.from, 'from');
  await requirePermission(member, uid, 'manage_proposals');
  const accept = req.data?.accept === true;
  await moveProposal(db.doc(`proposals/${R.proposalId(from, member)}`), member, accept ? 'accepted' : 'declined');
  const batch = db.batch();
  history(batch, member, uid, accept ? 'proposal_accepted' : 'proposal_declined', from);
  audit(batch, uid, 'family_proposal_answer', member, from);
  notify(batch, member, 'family', 'Family update', 'A family member answered a proposal for you.', '/home/proposals');
  await batch.commit();
  return { ok: true };
});

// ─── Chats, only with read_chats ─────────────────────────────────────────────

/** The member's guardians who may read and write in their chats. */
export async function chatWalisOf(member: string): Promise<{ uid: string; name: string; relationship: string }[]> {
  const snap = await familyRef(member).collection('memberships').where('permissions', 'array-contains', 'read_chats').get();
  return snap.docs.map((d) => ({ uid: d.id, name: String(d.data().name ?? ''), relationship: String(d.data().relationship ?? 'other') }));
}

/**
 * Opens or shuts writing in the chats that need [member]'s wali, after who may
 * read their chats changed. Returns the ids of the chats that opened.
 */
async function syncWali(member: string): Promise<Set<string>> {
  return db.runTransaction(async (tx) => {
    const waliIn = !(await tx.get(chatWaliQuery(member))).empty;
    const chats = await tx.get(db.collection('matches').where('waliFor', '==', member).limit(200));
    const changed = chats.docs.filter((d) => d.data().status === 'active' && d.data().waliIn !== waliIn);
    changed.forEach((d) => tx.update(d.ref, { waliIn }));
    return new Set(waliIn ? changed.map((d) => d.id) : []);
  });
}

/**
 * Puts a line in each of the member's open chats when a guardian's chat access
 * starts or ends, so both people always know. The other person is also told.
 */
async function noteChatAccess(member: string, relationship: string, on: boolean): Promise<void> {
  const opened = await syncWali(member);
  const matches = await db.collection('matches').where('users', 'array-contains', member).limit(200).get();
  const batch = db.batch();
  for (const m of matches.docs) {
    if (m.data().status !== 'active') continue;
    batch.set(m.ref.collection('messages').doc(), {
      sender: 'system', system: on ? 'wali_on' : 'wali_off', waliOf: member, relationship,
      text: on ? 'A family member can now read and write in this chat.' : 'A family member can no longer read this chat.',
      sentAt: FieldValue.serverTimestamp(),
    });
    const other = (m.data().users as string[]).find((u) => u !== member);
    if (other && opened.has(m.id)) {
      notify(batch, other, 'match', 'Chat is open', 'Her wali has joined. You can start talking now.', `/chat/${member}`);
    } else if (other && on) {
      notify(batch, other, 'message', 'Chat update', 'A family member of your match can now read and write in your chat.', `/chat/${member}`);
    }
  }
  await batch.commit();
}

/** The open chat between the member and another person, or a refusal. With [toWrite], also one still waiting for a wali. */
async function openChatOf(member: string, other: string, toWrite = false): Promise<FirebaseFirestore.DocumentReference> {
  const ref = db.doc(`matches/${R.pairId(member, other)}`);
  const m = (await ref.get()).data();
  if (!m || !(m.users as string[]).includes(member) || m.status !== 'active') {
    throw new HttpsError('not-found', 'This chat is not open.');
  }
  if (toWrite && m.waliIn === false) throw new HttpsError('failed-precondition', 'The chat opens once her wali joins.');
  return ref;
}

/** A guardian's list of the member's open chats. */
export const familyChats = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  await requirePermission(member, uid, 'read_chats');
  const matches = await db.collection('matches').where('users', 'array-contains', member).limit(200).get();
  const open = matches.docs.filter((d) => d.data().status === 'active');
  const others = open.map((d) => (d.data().users as string[]).find((u) => u !== member) ?? '');
  const profiles = await Promise.all(others.map((o) => db.doc(`profiles/${o}`).get()));
  return {
    chats: open.map((d, i) => ({
      other: others[i],
      firstName: String(profiles[i].data()?.name ?? '').split(' ')[0],
      lastMessage: String(d.data().lastMessage ?? ''),
      lastMessageAt: (d.data().lastMessageAt as Timestamp | undefined)?.toMillis() ?? null,
    })),
  };
});

/** One chat of the member, newest 50 messages, or the 50 before `before`. */
export const familyMessages = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  const other = idArg(req.data?.other, 'other');
  await requirePermission(member, uid, 'read_chats');
  const ref = await openChatOf(member, other);
  let q = ref.collection('messages').orderBy('sentAt', 'desc').limit(50);
  if (typeof req.data?.before === 'number') q = q.startAfter(Timestamp.fromMillis(req.data.before));
  const snap = await q.get();
  return {
    messages: snap.docs.reverse().map((d) => {
      const m = d.data();
      const from = m.system ? 'system' : m.waliOf ? (m.sender === uid ? 'me' : 'wali') : m.sender === member ? 'member' : 'other';
      return {
        id: d.id, text: String(m.text ?? ''), at: (m.sentAt as Timestamp | undefined)?.toMillis() ?? Date.now(), from,
        senderName: m.senderName ?? null, relationship: m.relationship ?? null, system: m.system ?? null,
        waliOf: m.waliOf ?? null,
      };
    }),
  };
});

/** A guardian writes in the member's chat. The message carries their name and relationship. */
export const familySendMessage = onCall(async (req) => {
  const uid = uidOf(req);
  const member = idArg(req.data?.member, 'member');
  const other = idArg(req.data?.other, 'other');
  const text = stringArg(req.data?.text, 'text', 2000).trim();
  if (!text) throw new HttpsError('invalid-argument', 'text is invalid.');
  const problem = R.chatTextProblem(text);
  if (problem) throw new HttpsError('invalid-argument', problem);
  const membership = (await membershipRef(member, uid).get()).data();
  if (!((membership?.permissions ?? []) as string[]).includes('read_chats')) throw new HttpsError('permission-denied', 'Not allowed.');
  await rateLimit(uid, 'wali_message', 100, 86400000);
  const ref = await openChatOf(member, other, true);
  const doc = ref.collection('messages').doc();
  await doc.set({
    sender: uid, text, sentAt: FieldValue.serverTimestamp(), waliOf: member,
    senderName: String(membership?.name ?? ''), relationship: String(membership?.relationship ?? 'other'),
  });
  return { id: doc.id };
});

/** For someone in a chat: which family members on either side can read and write in it. */
export const chatFamily = onCall(async (req) => {
  const uid = uidOf(req);
  const other = idArg(req.data?.other, 'other');
  await openChatOf(uid, other);
  const [mine, theirs] = await Promise.all([chatWalisOf(uid), chatWalisOf(other)]);
  const shown = (w: { name: string; relationship: string }) => ({ name: w.name, relationship: w.relationship });
  return { mine: mine.map(shown), theirs: theirs.map(shown) };
});

// ─── The person a family-managed profile is about ────────────────────────────

/** Called by submitProfile. Returns the code the subject enters on their own phone. */
export async function issueSubjectCode(member: string, subjectPhone: string): Promise<string> {
  const code = await newUniqueCode((c) => db.doc(`subjectConfirmations/${R.hashOf(c)}`), () => ({
    member, phoneHash: R.hashOf(phoneArg(subjectPhone)), status: 'pending',
  }));
  return code;
}

export const confirmSubject = onCall(async (req) => {
  const uid = uidOf(req);
  const phone = verifiedPhone(req);
  const code = R.normalizeCode(req.data?.code);
  if (!code) throw new HttpsError('invalid-argument', 'That code is not valid.');
  await rateLimit(uid, 'family_join', 5, 3600000);
  const agree = req.data?.agree === true;
  const ref = db.doc(`subjectConfirmations/${R.hashOf(code)}`);
  await db.runTransaction(async (tx) => {
    const c = (await tx.get(ref)).data();
    if (!c || c.status !== 'pending' || c.phoneHash !== R.hashOf(phone)) {
      throw new HttpsError('not-found', 'That code is not valid or has expired.');
    }
    tx.update(ref, { status: agree ? 'confirmed' : 'refused', subject: uid });
    if (agree) {
      tx.set(accountRef(c.member), { subjectConfirmed: true, subjectUid: uid }, { merge: true });
      tx.set(db.doc(`familySubjects/${uid}`), { member: c.member });
      tx.set(accountRef(uid), { subjectOf: c.member }, { merge: true });
      tx.set(accountRef(c.member).collection('consents').doc('subject_confirmed'), {
        category: 'subject_confirmed', purpose: R.CONSENTS.subject_confirmed, policyVersion: R.POLICY_VERSION,
        acceptedAt: FieldValue.serverTimestamp(), revokedAt: null,
      });
    } else {
      tx.set(accountRef(c.member), { stage: 'changes_requested', rejectionReason: 'The person did not agree to this profile.' }, { merge: true });
      tx.delete(db.doc(`submissions/${c.member}`));
    }
    notify(tx, c.member, 'review', 'Your profile needs attention',
      agree ? 'The person confirmed this profile.' : 'The person did not agree to this profile.', '/review/status');
  });
  return { ok: true };
});

/** The subject takes the profile down. Never needs the operator's agreement. */
export const withdrawSubject = onCall(async (req) => {
  const uid = uidOf(req);
  const member = (await db.doc(`familySubjects/${uid}`).get()).data()?.member as string | undefined;
  if (!member) throw new HttpsError('permission-denied', 'Not allowed.');
  const batch = db.batch();
  batch.set(accountRef(member), {
    stage: 'changes_requested', subjectConfirmed: false, rejectionReason: 'The person withdrew their agreement.',
  }, { merge: true });
  batch.set(db.doc(`profiles/${member}`), { live: false }, { merge: true });
  batch.set(accountRef(member).collection('consents').doc('subject_confirmed'), { revokedAt: FieldValue.serverTimestamp() }, { merge: true });
  batch.delete(db.doc(`familySubjects/${uid}`));
  batch.set(accountRef(uid), { subjectOf: FieldValue.delete() }, { merge: true });
  notify(batch, member, 'review', 'Your profile was taken down', 'The person withdrew their agreement.', '/review/status');
  await batch.commit();
  const user = await getAuth().getUser(member);
  await getAuth().setCustomUserClaims(member, { ...(user.customClaims ?? {}), approved: false });
  return { ok: true };
});
