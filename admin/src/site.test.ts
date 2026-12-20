import { describe, expect, it } from 'vitest';
import { authText, passwordProblem } from './authText';
import { GROUPS, HOME, menuFor, pageAt } from './nav';
import { firstName, initial, staffTitle } from './people';
import { nextTheme, readChoice, resolveTheme } from './theme';
import { scaleTop, weekText, weeks } from './trend';

describe('menu', () => {
  const labels = (w: Parameters<typeof menuFor>[0]) => menuFor(w).flatMap((g) => g.pages.map((p) => p.label));
  it('shows each role only its own pages', () => {
    const reviewer = labels({ role: 'reviewer', owner: false, scholar: false });
    expect(reviewer).toEqual(['Profile reviews', 'Documents', 'Community questions', 'Reports', 'Fraud & risk', 'Members']);
    const admin = labels({ role: 'admin', owner: false, scholar: false });
    expect(admin).toContain('Settings');
    expect(admin).toContain('Chat with members');
    expect(admin).not.toContain('Legal records');
    expect(labels({ role: 'admin', owner: true, scholar: false })).toEqual(expect.arrayContaining(['Legal records', 'Scholars & legal experts']));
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
    expect(weekText(v)).toBe('5 this week, up from 2');
    expect(weekText([0, 0])).toMatch(/same/);
  });
  it('tops the scale with a number that halves cleanly', () => {
    expect([0, 1, 3, 7, 11, 45].map(scaleTop)).toEqual([2, 2, 4, 10, 20, 100]);
  });
});
