import { describe, expect, it } from 'vitest';
import { grants } from './pages/Catalog';
import { audienceText } from './pages/Announcements';

describe('catalog and announcements in words', () => {
  it('says what a product gives', () => {
    expect(grants({ kind: 'credits', credits: 1 })).toBe('1 contact credit');
    expect(grants({ kind: 'pending_limit_boost', amount: 10, days: 30 })).toBe('10 more waiting proposals for 30 days');
    expect(grants({ kind: 'subscription' })).toMatch(/Premium/);
  });
  it('says who an announcement goes to', () => {
    expect(audienceText({})).toBe('Everyone');
    expect(audienceText({ gender: 'female', city: 'Lucknow', premium: true })).toBe('Women in Lucknow, Premium only');
  });
});
