// Doing one thing to many members at once, from the Members page.
import type { BulkAction, BulkResult } from './api';

export const BULK_MAX = 100;

export const BULK_LABEL: Record<BulkAction, string> = {
  hold: 'Hold profiles', suspend: 'Suspend', unsuspend: 'Lift suspension', delete: 'Delete for good', grant: 'Give credits or premium',
};

/** What must be typed to delete [n] accounts at once. The server checks the same words. */
export const deleteWord = (n: number): string => `DELETE ${n}`;

/** One line about how it went, and the failures by reason. */
export function bulkSummary(results: BulkResult[]): { line: string; failures: { error: string; count: number }[] } {
  const done = results.filter((r) => r.ok).length;
  const failed = results.length - done;
  const byError = new Map<string, number>();
  for (const r of results) if (!r.ok) byError.set(r.error ?? 'Something went wrong.', (byError.get(r.error ?? 'Something went wrong.') ?? 0) + 1);
  return {
    line: failed === 0 ? `All ${done} done.` : `${done} done, ${failed} not done.`,
    failures: [...byError].map(([error, count]) => ({ error, count })).sort((a, b) => b.count - a.count),
  };
}

/** Adds or removes ids, never past the most one request may carry. */
export function toggleAll(selected: Set<string>, ids: string[], on: boolean): Set<string> {
  const next = new Set(selected);
  for (const id of ids) {
    if (!on) next.delete(id);
    else if (next.size < BULK_MAX) next.add(id);
  }
  return next;
}
