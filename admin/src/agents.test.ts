import { describe, expect, it } from 'vitest';
import { agentMessage, whatsappLink } from './agents';

describe('the form for agents', () => {
  const url = 'https://forms.gle/AbC12';
  it('puts the link on a line of its own, so WhatsApp makes it a link', () => {
    expect(agentMessage(url).split('\n')).toContain(url);
  });
  it('opens WhatsApp with the whole message', () => {
    const link = new URL(whatsappLink(agentMessage(url))!);
    expect(link.pathname).toBe('/');
    expect(link.searchParams.get('text')).toBe(agentMessage(url));
  });
  it('takes an Indian number however it is written, and no other', () => {
    for (const n of ['9876543210', '+91 98765 43210', '098765-43210', '919876543210']) {
      expect(whatsappLink('x', n)).toBe('https://wa.me/919876543210?text=x');
    }
    for (const n of ['98765', '1234567890', '98765432101', 'abc']) expect(whatsappLink('x', n)).toBeNull();
  });
});
