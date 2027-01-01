import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { rankOf, seenOf, toPublicCard, withPhotos } from './cards';
import {
  accountRef, activeUid, approvedUid, blockedAmong, blockedEitherWay, db, idArg, isPremium, limits, logEvent, mustStand, notify, rateLimit, uidOf,
} from './shared';

/** Profiles read per window, and windows read per call when one has nobody to show. */
const WINDOW = 60;
const WINDOWS_PER_CALL = 3;

/** What decides who may appear on Today for one member, read once per call. */
interface Deck {
  uid: string;
  me: FirebaseFirestore.DocumentData;
  now: Date;
  staleDays: number;
  relaxed: boolean;
  blocked: Set<string>;
  proposed: Set<string>;
  matched: Set<string>;
  hiddenUntil: Map<string, number>;
  mine: { prefs: R.PartnerPrefs; seen: ReturnType<typeof seenOf> };
}

async function deckOf(uid: string, me: FirebaseFirestore.DocumentData, now: Date, lim: R.Limits): Promise<Deck> {
  const [blocksOut, blocksIn, hidden, sent, received, matches] = await Promise.all([
    accountRef(uid).collection('blocks').get(),
    db.collectionGroup('blocks').where('target', '==', uid).get(),
    accountRef(uid).collection('hidden').get(),
    db.collection('proposals').where('from', '==', uid).select('to', 'status').limit(2000).get(),
    db.collection('proposals').where('to', '==', uid).select('from', 'status').limit(2000).get(),
    db.collection('matches').where('users', 'array-contains', uid).select('users').limit(2000).get(),
  ]);
  // A withdrawn proposal puts both people back in each other's deck.
  const live = (d: FirebaseFirestore.QueryDocumentSnapshot) => R.proposalHidesFromDiscovery(d.data().status);
  return {
    uid, me, now, staleDays: lim.staleDays, relaxed: lim.relaxedMatching,
    blocked: new Set([...blocksOut.docs.map((d) => d.id), ...blocksIn.docs.map((d) => d.ref.parent.parent!.id)]),
    proposed: new Set([
      ...sent.docs.filter(live).map((d) => d.data().to), ...received.docs.filter(live).map((d) => d.data().from),
    ]),
    matched: new Set(matches.docs.flatMap((d) => d.data().users as string[])),
    hiddenUntil: new Map(hidden.docs.map((d) => [d.id, (d.data().until as Timestamp).toMillis()])),
    mine: { prefs: R.parsePartnerPrefs(me).prefs, seen: seenOf(me, now) },
  };
}

/** One live profile of the other gender, every page of the newest-approved order. */
function profileWindow(gender: string, at: number, size: number) {
  return db.collection('profiles')
    .where('gender', '==', gender === 'male' ? 'female' : 'male')
    .where('live', '==', true).orderBy('approvedAt', 'desc')
    .startAfter(Timestamp.fromMillis(at)).limit(size).get();
}

/**
 * How a profile stands on Today: 'fit', 'near' (outside the viewer's
 * preferences), or null when it is not shown at all, by `deckStanding`. Today
 * and the count on the Filters page both use this, so their numbers always agree.
 */
function deckFit(
  doc: FirebaseFirestore.QueryDocumentSnapshot, deck: Deck, filters: R.Filters,
  where: { nearby: boolean; myCity: string },
): { fit: 'fit' | 'near'; penalty: number; card: ReturnType<typeof toPublicCard> } | null {
  const d = doc.data();
  if (doc.id === deck.uid) return null;
  const visible = R.visibleInDiscovery({
    blocked: deck.blocked.has(doc.id), hasProposal: deck.proposed.has(doc.id), matched: deck.matched.has(doc.id),
    hiddenUntil: deck.hiddenUntil.get(doc.id),
    lastActiveAt: (d.lastActiveAt as Timestamp | undefined)?.toMillis(), staleDays: deck.staleDays,
  }, deck.now.getTime());
  if (!visible) return null;
  if (where.nearby && (d.nearbyOptIn !== true || R.cityOf(d.location) !== where.myCity)) return null;
  const theirs = { prefs: R.parsePartnerPrefs(d).prefs, seen: seenOf(d, deck.now) };
  const standing = R.deckStanding(deck.mine, theirs, deck.relaxed);
  if (standing === null) return null;
  const card = toPublicCard(doc.id, d, deck.now, false, deck.me);
  if (!R.matchesFilters(card as unknown as R.Card, filters)) return null;
  return { ...standing, card };
}

