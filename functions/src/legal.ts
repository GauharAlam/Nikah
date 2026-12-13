// Legal records, for the owner alone: a frozen copy of a conversation, kept as
// proof for a legal case or a police request. Making one needs a reason and a
// case reference, every look is in the audit log, and each copy carries a
// fingerprint so anyone can check it was not changed afterwards.
//
// The copy is a JSON file under legal/ in Storage, which only the server can
// read, with its details in `legalRecords`. Neither goes with an account
// deletion. A legal hold on a member makes their deletion copy every
// conversation first.
import { getAuth } from 'firebase-admin/auth';
import { DocumentReference, FieldValue, Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { createHash } from 'node:crypto';
import { accountRef, audit, db, idArg, ownerUid, stringArg } from './shared';

const MAX_MESSAGES = 20000;

const millis = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : null);

/** Timestamps become milliseconds, so the copy is plain JSON. */
function plain(v: unknown): unknown {
  return JSON.parse(JSON.stringify(v ?? null, (_, x) => {
    if (x && typeof x === 'object' && typeof x._seconds === 'number') return x._seconds * 1000 + Math.floor((x._nanoseconds ?? 0) / 1e6);
    return x;
  }));
}

/** JSON with keys in order, so the same content always gives the same fingerprint. */
export function canonical(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonical).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v).sort().map((k) => `${JSON.stringify(k)}:${canonical((v as Record<string, unknown>)[k])}`).join(',')}}`;
  }
  return JSON.stringify(v ?? null);
}

export const fingerprintOf = (content: unknown): string => createHash('sha256').update(canonical(content)).digest('hex');

async function identity(uid: string) {
  const [u, p, d] = await Promise.all([
    getAuth().getUser(uid).catch(() => null), db.doc(`profiles/${uid}`).get(), db.doc(`drafts/${uid}`).get(),
  ]);
  return {
    uid, name: p.data()?.name ?? d.data()?.fullName ?? null,
    email: u?.email ?? null, phone: u?.phoneNumber ?? null, accountPhone: (await accountRef(uid).get()).data()?.phone ?? null,
  };
}

/** Copies one conversation, with both members and every message, and records who did it and why. */
export async function recordChat(chat: DocumentReference, by: string, reason: string, caseRef: string): Promise<{ id: string; fingerprint: string; messages: number }> {
  const snap = await chat.get();
  if (!snap.exists) throw new HttpsError('not-found', 'No such conversation.');
  const m = snap.data()!;
  const users: string[] = m.users ?? [];
  const messages = await chat.collection('messages').orderBy('sentAt').limit(MAX_MESSAGES).get();
  const content = {
    chat: {
      id: snap.id, status: m.status ?? null, createdAt: millis(m.createdAt), openedAt: millis(m.openedAt),
      closedAt: millis(m.closedAt), closedReason: m.closedReason ?? null, endedBy: m.endedBy ?? null,
    },
    members: await Promise.all(users.map(identity)),
    messages: messages.docs.map((d) => ({ id: d.id, ...(plain(d.data()) as Record<string, unknown>) })),
  };
  const fingerprint = fingerprintOf(content);
  const ref = db.collection('legalRecords').doc();
  const path = `legal/${ref.id}.json`;
  // Stored in the same canonical form, so `sha256sum` of the file is the fingerprint.
  await getStorage().bucket().file(path).save(canonical(content), { contentType: 'application/json', resumable: false });
  const batch = db.batch();
  batch.set(ref, {
    kind: 'chat', chatId: snap.id, users, names: content.members.map((x) => x.name), messages: messages.size,
    reason, caseRef, by, at: FieldValue.serverTimestamp(), path, fingerprint,
  });
  audit(batch, by, 'legal_record_made', snap.id, `${caseRef}: ${reason}`.slice(0, 300));
  await batch.commit();
  return { id: ref.id, fingerprint, messages: messages.size };
}

// A legal hold has its own collection, which no member can read. Their own
// account is open to them, and being told of a police case could warn them.
const holdRef = (uid: string) => db.doc(`legalHolds/${uid}`);

/** The legal hold on [uid], if any. Holds made before December 2026 may still be on the account. */
export async function legalHoldOf(uid: string): Promise<{ caseRef?: string; reason?: string; at?: unknown } | undefined> {
  const [hold, account] = await Promise.all([holdRef(uid).get(), accountRef(uid).get()]);
  return hold.data() ?? account.data()?.legalHold;
}

/** Moves holds still kept on the account to where members cannot read them. Safe to run again. */
export async function moveOldLegalHolds(): Promise<number> {
  const old = await db.collection('accounts').where('legalHold.at', '>', Timestamp.fromMillis(0)).limit(200).get();
  for (const a of old.docs) {
    const batch = db.batch();
    batch.set(holdRef(a.id), a.data().legalHold);
    batch.update(a.ref, { legalHold: FieldValue.delete() });
    await batch.commit();
  }
  return old.size;
}

/** Members whose conversations must be copied before anything erases them. */
export async function heldAmong(uids: string[]): Promise<Map<string, string>> {
  const holds = await Promise.all([...new Set(uids)].map(async (u) => [u, await legalHoldOf(u)] as const));
  return new Map(holds.flatMap(([u, h]) => (h ? [[u, String(h.caseRef ?? '')] as const] : [])));
}

const caseArgs = (data: Record<string, unknown> | undefined) => ({
  reason: stringArg(typeof data?.reason === 'string' ? data.reason.trim() : data?.reason, 'reason', 500),
  caseRef: stringArg(typeof data?.caseRef === 'string' ? data.caseRef.trim() : data?.caseRef, 'case reference', 120),
});

/** Every conversation a member has had, open or closed. Names only, never a message. */
export const adminLegalChats = onCall(async (req) => {
  ownerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const matches = await db.collection('matches').where('users', 'array-contains', uid).get();
  const chats = await Promise.all(matches.docs.map(async (m) => {
    const other = (m.data().users as string[]).find((u) => u !== uid) ?? '';
    const [p, count] = await Promise.all([db.doc(`profiles/${other}`).get(), m.ref.collection('messages').count().get()]);
    return {
      id: m.id, other, otherName: p.data()?.name ?? null, status: m.data().status ?? null, messages: count.data().count,
      createdAt: millis(m.data().createdAt), lastMessageAt: millis(m.data().lastMessageAt),
    };
  }));
  const hold = await legalHoldOf(uid);
  return {
    chats: chats.sort((a, b) => (b.lastMessageAt ?? b.createdAt ?? 0) - (a.lastMessageAt ?? a.createdAt ?? 0)),
    hold: hold ? { caseRef: hold.caseRef, reason: hold.reason, at: millis(hold.at) } : null,
  };
});

export const adminLegalRecordChat = onCall({ timeoutSeconds: 300 }, async (req) => {
  const owner = ownerUid(req);
  const chatId = idArg(req.data?.chatId, 'chatId');
  const { reason, caseRef } = caseArgs(req.data);
  return recordChat(db.doc(`matches/${chatId}`), owner, reason, caseRef);
});

export const adminLegalRecords = onCall(async (req) => {
  ownerUid(req);
  const snap = await db.collection('legalRecords').orderBy('at', 'desc').limit(200).get();
  return {
    records: snap.docs.map((d) => ({
      id: d.id, kind: d.data().kind, chatId: d.data().chatId, users: d.data().users, names: d.data().names,
      messages: d.data().messages, reason: d.data().reason, caseRef: d.data().caseRef, by: d.data().by,
      at: millis(d.data().at), fingerprint: d.data().fingerprint,
    })),
  };
});

/** Opens a record and checks its fingerprint again. The look is audited. */
export const adminLegalRecord = onCall(async (req) => {
  const owner = ownerUid(req);
  const id = idArg(req.data?.id, 'id');
  const ref = db.doc(`legalRecords/${id}`);
  const meta = (await ref.get()).data();
  if (!meta) throw new HttpsError('not-found', 'No such record.');
  const [raw] = await getStorage().bucket().file(meta.path).download();
  const content = JSON.parse(raw.toString('utf8'));
  const batch = db.batch();
  audit(batch, owner, 'legal_record_viewed', id, meta.caseRef);
  await batch.commit();
  return {
    id, caseRef: meta.caseRef, reason: meta.reason, by: meta.by, at: millis(meta.at), fingerprint: meta.fingerprint,
    intact: fingerprintOf(content) === meta.fingerprint, content,
  };
});

/** When the case is over, the copy goes. The audit entry stays. */
export const adminLegalRecordDelete = onCall(async (req) => {
  const owner = ownerUid(req);
  const id = idArg(req.data?.id, 'id');
  const reason = stringArg(req.data?.reason, 'reason', 300);
  const ref = db.doc(`legalRecords/${id}`);
  const meta = (await ref.get()).data();
  if (!meta) throw new HttpsError('not-found', 'No such record.');
  await getStorage().bucket().file(meta.path).delete({ ignoreNotFound: true });
  const batch = db.batch();
  batch.delete(ref);
  audit(batch, owner, 'legal_record_deleted', id, `${meta.caseRef}: ${reason}`.slice(0, 300));
  await batch.commit();
  return { ok: true };
});

/** While on, deleting this member, or anyone who chatted with them, copies those conversations first. */
export const adminLegalHold = onCall(async (req) => {
  const owner = ownerUid(req);
  const uid = idArg(req.data?.uid, 'uid');
  const on = req.data?.on === true;
  const { reason, caseRef } = on ? caseArgs(req.data) : { reason: stringArg(req.data?.reason, 'reason', 500), caseRef: '' };
  const ref = accountRef(uid);
  const account = await ref.get();
  if (!account.exists) throw new HttpsError('not-found', 'No such member.');
  const was = await legalHoldOf(uid);
  if (!on && !was) throw new HttpsError('failed-precondition', 'There is no legal hold on this member.');
  const batch = db.batch();
  if (on) batch.set(holdRef(uid), { caseRef, reason, by: owner, at: FieldValue.serverTimestamp() });
  else batch.delete(holdRef(uid));
  if (account.data()?.legalHold) batch.update(ref, { legalHold: FieldValue.delete() });
  audit(batch, owner, on ? 'legal_hold_on' : 'legal_hold_off', uid, on ? `${caseRef}: ${reason}`.slice(0, 300) : `${was?.caseRef}: ${reason}`.slice(0, 300));
  await batch.commit();
  return { ok: true };
});
