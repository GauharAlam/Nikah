// How one member's profile is shown to another. Shared by discovery and the
// scheduled suggestions, so both apply the same privacy rules.
import { Timestamp } from 'firebase-admin/firestore';
import * as R from './rules';
import { readUrl } from './shared';

/** Short-lived links for the photos this viewer may see. [primaryOnly] keeps lists cheap. */
export async function withPhotos<T extends { photos?: string[] }>(card: T, primaryOnly: boolean): Promise<T> {
  const paths = card.photos ?? [];
  const urls = await Promise.all((primaryOnly ? paths.slice(0, 1) : paths).map((p) => readUrl(p, R.PHOTO_URL_MINUTES).catch(() => '')));
  return { ...card, photos: urls.filter(Boolean) };
}

export function toPublicCard(
  id: string, d: Record<string, any>, now: Date, viewerMatched: boolean, viewer?: Record<string, any>,
) {
  const {
    dateOfBirth, live, approvedAt, gender, lastActiveAt, held, reportCount, nearbyOptIn, paused, showOnline,
    pendingIn, answeredIn, expiredIn, premiumUntil, ...all
  } = d;
  // Partner preferences are private, so they never reach another member.
  const rest = Object.fromEntries(Object.entries(all).filter(([k]) => !(R.PARTNER_PREF_KEYS as string[]).includes(k)));
  const active = (lastActiveAt as Timestamp | undefined)?.toMillis();
  const age = R.ageOn(dateOfBirth, now);
  const score = viewer ? R.mutualScore(scoreInputOf(viewer, now), scoreInputOf(d, now)) : undefined;
  return {
    ...R.redactCard({ ...rest, photos: d.photoPaths ?? [] }, viewerMatched), id, age, matchPercent: score,
    activeDaysAgo: active === undefined ? null : Math.floor((now.getTime() - active) / 86400000),
    activeNow: R.isLive(active, now.getTime(), showOnline),
    isNew: (approvedAt as Timestamp | undefined)?.toMillis() !== undefined &&
      now.getTime() - (approvedAt as Timestamp).toMillis() < 7 * 86400000,
    // Whether they are a Premium member now. The end date stays private.
    premium: ((premiumUntil as Timestamp | undefined)?.toMillis() ?? 0) > now.getTime(),
  };
}

/** What the match score reads from a profile. A hidden caste is left out. */
export function scoreInputOf(d: Record<string, any>, now: Date): R.ScoreInput {
  return {
    age: typeof d.dateOfBirth === 'number' ? R.ageOn(d.dateOfBirth, now) : undefined,
    location: d.location, country: d.country, sect: d.sect, caste: d.showCaste === false ? undefined : d.caste,
    marriageReadiness: d.marriageReadiness, maritalStatus: d.maritalStatus, partnerCaste: d.partnerCaste,
    prayer: d.prayer, practices: Array.isArray(d.practices) ? d.practices : undefined, children: d.children,
    education: d.education, profession: d.profession, familyValues: d.family?.values, familyType: d.family?.type,
    language: d.languages,
  };
}

/**
 * How a profile ranks in a deck, from the fit the viewer already has. A profile
 * from a state in the viewer's [prefs] comes first.
 */
export function rankOf(match: number, d: Record<string, any>, now: Date, prefs?: R.PartnerPrefs): number {
  return R.stateBonus(prefs, statesOf(d)) + R.deckRank(match, {
    approvedAt: (d.approvedAt as Timestamp | undefined)?.toMillis(),
    lastActiveAt: (d.lastActiveAt as Timestamp | undefined)?.toMillis(),
    aboutMe: d.aboutMe, photoCount: (d.photoPaths ?? []).length, verifiedDocs: d.verifiedDocs,
    pendingIn: d.pendingIn, answeredIn: d.answeredIn, expiredIn: d.expiredIn,
  }, now.getTime());
}

export function seenOf(d: Record<string, any>, now: Date): R.Seen {
  return {
    age: typeof d.dateOfBirth === 'number' ? R.ageOn(d.dateOfBirth, now) : 0,
    maritalStatus: d.maritalStatus, sect: d.sect, caste: R.seenCaste(d), states: statesOf(d),
  };
}

/** The states of a profile's permanent and current addresses, for partner preferences. */
export function statesOf(d: Record<string, any>): string[] {
  const home = typeof d.location === 'string' ? (d.location.split(',')[1] ?? '').trim() : '';
  const current = typeof d.currentState === 'string' ? d.currentState.trim() : '';
  return [...new Set([home, current].filter(Boolean))];
}