export const fetchIntroductions = onCall(async (req) => {
  const uid = approvedUid(req);
  const now = new Date();
  const me = (await db.doc(`profiles/${uid}`).get()).data();
  if (!me) throw new HttpsError('failed-precondition', 'Your profile is not live.');
  const premium = await isPremium(uid);
  const filters = R.allowedFilters((req.data?.filters ?? {}) as R.Filters, premium);
  const lim = await limits();
  const viewKey = R.windowKey(lim.freeProfileWindow, now);
  const pageSize = R.pageSize(req.data?.limit);
  if (pageSize === null) throw new HttpsError('invalid-argument', 'Page size is invalid.');
  const nearby = req.data?.mode === 'nearby';
  if (nearby && !lim.featureNearby) throw new HttpsError('failed-precondition', 'Nearby is switched off for now.');
  if (nearby && me.nearbyOptIn !== true) {
    throw new HttpsError('failed-precondition', 'Turn on nearby discovery in settings first.');
  }
  const myCity = R.cityOf(me.location);

  const [deck, viewedSnap, accSnap] = await Promise.all([
    deckOf(uid, me, now, lim),
    // Only free members have views to count, so for Premium this long list is not read.
    premium ? null : accountRef(uid).collection('viewed').get(),
    accountRef(uid).get(),
  ]);
  const { blocked, proposed, matched } = deck;
  mustStand(accSnap.data());
  const viewed = new Set(viewedSnap?.docs.map((d) => d.id));
  // The free limit plus any views bought in this window.
  let viewLimit = R.profileViewAllowance(lim, accSnap.data() ?? {}, viewKey);
  let remaining = premium ? Number.POSITIVE_INFINITY : R.viewsLeft(
    viewLimit, R.countFor(accSnap.data()?.viewKey, accSnap.data()?.viewCount, viewKey),
  );

  const cursor = R.parseCursor(req.data?.cursor, now.getTime());
  if (cursor === null) throw new HttpsError('invalid-argument', 'Cursor is invalid.');

  // Reads one bounded window at a time, newest approval first, so one member
  // can never page the whole collection. Within a window the best matches come
  // first, and the cursor remembers how many of them were already served.
  // Once those who fit run out, it goes round again for the near-fits,
  // labelled as outside the member's preferences.
  const out: { id: string; photos?: string[] }[] = [];
  const fresh: string[] = [];
  let at = cursor.at;
  let skip = cursor.skip;
  let loose = cursor.loose === true;
  let next: R.DeckCursor | null = null;
  for (let w = 0; w < WINDOWS_PER_CALL + (loose ? 0 : 1) && out.length === 0; w++) {
    const scanned = await profileWindow(me.gender, at, WINDOW);
    const ranked: { rank: number; approvedAt: number; city: string; card: { id: string; photos?: string[] } }[] = [];
    const consider = (doc: FirebaseFirestore.QueryDocumentSnapshot) => {
      const d = doc.data();
      const found = deckFit(doc, deck, filters, { nearby, myCity });
      // The first round shows who the member asked for; the loose round, after it, only near-fits.
      if (found === null || found.fit !== (loose ? 'near' : 'fit')) return;
      const card = { ...found.card, ...(loose ? { nearFit: true } : {}) };
      const approvedAt = (d.approvedAt as Timestamp).toMillis();
      ranked.push({
        rank: rankOf(card.matchPercent ?? 0, d, now, deck.mine.prefs) - (loose ? 10 : 0) - found.penalty,
        approvedAt, city: R.cityOf(d.location), card: card as { id: string; photos?: string[] },
      });
    };
    for (const doc of scanned.docs) {
      // One profile that cannot be read is left out. It never takes the whole list down.
      try {
        consider(doc);
      } catch (e) {
        console.error('profile skipped', doc.id, e);
      }
    }
    // A fixed order, so the same window always pages the same way; and never
    // three in a row from the same town.
    ranked.sort((a, b) => b.rank - a.rank || b.approvedAt - a.approvedAt || (a.card.id < b.card.id ? -1 : 1));
    const order = R.diversify(ranked, (r) => r.city);
    ranked.splice(0, ranked.length, ...order);
    let used = skip;
    while (used < ranked.length && out.length < pageSize) {
      const { card } = ranked[used++];
      // A profile counts once. Ones already seen stay free to see again.
      if (!premium && !viewed.has(card.id)) {
        if (remaining <= 0) continue;
        remaining--;
        fresh.push(card.id);
      }
      out.push(card);
    }
    if (used < ranked.length) {
      next = { at, skip: used, ...(loose ? { loose } : {}) };
      break;
    }
    if (scanned.size < WINDOW) {
      // The end. Near-fits follow the strict deck, but not in Nearby.
      if (loose || nearby) {
        next = null;
        break;
      }
      loose = true;
      at = now.getTime();
      skip = 0;
      next = { at, skip: 0, loose };
      continue;
    }
    at = (scanned.docs[scanned.size - 1].data().approvedAt as Timestamp).toMillis();
    skip = 0;
    next = { at, skip: 0, ...(loose ? { loose } : {}) };
  }

  // Re-checked in a transaction, so parallel calls cannot pass the limit.
  let granted = new Set(fresh);
  let left: number | null = null;
  if (!premium) {
    left = await db.runTransaction(async (tx) => {
      const acc = (await tx.get(accountRef(uid))).data() ?? {};
      const used = R.countFor(acc.viewKey, acc.viewCount, viewKey);
      viewLimit = R.profileViewAllowance(lim, acc, viewKey);
      const allowed = fresh.slice(0, R.viewsLeft(viewLimit, used));
      granted = new Set(allowed);
      if (allowed.length > 0) {
        tx.set(accountRef(uid), { viewKey, viewCount: used + allowed.length }, { merge: true });
        allowed.forEach((id) => tx.set(accountRef(uid).collection('viewed').doc(id), { target: id, at: Timestamp.now() }));
      }
      return R.viewsLeft(viewLimit, used + allowed.length);
    });
  }
  // The profile of the day leads the first page for a day, while it can still be seen.
  const potd = accSnap.data()?.profileOfDay as { id: string; at: Timestamp } | undefined;
  if (!req.data?.cursor && !nearby && lim.featureProfileOfDay && potd && now.getTime() - potd.at.toMillis() < 86400000
    && !blocked.has(potd.id) && !proposed.has(potd.id) && !matched.has(potd.id)) {
    const p = (await db.doc(`profiles/${potd.id}`).get()).data();
    if (p && p.live === true && R.gendersCompatible(me.gender, p.gender)) {
      const at = out.findIndex((c) => c.id === potd.id);
      if (at >= 0) out.splice(at, 1);
      out.unshift({ ...toPublicCard(potd.id, p, now, false, me), profileOfDay: true } as { id: string; photos?: string[] });
      viewed.add(potd.id);
    }
  }
  const shown = out.filter((p) => viewed.has(p.id) || premium || granted.has(p.id));
  if (shown.length > 0) {
    await logEvent(null, uid, 'deck_shown', undefined, {
      ids: shown.map((p) => p.id), nearFit: shown.filter((p) => (p as { nearFit?: boolean }).nearFit).map((p) => p.id),
      ...(nearby ? { nearby } : {}), ...(Object.keys(filters).length > 0 ? { filtered: true } : {}),
    });
  }
  return {
    profiles: await Promise.all(shown.map((p) => withPhotos(p, true))),
    cursor: left === 0 || next === null ? null : R.formatCursor(next),
    freeLeft: left, freeLimit: viewLimit, limitReached: left === 0,
  };
});

