import { describe, expect, it } from 'vitest';
import { ageOf, profileFlags } from './checks';

const now = new Date('2026-11-15T12:00:00Z');
const born = (years: number) => Date.UTC(2026 - years, 0, 1);
const clean = {
  fullName: 'Sara Khan', dateOfBirth: born(27), aboutMe: 'I teach mathematics and love long walks with my family.',
  managedBy: 'self',
};
const ctx = { photos: 2, documents: [{ type: 'name-proof', status: 'pending' }, { type: 'live-photo', status: 'pending' }], isEdit: false };
const texts = (d: Record<string, unknown>, c = ctx) => profileFlags(d, c, now).map((f) => f.text);

describe('profile checks', () => {
  it('stay quiet for an ordinary profile', () => {
    expect(profileFlags(clean, ctx, now)).toEqual([]);
  });

  it('catch phone numbers, links and handles in free text', () => {
    expect(texts({ ...clean, aboutMe: 'Call me on 98765 43210' }).join()).toMatch(/phone number/);
    expect(texts({ ...clean, aboutMe: 'Find me on Insta @sara_k' }).join()).toMatch(/social handles/);
    expect(texts({ ...clean, careerDescription: 'see www.example.com' }).join()).toMatch(/Links/);
    expect(texts({ ...clean, aboutMe: 'Text me on WhatsApp' }).join()).toMatch(/social handles/);
  });

  it('flag money talk as a scam pattern', () => {
    expect(texts({ ...clean, aboutMe: 'I do crypto trading and can help you invest' }).join()).toMatch(/money/);
  });

  it('flag ages that need a careful look', () => {
    expect(texts({ ...clean, dateOfBirth: born(17) }).join()).toMatch(/Under 18/);
    expect(texts({ ...clean, dateOfBirth: born(19) }).join()).toMatch(/Young/);
    expect(texts({ ...clean, gender: 'male', dateOfBirth: born(20) }).join()).toMatch(/A groom under 21 \(20\)/);
    expect(texts({ ...clean, gender: 'male', dateOfBirth: born(21) }).join()).toMatch(/Young/);
    expect(texts({ ...clean, gender: 'female', dateOfBirth: born(21) })).toEqual([]);
    expect(ageOf(born(30), now)).toBe(30);
  });

  it('flag odd names, but never names in Urdu or Hindi script', () => {
    expect(texts({ ...clean, fullName: 'SARA KHAN' }).join()).toMatch(/unusual/);
    expect(texts({ ...clean, fullName: 'Sara123 Khan' }).join()).toMatch(/unusual/);
    expect(texts({ ...clean, fullName: 'Sara' }).join()).toMatch(/unusual/);
    expect(texts({ ...clean, fullName: 'سارہ خان' })).toEqual([]);
    expect(texts({ ...clean, fullName: 'सारा ख़ान' })).toEqual([]);
  });

  it('notice missing photos, a missing ID and family profiles without the person\'s phone', () => {
    expect(texts(clean, { ...ctx, photos: 0 }).join()).toMatch(/No photos/);
    expect(texts(clean, { ...ctx, documents: [] }).join()).toMatch(/No government ID.*No live photo/);
    expect(texts(clean, { ...ctx, documents: [], isEdit: true }).join()).not.toMatch(/No live photo/);
    expect(texts({ ...clean, managedBy: 'family' }).join()).toMatch(/Made by family/);
  });
});
