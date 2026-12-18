import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import * as R from './rules';
import { rankOf, seenOf, toPublicCard, withPhotos } from './cards';
import {
  accountRef, activeUid, approvedUid, blockedEitherWay, db, idArg, isPremium, limits, logEvent, mustStand, notify, rateLimit, uidOf,
} from './shared';

/** Profiles read per window, and windows read per call when one has nobody to show. */
const WINDOW = 60;
const WINDOWS_PER_CALL = 3;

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

  const [blocksOut, blocksIn, hidden, sent, received, matches, viewedSnap, accSnap] = await Promise.all([
    accountRef(uid).collection('blocks').get(),
    db.collectionGroup('blocks').where('target', '==', uid).get(),
    accountRef(uid).collection('hidden').get(),
    db.collection('proposals').where('from', '==', uid).select('to', 'status').limit(2000).get(),
    db.collection('proposals').where('to', '==', uid).select('from', 'status').limit(2000).get(),
    db.collection('matches').where('users', 'array-contains', uid).select('users').limit(2000).get(),
    accountRef(uid).collection('viewed').get(),
    accountRef(uid).get(),
  ]);
  mustStand(accSnap.data());
  const viewed = new Set(viewedSnap.docs.map((d) => d.id));
  // The free limit plus any views bought in this window.
  let viewLimit = R.profileViewAllowance(lim, accSnap.data() ?? {}, viewKey);
  let remaining = premium ? Number.POSITIVE_INFINITY : R.viewsLeft(
    viewLimit, R.countFor(accSnap.data()?.viewKey, accSnap.data()?.viewCount, viewKey),
  );
  const blocked = new Set([...blocksOut.docs.map((d) => d.id), ...blocksIn.docs.map((d) => d.ref.parent.parent!.id)]);
  // A withdrawn proposal puts both people back in each other's deck.
  const live = (d: FirebaseFirestore.QueryDocumentSnapshot) => R.proposalHidesFromDiscovery(d.data().status);
  const proposed = new Set([
    ...sent.docs.filter(live).map((d) => d.data().to), ...received.docs.filter(live).map((d) => d.data().from),
  ]);
  const matched = new Set(matches.docs.flatMap((d) => d.data().users as string[]));
  const hiddenUntil = new Map(hidden.docs.map((d) => [d.id, (d.data().until as Timestamp).toMillis()]));

  const cursor = R.parseCursor(req.data?.cursor, now.getTime());
  if (cursor === null) throw new HttpsError('invalid-argument', 'Cursor is invalid.');
  const mine = { prefs: R.parsePartnerPrefs(me).prefs, seen: seenOf(me, now) };

  // Reads one bounded window at a time, newest approval first, so one member
  // can never page the whole collection. Within a window the best matches come
  // first, and the cursor remembers how many of them were already served.
  // Once the strict deck runs out, it goes round again for profiles that
  // nearly fit (age a little outside the range), labelled as such.
  const out: { id: string; photos?: string[] }[] = [];
  const fresh: string[] = [];
  let at = cursor.at;
  let skip = cursor.skip;
  let loose = cursor.loose === true;
  let next: R.DeckCursor | null = null;
  for (let w = 0; w < WINDOWS_PER_CALL + (loose ? 0 : 1) && out.length === 0; w++) {
    const scanned = await db.collection('profiles')
      .where('gender', '==', me.gender === 'male' ? 'female' : 'male')
      .where('live', '==', true).orderBy('approvedAt', 'desc')
      .startAfter(Timestamp.fromMillis(at)).limit(WINDOW).get();
    const ranked: { rank: number; approvedAt: number; city: string; card: { id: string; photos?: string[] } }[] = [];
    const consider = (doc: FirebaseFirestore.QueryDocumentSnapshot) => {
      const d = doc.data();
      if (doc.id === uid) return;
      const visible = R.visibleInDiscovery({
        blocked: blocked.has(doc.id), hasProposal: proposed.has(doc.id), matched: matched.has(doc.id),
        hiddenUntil: hiddenUntil.get(doc.id),
        lastActiveAt: (d.lastActiveAt as Timestamp | undefined)?.toMillis(), staleDays: lim.staleDays,
      }, now.getTime());
      if (!visible) return;
      if (nearby && (d.nearbyOptIn !== true || R.cityOf(d.location) !== myCity)) return;
      const theirs = { prefs: R.parsePartnerPrefs(d).prefs, seen: seenOf(d, now) };
      if (loose ? !R.nearlyCompatible(mine, theirs) : !R.mutuallyCompatible(mine, theirs)) return;
      const card = { ...toPublicCard(doc.id, d, now, false, me), ...(loose ? { nearFit: true } : {}) };
      if (!R.matchesFilters(card as unknown as R.Card, filters)) return;
      const approvedAt = (d.approvedAt as Timestamp).toMillis();
      ranked.push({
        rank: rankOf(card.matchPercent ?? 0, d, now) - (loose ? 10 : 0),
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
  const premium = await isPremium(uid);
  const results = await Promise.all(ids.map(async (raw) => {
    const id = idArg(raw, 'id');
    const [snap, blocked, match] = await Promise.all([
      db.doc(`profiles/${id}`).get(), blockedEitherWay(uid, id), db.doc(`matches/${R.pairId(uid, id)}`).get(),
    ]);
    const d = snap.data();
    const activeMatch = match.data()?.status === 'active';
    if (!d || !R.canViewProfile({
      live: d.live === true, activeMatch, blocked, oppositeGender: R.gendersCompatible(me?.gender, d.gender),
    })) return null;
    if (!premium && !activeMatch) {
      // Free members may open a profile they were shown or have a connection with.
      const links = await Promise.all([
        accountRef(uid).collection('viewed').doc(id).get(),
        db.doc(`proposals/${R.proposalId(uid, id)}`).get(),
        db.doc(`proposals/${R.proposalId(id, uid)}`).get(),
        db.doc(`contactRequests/${R.proposalId(uid, id)}`).get(),
        db.doc(`contactRequests/${R.proposalId(id, uid)}`).get(),
      ]);
      if (!links.some((l) => l.exists)) return null;
    }
    // One id is a profile being opened, so it gets every photo.
    return withPhotos(toPublicCard(id, d, now, activeMatch, me), ids.length > 1);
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
  // In the viewer's own history even when browsing privately: only the
  // visited member's list of visitors leaves them out.
  await logEvent(null, uid, 'profile_opened', target);
  const [acc, me, snap, blocked] = await Promise.all([
    accountRef(uid).get(), db.doc(`profiles/${uid}`).get(), db.doc(`profiles/${target}`).get(), blockedEitherWay(uid, target),
  ]);
  // A member browsing privately leaves no trace.
  if (acc.data()?.browsePrivately === true) return { recorded: false };
  const d = snap.data();
  if (!d || d.live !== true || blocked || !R.gendersCompatible(me.data()?.gender, d.gender)) return { recorded: false };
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
  const rows = (await Promise.all(snap.docs.map(async (v) => {
    const [p, blocked] = await Promise.all([db.doc(`profiles/${v.id}`).get(), blockedEitherWay(uid, v.id)]);
    const d = p.data();
    if (!d || d.live !== true || blocked) return null;
    return { id: v.id, d, at: (v.data().at as Timestamp).toMillis(), count: (v.data().count as number | undefined) ?? 1 };
  }))).filter((r): r is NonNullable<typeof r> => r !== null);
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
 * A look at Nikah for someone signed in who has not made a profile yet: a few
 * profiles of the side they are looking for, with no photos, and nothing
 * recorded as a view or a visit. Sending, saving and photos need a profile.
 */
export const previewIntroductions = onCall(async (req) => {
  const uid = uidOf(req);
  await rateLimit(uid, 'preview', 30, 3600000);
  const [draft, blocksOut, blocksIn] = await Promise.all([
    db.doc(`drafts/${uid}`).get(),
    accountRef(uid).collection('blocks').get(),
    db.collectionGroup('blocks').where('target', '==', uid).get(),
  ]);
  const seeking = R.lookingFor(draft.data()?.gender);
  if (!seeking) throw new HttpsError('failed-precondition', 'Tell us who you are looking for first.');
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
