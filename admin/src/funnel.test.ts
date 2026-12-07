import { describe, expect, it } from 'vitest';
import { acceptRate, funnelRows } from './funnel';

const f = {
  days: 30, historySince: null, proposals: { sent: 40, accepted: 10 },
  steps: [
    { key: 'joined', label: 'Signed up', members: 200 },
    { key: 'submitted', label: 'Sent their profile', members: 100 },
    { key: 'live', label: 'Went live', members: 0 },
    { key: 'proposed', label: 'Sent a proposal', members: 0 },
  ],
};

describe('funnel', () => {
  it('shares of the first step and of the one before', () => {
    const rows = funnelRows(f);
    expect(rows[0]).toMatchObject({ ofFirst: 100, ofPrevious: null });
    expect(rows[1]).toMatchObject({ ofFirst: 50, ofPrevious: 50 });
    expect(rows[3]).toMatchObject({ ofFirst: 0, ofPrevious: 0 });
  });
  it('an empty funnel divides by nothing', () => {
    expect(funnelRows({ ...f, steps: [{ key: 'joined', label: 'x', members: 0 }] })[0].ofFirst).toBe(0);
    expect(acceptRate({ ...f, proposals: { sent: 0, accepted: 0 } })).toBe(0);
    expect(acceptRate(f)).toBe(25);
  });
});
