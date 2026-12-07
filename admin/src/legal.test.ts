import { describe, expect, it } from 'vitest';
import { canonical } from './pages/Legal';

describe('canonical', () => {
  it('orders keys at every level and adds no spaces', () => {
    expect(canonical({ b: 1, a: [{ d: null, c: 'x' }] })).toBe('{"a":[{"c":"x","d":null}],"b":1}');
  });
  it('is the same text, so the same fingerprint, whatever the key order', () => {
    const one = canonical({ chat: { id: 'a_b' }, messages: [{ text: 'Salaam', sentAt: 1 }] });
    const two = canonical({ messages: [{ sentAt: 1, text: 'Salaam' }], chat: { id: 'a_b' } });
    expect(one).toBe(two);
  });
});
