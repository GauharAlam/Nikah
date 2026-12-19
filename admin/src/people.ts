// How people are named and labelled on the site.
import type { Role } from './api';

/** A first name to greet: from their account, or the letters before the @. */
export function firstName(name: string | null | undefined, email: string | null | undefined): string {
  const given = name?.trim().split(/\s+/)[0];
  if (given) return given;
  const word = (email ?? '').split('@')[0].split(/[._\-+\d]/).find((w) => w.length > 1) ?? '';
  return word ? word[0].toUpperCase() + word.slice(1) : 'friend';
}

/** The letter in a round avatar. */
export const initial = (text: string | null | undefined): string => (text?.trim().charAt(0) || '?').toUpperCase();

export type StaffTitle = 'Owner' | 'Admin' | 'Reviewer' | 'Scholar';
export const staffTitle = (role: Exclude<Role, 'none'>, owner: boolean): StaffTitle =>
  (owner ? 'Owner' : role === 'admin' ? 'Admin' : 'Reviewer');

/** What each role may do, as shown on the Team page. The server decides; see docs/ADMIN_GUIDE.md. */
export const ROLES: { title: StaffTitle; icon: string; can: string }[] = [
  { title: 'Reviewer', icon: 'review', can: 'Checks profiles, documents, reports and new questions. Can hide a profile.' },
  { title: 'Admin', icon: 'team', can: 'All that, plus suspend, delete, credits, bans, payments, team, announcements and settings.' },
  { title: 'Owner', icon: 'key', can: 'All that, plus scholars and legal records. Set in ADMIN_EMAILS, not here.' },
  { title: 'Scholar', icon: 'scholars', can: 'Only the questions of their madhab. Sees no member. Added on the Scholars page.' },
];
