import { describe, expect, it } from 'vitest';
import { BULK_MAX, bulkSummary, deleteWord, toggleAll } from './bulk';

describe('bulk actions', () => {
  it('sums up how it went', () => {
    expect(bulkSummary([{ uid: 'a', ok: true }, { uid: 'b', ok: true }]).line).toBe('All 2 done.');
    const mixed = bulkSummary([
      { uid: 'a', ok: true }, { uid: 'b', ok: false, error: 'No profile' }, { uid: 'c', ok: false, error: 'No profile' },
      { uid: 'd', ok: false, error: 'Staff' },
    ]);
    expect(mixed.line).toBe('1 done, 3 not done.');
    expect(mixed.failures).toEqual([{ error: 'No profile', count: 2 }, { error: 'Staff', count: 1 }]);
  });

  it('selects at most one request worth', () => {
    const ids = Array.from({ length: 150 }, (_, i) => `u${i}`);
    expect(toggleAll(new Set(), ids, true).size).toBe(BULK_MAX);
    expect(toggleAll(new Set(['u1', 'u2']), ['u1'], false)).toEqual(new Set(['u2']));
  });

  it('asks for the count before deleting', () => {
    expect(deleteWord(100)).toBe('DELETE 100');
  });
});