/** Profiles the Filters page counts through at most, newest approval first. */
const COUNT_WINDOWS = 10;

/**
 * For the Filters page: how many people Today would show with these filters,
 * by the same rules as Today. Shows nothing and spends no views.
 */
export const countIntroductions = onCall(async (req) => {
  const uid = approvedUid(req);
  const now = new Date();
  const me = (await db.doc(`profiles/${uid}`).get()).data();
  if (!me) throw new HttpsError('failed-precondition', 'Your profile is not live.');
  await rateLimit(uid, 'count_introductions', 300, 3600000);
  const [premium, lim] = await Promise.all([isPremium(uid), limits()]);
  const filters = R.allowedFilters((req.data?.filters ?? {}) as R.Filters, premium);
  const deck = await deckOf(uid, me, now, lim);
  const where = { nearby: false, myCity: R.cityOf(me.location) };
  let fit = 0;
  let near = 0;
  let at = now.getTime();
  let more = false;
  for (let w = 0; w < COUNT_WINDOWS; w++) {
    const scanned = await profileWindow(me.gender, at, WINDOW);
    for (const doc of scanned.docs) {
      try {
        const found = deckFit(doc, deck, filters, where);
        if (found?.fit === 'fit') fit++;
        else if (found?.fit === 'near') near++;
      } catch (e) {
        console.error('profile skipped', doc.id, e);
      }
    }
    if (scanned.size < WINDOW) break;
    at = (scanned.docs[scanned.size - 1].data().approvedAt as Timestamp).toMillis();
    more = w === COUNT_WINDOWS - 1;
  }
  return { count: fit, nearFit: near, more };
});

