import { describe, expect, it } from 'vitest';
import { authText, passwordProblem } from './authText';
import { GROUPS, HOME, menuFor, pageAt } from './nav';
import { firstName, initial, staffTitle } from './people';
import { nextTheme, readChoice, resolveTheme } from './theme';
import { dots, narrowest, riverPart, softLine, stars, ticks, weeks, weekText } from './trend';

describe('menu', () => {
  const labels = (w: Parameters<typeof menuFor>[0]) => menuFor(w).flatMap((g) => g.pages.map((p) => p.label));
  it('shows each role only its own pages', () => {
    const reviewer = labels({ role: 'reviewer', owner: false, scholar: false });
    expect(reviewer).toEqual(['Profile reviews', 'Documents', 'Community questions', 'Reports', 'Fraud & risk', 'Members']);
    const admin = labels({ role: 'admin', owner: false, scholar: false });
    expect(admin).toContain('Settings');
    expect(admin).toContain('Chat with members');
    expect(admin).not.toContain('Legal records');
    expect(labels({ role: 'admin', owner: true, scholar: false })).toEqual(expect.arrayContaining(['Legal records', 'Scholars & experts']));
    expect(labels({ role: 'reviewer', owner: false, scholar: true })).toContain('Questions for you');
  });
  it('gives every page its own icon', () => {
    const icons = [HOME, ...GROUPS.flatMap((g) => g.pages)].map((p) => p.icon);
    expect(new Set(icons).size).toBe(icons.length);
  });
  it('finds the page an address belongs to', () => {
    expect(pageAt('/members/abc').label).toBe('Members');
    expect(pageAt('/').label).toBe('Dashboard');
    expect(pageAt('/unknown').label).toBe('Dashboard');
  });
});

describe('people', () => {
  it('greets by name, never by a raw address', () => {
    expect(firstName('Sara Khan', 'x@y.com')).toBe('Sara');
    expect(firstName(null, 'aisha54995@example.com')).toBe('Aisha');
    expect(firstName('', 'm.bilal@example.com')).toBe('Bilal');
    expect(firstName(null, null)).toBe('friend');
  });
  it('names roles', () => {
    expect(staffTitle('admin', true)).toBe('Owner');
    expect(staffTitle('reviewer', false)).toBe('Reviewer');
    expect(initial(' zoya')).toBe('Z');
    expect(initial(null)).toBe('?');
  });
});

describe('sign-in words', () => {
  it('never says whether an email is on the team', () => {
    const said = ['auth/user-not-found', 'auth/wrong-password', 'auth/invalid-credential'].map((code) => authText({ code }));
    expect(new Set(said).size).toBe(1);
  });
  it('is quiet when the person closed the window, and leaves server errors alone', () => {
    expect(authText({ code: 'auth/popup-closed-by-user' })).toBe('');
    expect(authText({ code: 'functions/permission-denied' })).toBeNull();
    expect(authText(new Error('x'))).toBeNull();
  });
  it('checks a new password', () => {
    expect(passwordProblem('short', 'short')).toMatch(/10/);
    expect(passwordProblem('long-enough-1', 'long-enough-2')).toMatch(/not the same/);
    expect(passwordProblem('long-enough-1', 'long-enough-1')).toBeNull();
  });
});

describe('theme and charts', () => {
  it('follows the computer until told otherwise', () => {
    expect(resolveTheme('auto', true)).toBe('dark');
    expect(resolveTheme('light', true)).toBe('light');
    expect(readChoice('nonsense')).toBe('auto');
    expect(['auto', 'light', 'dark'].map((c) => nextTheme(c as 'auto'))).toEqual(['light', 'dark', 'auto']);
  });
  it('compares this week with the last', () => {
    const v = [1, 0, 0, 0, 0, 0, 1, 0, 0, 2, 0, 0, 0, 3];
    expect(weeks(v)).toEqual({ now: 5, before: 2 });
    expect(weekText(v)).toBe('up from 2 last week');
    expect(weekText([0, 0])).toMatch(/same/);
  });
  it('ends the scale just above the highest day, in whole steps', () => {
    expect([0, 1, 3, 7, 21, 45, 320].map((n) => ticks(n).at(-1))).toEqual([2, 2, 3, 8, 25, 50, 400]);
    expect(ticks(21)).toEqual([0, 5, 10, 15, 20, 25]);
  });
  it('draws a line that never leaves the range of the days beside it', () => {
    const p = dots([0, 2, 0, 0, 1], 2);
    const ys = [...softLine(p).matchAll(/[\d.]+ ([\d.]+)/g)].map((m) => Number(m[1]));
    expect(Math.min(...ys)).toBeGreaterThanOrEqual(0);
    expect(Math.max(...ys)).toBeLessThanOrEqual(100);
    expect(softLine([])).toBe('');
  });
  it('gives each member a star, and above a hundred each hundredth', () => {
    expect(stars([9, 1, 2, 0, 11])).toEqual([9, 1, 2, 0, 11]);
    const many = stars([812, 18, 37, 21, 396]);
    expect(many.reduce((a, b) => a + b, 0)).toBe(100);
    expect(stars([100000, 1, 1, 1, 1])).toEqual([96, 1, 1, 1, 1]);
  });
  it('names the biggest drop only when enough people were there', () => {
    const rows = [{ members: 40, ofPrevious: null }, { members: 30, ofPrevious: 75 }, { members: 6, ofPrevious: 20 }, { members: 0, ofPrevious: 0 }];
    expect(narrowest(rows)).toBe(2);
    expect(narrowest([{ members: 8, ofPrevious: null }, { members: 1, ofPrevious: 13 }])).toBeNull();
    expect(riverPart([100, 50], 0)).toMatch(/^M0\.0 0\.0L.*Z$/);
  });
});
