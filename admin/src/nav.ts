// Every page: its menu entry, its icon, and the area of work that gives it its colour.
import type { Stats } from './api';

/** The colour of a page's icon. Set in styles.css under [data-area]. */
export type Area = 'review' | 'safety' | 'people' | 'business' | 'system';
export interface PageInfo {
  path: string; label: string; icon: string; area: Area;
  /** Who sees it in the menu. The server checks every call again. */
  who?: 'admin' | 'owner' | 'scholar';
  /** What waits there, for the number beside it. */
  count?: (s: Stats) => number | undefined;
}

export const HOME: PageInfo = { path: '/', label: 'Dashboard', icon: 'dashboard', area: 'review' };
export const GROUPS: { title: string; pages: PageInfo[] }[] = [
  {
    title: 'Review',
    pages: [
      { path: '/review', label: 'Profile reviews', icon: 'review', area: 'review', count: (s) => s.queue },
      { path: '/documents', label: 'Documents', icon: 'documents', area: 'review', count: (s) => s.documents },
      { path: '/questions', label: 'Community questions', icon: 'questions', area: 'review', count: (s) => s.qa },
      { path: '/support', label: 'Chat with members', icon: 'chat', area: 'review', who: 'admin', count: (s) => s.support },
      { path: '/desk', label: 'Questions for you', icon: 'desk', area: 'review', who: 'scholar' },
    ],
  },
  {
    title: 'Safety',
    pages: [
      { path: '/reports', label: 'Reports', icon: 'reports', area: 'safety', count: (s) => s.reports },
      { path: '/risk', label: 'Fraud & risk', icon: 'risk', area: 'safety' },
      { path: '/bans', label: 'Bans', icon: 'bans', area: 'safety', who: 'admin' },
    ],
  },
  {
    title: 'People',
    pages: [
      { path: '/members', label: 'Members', icon: 'members', area: 'people' },
      { path: '/team', label: 'Team', icon: 'team', area: 'people', who: 'admin' },
      { path: '/agents', label: 'Agents', icon: 'agents', area: 'people', who: 'admin' },
      { path: '/scholars', label: 'Scholars & experts', icon: 'scholars', area: 'people', who: 'owner' },
    ],
  },
  {
    title: 'Business',
    pages: [
      { path: '/payments', label: 'Payments', icon: 'payments', area: 'business', who: 'admin' },
      { path: '/catalog', label: 'Products & universities', icon: 'catalog', area: 'business', who: 'admin' },
      { path: '/announcements', label: 'Announcements', icon: 'announcements', area: 'business', who: 'admin' },
    ],
  },
  {
    title: 'System',
    pages: [
      { path: '/settings', label: 'Settings', icon: 'settings', area: 'system', who: 'admin' },
      { path: '/audit', label: 'Audit log', icon: 'audit', area: 'system', who: 'admin' },
      { path: '/legal', label: 'Legal records', icon: 'legal', area: 'system', who: 'owner' },
    ],
  },
];

/** The page an address belongs to: /members/abc is still Members. */
export function pageAt(path: string): PageInfo {
  return GROUPS.flatMap((g) => g.pages).find((p) => path === p.path || path.startsWith(`${p.path}/`)) ?? HOME;
}

/** The menu for one person. Groups with nothing to show are left out. */
export function menuFor(who: { role: 'admin' | 'reviewer'; owner: boolean; scholar: boolean }) {
  const may = (p: PageInfo) => !p.who || (p.who === 'admin' ? who.role === 'admin' : p.who === 'owner' ? who.owner : who.scholar);
  return GROUPS.map((g) => ({ ...g, pages: g.pages.filter(may) })).filter((g) => g.pages.length > 0);
}