const MAX_BOOKMARKS = 200;

/** Private to the member. Saved cards are still read through getProfiles, so this reveals nothing. */
export const setBookmark = onCall(async (req) => {
  const uid = approvedUid(req);
  const target = idArg(req.data?.target, 'target');
  const ref = accountRef(uid).collection('bookmarks').doc(target);
  if (req.data?.saved !== true) {
    await ref.delete();
    await logEvent(null, uid, 'profile_unsaved', target);
    return { saved: false };
  }
  const [snap, me, blocked, existing, count] = await Promise.all([
    db.doc(`profiles/${target}`).get(), db.doc(`profiles/${uid}`).get(), blockedEitherWay(uid, target),
    ref.get(), accountRef(uid).collection('bookmarks').count().get(),
  ]);
  const d = snap.data();
  if (target === uid || !d || d.live !== true || blocked || !R.gendersCompatible(me.data()?.gender, d.gender)) {
    throw new HttpsError('not-found', 'This profile is unavailable.');
  }
  if (!existing.exists && count.data().count >= MAX_BOOKMARKS) {
    throw new HttpsError('resource-exhausted', 'Your saved list is full. Remove a profile first.');
  }
  await ref.set({ profileId: target, createdAt: FieldValue.serverTimestamp() });
  await logEvent(null, uid, 'profile_saved', target);
  return { saved: true };
});

