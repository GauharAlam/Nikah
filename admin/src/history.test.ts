import { describe, expect, it } from 'vitest';
import { describeEvent, eventGroup, type HistoryEvent } from './history';

const ev = (type: string, extra: Partial<HistoryEvent> = {}): HistoryEvent => ({
  id: 'e', type, at: 0, other: 'abcdefghijkl', otherName: 'Sara', data: {}, ...extra,
});

describe('member history', () => {
  it('reads as plain words, with the other member by first name', () => {
    expect(describeEvent(ev('proposal_sent'))).toBe('Sent a proposal to Sara');
    expect(describeEvent(ev('proposal_accepted', { data: { mutual: true } }))).toBe('Proposed to each other with Sara');
    expect(describeEvent(ev('chat_closed', { data: { reason: 'idle' } }))).toBe('Chat with Sara closed after a long quiet');
    expect(describeEvent(ev('message_sent', { data: { length: 12 } }))).toBe('Sent a message to Sara (12 characters)');
    expect(describeEvent(ev('app_opened'))).toBe('Opened the app');
    expect(describeEvent(ev('something_new'))).toBe('something new');
  });

  it('falls back to a short id, and hides who was reported', () => {
    expect(describeEvent(ev('blocked', { otherName: null }))).toBe('Blocked abcdefgh');
    expect(describeEvent(ev('reported', { other: null, otherName: null, data: { reason: 'Fake profile' } })))
      .toBe('Reported a member: Fake profile');
  });

  it('counts a deck without naming everyone in it', () => {
    expect(describeEvent(ev('deck_shown', { other: null, shown: 5, nearFits: 1 }))).toBe('Was shown 5 profiles, 1 near fit');
    expect(describeEvent(ev('deck_shown', { other: null, shown: 1, data: { filtered: true } }))).toBe('Was shown 1 profile (filtered)');
  });

  it('groups events for the filter', () => {
    expect(eventGroup('deck_shown')).toBe('browsing');
    expect(eventGroup('proposal_expired')).toBe('proposals');
    expect(eventGroup('contact_shared')).toBe('chats');
    expect(eventGroup('purchase')).toBe('account');
  });
});
