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
  // Partner preferences are private, so they never reach another member.
  const {
    dateOfBirth, live, approvedAt, gender, lastActiveAt, held, reportCount, nearbyOptIn, paused, showOnline,
    partnerCaste, partnerCasteStrict, partnerMinAge, partnerMaxAge, partnerMaritalStatuses, partnerSects, ...rest
  } = d;
  const active = (lastActiveAt as Timestamp | undefined)?.toMillis();
  const age = R.ageOn(dateOfBirth, now);
  const score = viewer ? R.matchScore(
    { ...viewer, age: viewer.dateOfBirth ? R.ageOn(viewer.dateOfBirth, now) : undefined },
    { age, location: d.location, country: d.country, sect: d.sect, marriageReadiness: d.marriageReadiness,
      maritalStatus: d.maritalStatus, caste: d.showCaste === false ? undefined : d.caste },
  ) : undefined;
  return {
    ...R.redactCard({ ...rest, photos: d.photoPaths ?? [] }, viewerMatched), id, age, matchPercent: score,
    activeDaysAgo: active === undefined ? null : Math.floor((now.getTime() - active) / 86400000),
    activeNow: R.isLive(active, now.getTime(), showOnline),
    isNew: (approvedAt as Timestamp | undefined)?.toMillis() !== undefined &&
      now.getTime() - (approvedAt as Timestamp).toMillis() < 7 * 86400000,
  };
}

export function seenOf(d: Record<string, any>, now: Date): R.Seen {
  return {
    age: typeof d.dateOfBirth === 'number' ? R.ageOn(d.dateOfBirth, now) : 0,
    maritalStatus: d.maritalStatus, sect: d.sect, caste: R.seenCaste(d),
  };
}