export const getProfiles = onCall(async (req) => {
  const uid = await activeUid(req);
  const ids: unknown = req.data?.ids;
  if (!Array.isArray(ids) || ids.length > 30) throw new HttpsError('invalid-argument', 'Too many profiles.');
  const now = new Date();
  const me = (await db.doc(`profiles/${uid}`).get()).data();
  const wanted = [...new Set(ids.map((raw) => idArg(raw, 'id')))];
  const [premium, blockedIds] = await Promise.all([isPremium(uid), blockedAmong(uid, wanted)]);
  const results = await Promise.all(wanted.map(async (id) => {
    if (blockedIds.has(id)) return null;
    const [snap, match] = await Promise.all([db.doc(`profiles/${id}`).get(), db.doc(`matches/${R.pairId(uid, id)}`).get()]);
    const d = snap.data();
    const activeMatch = match.data()?.status === 'active';
    if (!d || !R.canViewProfile({
      live: d.live === true, activeMatch, blocked: false, oppositeGender: R.gendersCompatible(me?.gender, d.gender),
    })) return null;
    // Free members may open a profile they were shown or have a connection with.
    // Almost always they were shown it, so the rest is read only if they were not.
    if (!premium && !activeMatch && !(await accountRef(uid).collection('viewed').doc(id).get()).exists) {
      const links = await Promise.all([
        db.doc(`proposals/${R.proposalId(uid, id)}`).get(),
        db.doc(`proposals/${R.proposalId(id, uid)}`).get(),
        db.doc(`contactRequests/${R.proposalId(uid, id)}`).get(),
        db.doc(`contactRequests/${R.proposalId(id, uid)}`).get(),
      ]);
      if (!links.some((l) => l.exists)) return null;
    }
    // One id is a profile being opened, so it gets every photo.
    return withPhotos(toPublicCard(id, d, now, activeMatch, me), wanted.length > 1);
  }));
  return { profiles: results.filter(Boolean) };
});

/** Marks a profile "Don't show" and spends one daily decision. */
export const hideProfile = onCall(async (req) => {
  const uid = approvedUid(req);
  const target = idArg(req.data?.target, 'target');
  const lim = await limits();
  const key = R.dayKey(new Date());
  await db.runTransaction(async (tx) => {
    const acc = (await tx.get(accountRef(uid))).data() ?? {};
    const used = R.countFor(acc.decisionDay, acc.decisionCount, key);
    if (used >= lim.decisionsPerDay) throw new HttpsError('resource-exhausted', 'Daily decision limit reached.');
    tx.set(accountRef(uid), { decisionDay: key, decisionCount: used + 1 }, { merge: true });
    tx.set(accountRef(uid).collection('hidden').doc(target), {
      target, until: Timestamp.fromMillis(Date.now() + lim.hideDays * 86400000),
    });
    logEvent(tx, uid, 'profile_passed', target);
  });
  return { ok: true };
});

// ─── Profile visitors ───────────────────────────────────────────────────────
// A visit is opening someone's full profile. It is kept under the visited
// member's account, which no client can read: only listVisitors serves it, and
// only a Premium member gets to see who.

/** Records that the caller opened [target]'s full profile. Never fails the caller. */
export const recordVisit = onCall(async (req) => {
  const uid = approvedUid(req);
  const target = idArg(req.data?.target, 'target');
  if (target === uid) return { recorded: false };
  const [acc, me, snap, blocked] = await Promise.all([
    accountRef(uid).get(), db.doc(`profiles/${uid}`).get(), db.doc(`profiles/${target}`).get(), blockedEitherWay(uid, target),
  ]);
  // Checked before anything is written, so nobody can fill the history with made-up visits.
  const d = snap.data();
  if (!d || d.live !== true || blocked || !R.gendersCompatible(me.data()?.gender, d.gender)) return { recorded: false };
  // In the viewer's own history even when browsing privately: only the
  // visited member's list of visitors leaves them out.
  await logEvent(null, uid, 'profile_opened', target);
  // A member browsing privately leaves no trace.
  if (acc.data()?.browsePrivately === true) return { recorded: false };
  const ref = accountRef(target).collection('visitors').doc(uid);
  const recorded = await db.runTransaction(async (tx) => {
    const [visit, theirs] = await Promise.all([tx.get(ref), tx.get(accountRef(target))]);
    const now = Date.now();
    if (!R.shouldCountVisit((visit.data()?.at as Timestamp | undefined)?.toMillis(), now)) return false;
    tx.set(ref, {
      viewer: uid, at: Timestamp.fromMillis(now), count: FieldValue.increment(1),
      firstAt: visit.data()?.firstAt ?? Timestamp.fromMillis(now),
    }, { merge: true });
    if (R.shouldNoticeVisit((theirs.data()?.visitNoticeAt as Timestamp | undefined)?.toMillis(), now)) {
      tx.set(accountRef(target), { visitNoticeAt: Timestamp.fromMillis(now) }, { merge: true });
      notify(tx, target, 'visit', 'Someone visited your profile', 'See who in Activity.', '/home/activities');
    }
    return true;
  });
  return { recorded };
});

