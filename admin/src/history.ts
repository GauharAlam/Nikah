// How a line of a member's history reads for staff. The history holds what
// happened and with whom, never the words of a message or a phone number.

export interface HistoryEvent {
  id: string; type: string; at: number | null;
  other: string | null; otherName: string | null;
  shown?: number; nearFits?: number;
  data: Record<string, unknown>;
}

const SIMPLE: Record<string, string> = {
  app_opened: 'Opened the app',
  profile_submitted: 'Submitted their profile',
  profile_live: 'Profile went live',
  review_approve: 'Profile approved by the team',
  review_changes: 'Asked by the team to make changes',
  review_reject: 'Profile rejected by the team',
  account_paused: 'Paused their profile',
  account_resumed: 'Showed their profile again',
  purchase_refunded: 'A purchase was refunded',
};

const WITH: Record<string, string> = {
  profile_opened: 'Opened the profile of',
  profile_passed: 'Passed on',
  profile_saved: 'Saved',
  profile_unsaved: 'Unsaved',
  proposal_sent: 'Sent a proposal to',
  proposal_received: 'Received a proposal from',
  proposal_withdrawn: 'Proposal withdrawn, with',
  proposal_expired: 'Proposal expired unanswered, with',
  chat_opened: 'Chat opened with',
  chat_waiting: 'Match waiting for room, with',
  chat_lapsed: 'Match lapsed for want of room, with',
  message_sent: 'Sent a message to',
  contact_requested: 'Asked to share numbers with',
  contact_request_received: 'Was asked to share numbers by',
  contact_shared: 'Numbers shared with',
  contact_declined: 'Number request declined, with',
  contact_expired: 'Number request expired, with',
  blocked: 'Blocked',
  unblocked: 'Unblocked',
  meeting_proposed: 'Meeting suggested, with',
  meeting_accept: 'Meeting accepted, with',
  meeting_decline: 'Meeting declined, with',
  meeting_cancel: 'Meeting cancelled, with',
  meeting_reschedule: 'Meeting moved, with',
  journey_agreed: 'Both said yes at the end of the journey, with',
  invite_rewarded: 'Earned credits for inviting',
  joined_by_invite: 'Joined with the invite of',
};

const CHAT_END: Record<string, string> = {
  closed: 'ended by a member', blocked: 'ended by a block', idle: 'closed after a long quiet',
};

/** One line, in plain words. [who] is the other member as staff should see them. */
export function describeEvent(e: HistoryEvent): string {
  const who = e.otherName || (e.other ? e.other.slice(0, 8) : 'a member');
  const d = e.data;
  switch (e.type) {
    case 'deck_shown':
      return `Was shown ${e.shown ?? 0} profile${e.shown === 1 ? '' : 's'}${e.nearFits ? `, ${e.nearFits} near fit` : ''}`
        + `${d.nearby ? ' nearby' : ''}${d.filtered ? ' (filtered)' : ''}`;
    case 'proposal_accepted':
      return d.mutual ? `Proposed to each other with ${who}` : `Proposal accepted, with ${who}`;
    case 'proposal_declined':
      return `Proposal declined, with ${who}`;
    case 'chat_closed':
      return d.endedBy === 'team' ? `Chat with ${who} closed by the team` : `Chat with ${who} ${CHAT_END[String(d.reason)] ?? 'closed'}`;
    case 'message_sent':
      return `Sent a message to ${who}${typeof d.length === 'number' ? ` (${d.length} characters)` : ''}`;
    case 'reported':
      return `Reported a member${d.reason ? `: ${String(d.reason)}` : ''}`;
    case 'purchase':
      return `Bought ${String(d.productId ?? d.kind ?? 'something')}`;
  }
  if (SIMPLE[e.type]) return SIMPLE[e.type];
  if (WITH[e.type]) return `${WITH[e.type]} ${who}`;
  return e.type.replace(/_/g, ' ');
}

/** Groups for a filter: who they met, the chats, and the account. */
export function eventGroup(type: string): 'browsing' | 'proposals' | 'chats' | 'account' {
  if (type.startsWith('proposal_')) return 'proposals';
  if (type.startsWith('chat_') || type.startsWith('message_') || type.startsWith('contact_') || type.startsWith('meeting_')) {
    return 'chats';
  }
  if (['deck_shown', 'profile_opened', 'profile_passed', 'profile_saved', 'profile_unsaved'].includes(type)) return 'browsing';
  return 'account';
}

/** The colour of a staff action in the audit log: green lets someone in or back, red takes something away, amber pauses it. */
export function actionTone(action: string): 'ok' | 'danger' | 'warn' | 'plain' {
  if (/approve|accept|publish|promoted|release|unsuspend|lifted|hold_off|dismiss/.test(action)) return 'ok';
  if (/reject|suspend|banned|removed?$|deleted?$|uphold|chat_closed|role_none/.test(action)) return 'danger';
  if (/hold|changes$|resubmit|return|decline|cleared|withdrawn/.test(action)) return 'warn';
  return 'plain';
}
