// The members funnel on the dashboard: how many reach each step.
import type { Funnel } from './api';

export interface FunnelRow { key: string; label: string; members: number; ofFirst: number; ofPrevious: number | null }

/** Each step as a share of the first, and of the one before. Shares are whole percents. */
export function funnelRows(f: Funnel): FunnelRow[] {
  const first = f.steps[0]?.members ?? 0;
  return f.steps.map((s, i) => {
    const prev = i === 0 ? null : f.steps[i - 1].members;
    return {
      ...s,
      ofFirst: first > 0 ? Math.round((100 * s.members) / first) : 0,
      ofPrevious: prev === null ? null : prev > 0 ? Math.round((100 * s.members) / prev) : 0,
    };
  });
}

/** Out of every 100 proposals, how many got a yes. */
export const acceptRate = (f: Funnel): number =>
  f.proposals.sent > 0 ? Math.round((100 * f.proposals.accepted) / f.proposals.sent) : 0;