/**
 * Who opened the caller's profile, newest first. Everyone gets the counts; a
 * Premium member also gets each visitor's card. A member browsing privately
 * sees nothing, as nobody sees their visits either.
 */
export const listVisitors = onCall(async (req) => {
  const uid = await activeUid(req);
  const since = typeof req.data?.since === 'number' ? req.data.since : 0;
  const acc = (await accountRef(uid).get()).data() ?? {};
  if (acc.browsePrivately === true) return { private: true, premium: false, week: 0, total: 0, fresh: 0, visitors: [] };
  const [premium, me, snap] = await Promise.all([
    isPremium(uid), db.doc(`profiles/${uid}`).get(),
    accountRef(uid).collection('visitors').orderBy('at', 'desc').limit(200).get(),
  ]);
  const now = new Date();
  // Visitors who left, paused, or are blocked either way are not shown.
  const blocked = await blockedAmong(uid, snap.docs.map((v) => v.id));
  const seen = snap.docs.filter((v) => !blocked.has(v.id));
  const profiles = seen.length > 0 ? await db.getAll(...seen.map((v) => db.doc(`profiles/${v.id}`))) : [];
  const rows = seen.flatMap((v, i) => {
    const d = profiles[i].data();
    if (!d || d.live !== true) return [];
    return [{ id: v.id, d, at: (v.data().at as Timestamp).toMillis(), count: (v.data().count as number | undefined) ?? 1 }];
  });
  const summary = R.visitorSummary(rows, since, now.getTime());
  const page = rows.slice(0, R.VISITOR_PAGE);
  const visitors = premium
    ? await Promise.all(page.map(async (r) => ({
      at: r.at, count: r.count, profile: await withPhotos(toPublicCard(r.id, r.d, now, false, me.data()), true),
    })))
    // Free members learn when, never who.
    : page.map((r) => ({ at: r.at, count: r.count }));
  return { private: false, premium, ...summary, visitors };
});

// ─── Explore before a profile ──────────────────────────────────────────────

/**
 * A look at MyQalb for someone signed in who has not made a profile yet: a few
 * profiles of the side they are looking for, with no photos, and nothing
 * recorded as a view or a visit. Sending, saving and photos need a profile.
 * Nobody too young to marry sees any.
 */
export const previewIntroductions = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'preview', 30, 3600000);
  const [draft, blocksOut, blocksIn, lim] = await Promise.all([
    db.doc(`drafts/${uid}`).get(),
    accountRef(uid).collection('blocks').get(),
    db.collectionGroup('blocks').where('target', '==', uid).get(),
    limits(),
  ]);
  const seeking = R.lookingFor(draft.data()?.gender);
  if (!seeking) throw new HttpsError('failed-precondition', 'Tell us who you are looking for first.');
  const young = R.lookAroundProblem(draft.data() ?? {}, lim, new Date());
  if (young) throw new HttpsError('failed-precondition', young);
  const blocked = new Set([...blocksOut.docs.map((d) => d.id), ...blocksIn.docs.map((d) => d.ref.parent.parent!.id)]);
  const now = new Date();
  const snap = await db.collection('profiles').where('gender', '==', seeking).where('live', '==', true)
    .orderBy('approvedAt', 'desc').limit(R.PREVIEW_LIMIT + blocked.size + 1).get();
  const profiles = snap.docs
    .filter((d) => d.id !== uid && !blocked.has(d.id))
    .slice(0, R.PREVIEW_LIMIT)
    .map((d) => ({ ...toPublicCard(d.id, d.data(), now, false), photos: [], photosHidden: true, preview: true }));
  return { profiles };
});
