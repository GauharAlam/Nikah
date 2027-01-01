// Every server call the website makes, with the shapes it gets back. Names
// match the exports of functions/src.
import { call } from './firebase';
import type { HistoryEvent } from './history';

export type Role = 'admin' | 'reviewer' | 'none';
export type Millis = number | null;

export interface Stats {
  users: number; newThisWeek: number; disabled: number;
  stages: { submitted: number; approved: number; changesRequested: number; rejected: number };
  live: number; held: number; queue: number; edits: number; reports: number; documents: number;
  activeMatches: number; pendingProposals: number; purchasesLast30Days: number;
  deletionsPending: number; suspended: number;
  /** The last 14 days in India, oldest first. Missing from an older server. */
  trend?: { signups: number[]; approvals: number[]; reports: number[] };
  /** When the profile that has waited longest was sent for review. */
  oldestWaitingAt?: Millis;
  /** Questions to scholars for the team to check, and new scholars' answers to read. */
  qa?: number;
  /** Members waiting for an answer from the team. */
  support?: number;
}

/** The Google Form for people who want to be agents, and where its answers are. */
export interface AgentForm { formUrl: string; answersUrl: string }

/** What the team writes about an agent. They sign in with this number, and it is not changed later. */
export interface AgentInput { phone: string; name: string; city: string; gender: 'male' | 'female'; note: string; active: boolean }
export interface Agent extends AgentInput {
  /** Empty until they sign in for the first time. */
  uid: string;
  invited: boolean;
  addedAt: number | null;
  points: number;
  live: number;
  waiting: number;
  joined: number;
  refused: number;
}
/** Someone an agent brought, who said yes. */
export interface AgentPerson {
  uid: string; name: string; city: string; step: 'filling' | 'checking' | 'live' | 'notLive'; joinedAt: number | null; points: number;
}

export interface QueueItem {
  uid: string; version: number; isEdit: boolean;
  /** Already visible to members, waiting only for the team's check. */
  live?: boolean;
  /** Warning signs that kept it hidden instead of going live at once. */
  holdReasons?: string[];
  draft: Record<string, unknown>;
  photos: { path: string; url: string }[];
  documents: ({ type: string; status: string; count: number } & Uploads)[];
}
export interface HeldProfile { uid: string; name: string; reports: number }

export interface ReportItem {
  id: string; target: string; name: string; reason: string; details: string;
  context: string; held: boolean; count: number;
}

/** When and where a live photo was taken. */
export interface LiveCapture { at: number; lat: number; lng: number; accuracy: number; place: string; mocked: boolean }

/** A file sent before the one now on the document. `replaced`: nobody had decided on it. */
export interface EarlierUpload {
  capture?: LiveCapture;
  upload: string; count: number; status: string; reason: string | null; submittedAt: Millis;
}
/** The name of the file now on a document, and the earlier ones. Missing until the functions are deployed. */
export interface Uploads { capture?: LiveCapture; upload?: string | null; previous?: EarlierUpload[] }

export interface DocumentItem extends Uploads {
  uid: string; type: string; status: string; count: number; submittedAt: Millis; name: string | null;
}

export interface MemberSummary {
  uid: string; name: string | null; email: string | null; phone: string | null; stage: string;
  live: boolean; held: boolean; suspended: boolean; disabled: boolean; gender: string | null; createdAt: Millis;
}

/** One page of all members, newest first. */
export interface MemberPage { members: MemberSummary[]; page: number; pages: number; total: number; pageSize: number }

export interface RiskSignals {
  openReports: number; upheldReports: number; systemFlags: number; blockedBy: number;
  rejectedDocuments: number; accountAgeDays: number | null; held: boolean;
  messagesToday: number; proposalsToday: number;
}
export type RiskLevel = 'high' | 'medium' | 'low';
export interface Risk { score: number; level: RiskLevel; reasons: string[]; signals: RiskSignals }
export type RiskRow = MemberSummary & Risk;

export interface MemberFile {
  uid: string;
  auth: {
    email: string | null; phone: string | null; disabled: boolean; providers: string[];
    createdAt: Millis; lastSignInAt: Millis; role: Role; approvedClaim: boolean;
  } | null;
  account: {
    stage: string; held: boolean; paused: boolean; suspended: boolean; suspendedReason: string | null;
    editsPending: boolean; rejectionReason: string | null; submittedAt: Millis; approvedAt: Millis;
    premiumUntil: Millis; plan: string | null; purchasedCredits: number; creditsSpentThisMonth: number;
    invitedCount: number; legalHold?: boolean;
  };
  profile: Record<string, unknown> | null;
  draft: Record<string, unknown> | null;
  documents: ({ type: string; status: string; count: number; submittedAt: Millis; rejectionReason: string | null } & Uploads)[];
  reports: { id: string; reason: string; details: string; context: string; status: string; system: boolean; createdAt: Millis }[];
  activity: {
    reportsMade: number; proposalsSent: number; proposalsReceived: number; matches: number; activeMatches: number;
    proposalsWaitingForThem?: number; proposalsAnswered?: number; proposalsLeftToExpire?: number;
  };
  purchases: Purchase[];
  chats?: OpenChat[];
  risk: Risk;
  audit: { id: string; actor: string; action: string; detail: string; at: Millis }[];
  deletion: { status: string; done: string[] } | null;
  staffRole: Role | null;
}

export interface Purchase {
  id: string; uid?: string; productId: string; kind: string; state: string;
  platform: string; createdAt: Millis; expiresAt: Millis;
}

export interface TeamMember { uid: string; email: string | null; role: Role; owner: boolean; updatedAt: Millis }

/** A role waiting for its person to prove the address. */
export interface TeamInvite { email: string; role: 'admin' | 'reviewer'; at: Millis; expiresAt: number }

export type LimitRule =
  | { kind: 'int'; min: number; max: number }
  | { kind: 'bool' }
  | { kind: 'enum'; values: string[] };
export type LimitValue = number | boolean | string;
export interface AppConfig {
  limits: Record<string, LimitValue>;
  overrides: Record<string, LimitValue>;
  defaults: Record<string, LimitValue>;
  rules: Record<string, LimitRule>;
  products: Record<string, Product>;
  policyVersion: string;
}

export interface AuditEntry {
  id: string; actor: string; actorEmail: string | null; action: string; target: string; detail: string; at: Millis;
}

export type ProductKind = 'subscription' | 'credits' | 'daily_proposal_boost' | 'pending_limit_boost' | 'profile_views_boost';
export interface Product { kind: ProductKind; credits?: number; amount?: number; days?: number; active?: boolean }
export interface Audience { gender?: 'male' | 'female'; city?: string; premium?: boolean }
export interface Announcement { id: string; title: string; body: string; audience: Audience; deepLink: string; sent: number; at: Millis | null }
export interface Funnel {
  days: number; steps: { key: string; label: string; members: number }[];
  proposals: { sent: number; accepted: number }; historySince: Millis | null;
}
export interface AddedUniversity { name: string; code: string; group: string }
export interface UniversityChanges { added: AddedUniversity[]; hidden: string[] }
export interface PhotoItem { path: string; url: string }
export interface OpenChat { other: string; otherName: string | null; status: string; openedAt: Millis | null; lastMessageAt: Millis | null }

export type BulkAction = 'hold' | 'suspend' | 'unsuspend' | 'delete' | 'grant';
export interface BulkRequest {
  uids: string[]; action: BulkAction; reason: string; ban?: boolean; confirm?: string; credits?: number; premiumDays?: number;
}
export interface BulkResult { uid: string; ok: boolean; error?: string }
export interface Ban { id: string; kind: 'phone' | 'email'; hint: string; reason: string; at: Millis | null }

export type ReviewDecision = 'approve' | 'changes' | 'reject';
export type DocDecision = 'approve' | 'reject' | 'resubmit';

/** A conversation, as the owner sees it for a legal record. Never the words. */
export interface LegalChat {
  id: string; other: string; otherName: string | null; status: string | null; messages: number;
  createdAt: Millis; lastMessageAt: Millis;
}
export interface LegalHold { caseRef: string; reason: string; at: Millis }
export interface LegalRecordSummary {
  id: string; kind: 'chat'; chatId: string; users: string[]; names: (string | null)[]; messages: number;
  reason: string; caseRef: string; by: string; at: Millis; fingerprint: string;
}
export interface LegalMessage { id: string; sender?: string; text?: string; sentAt?: number; [k: string]: unknown }
export interface LegalPerson { uid: string; name: string | null; email: string | null; phone: string | null; accountPhone: string | null }
export interface LegalRecord {
  id: string; caseRef: string; reason: string; by: string; at: Millis; fingerprint: string; intact: boolean;
  content: {
    chat: { id: string; status: string | null; createdAt: Millis; openedAt: Millis; closedAt: Millis; closedReason: string | null; endedBy: string | null };
    members: LegalPerson[];
    messages: LegalMessage[];
  };
}

// ─── Ask a scholar ───────────────────────────────────────────────────────────

export type Madhab = 'hanafi' | 'shafii' | 'maliki' | 'hanbali';
/** Who a question goes to: the scholars of a madhab, the legal experts, or the relationship advisors. */
export type Desk = Madhab | 'legal' | 'advisor';
export type QaCategory = 'before_nikah' | 'nikah' | 'married_life' | 'family' | 'divorce' | 'basics'
  | 'marriage_law' | 'nikahnama' | 'maintenance' | 'divorce_law'
  | 'choosing' | 'talking' | 'new_marriage' | 'conflict';
export type QaStatus = 'review' | 'open' | 'answered' | 'published' | 'declined' | 'removed';
export type ReferenceType = 'quran' | 'hadith' | 'book' | 'fatwa' | 'law';
export interface QaReference { type: ReferenceType; source: string; detail: string }
export interface QaAnswer { body: string; references: QaReference[]; name: string | null; title: string | null; madhab: Desk | null; at: Millis }

/** A question as a scholar sees it. Never who asked. */
export interface ScholarQuestion {
  id: string; category: QaCategory; madhab: Desk; text: string; public: boolean; status: QaStatus;
  askedAt: Millis; assignedTo: string | null; assignedAt: Millis; returnNote: string | null;
  draft: { body: string; references: QaReference[] } | null; answer: QaAnswer | null; publishedAt: Millis; helpful: number;
}
/** The same, with what the team needs. Still never who asked. */
export interface TeamQuestion extends ScholarQuestion { scholar: string | null; reports: number; seeded: boolean; declineReason: string | null }
export interface QaQueue {
  review: TeamQuestion[]; answered: TeamQuestion[]; reported: TeamQuestion[]; openByMadhab: Partial<Record<Desk, number>>;
}
export interface ScholarDesk {
  me: { name: string; title: string; madhab: Desk; trusted: boolean; answered: number };
  open: ScholarQuestion[]; answered: ScholarQuestion[];
}
/** One thing an expert studied: what, where, and the year they finished, if known. */
export interface Study { course: string; place: string; year: number | null }
/** One place an expert works or worked. No `to` means they are still there. */
export interface Work { role: string; place: string; from: number | null; to: number | null }
export interface Scholar {
  /** Empty for an invited person: they have no account yet. */
  uid: string; email: string | null; name: string; title: string; madhab: Desk; institution: string;
  paid: boolean; trusted: boolean; active: boolean; answered: number; addedAt: Millis;
  /** Added by email, and has not signed in yet. */
  invited?: boolean;
  /** Missing until the server that knows it is live. */
  studies?: Study[];
  work?: Work[];
  about: string; languages: string[]; showInstitution: boolean; enrolment: string; barCouncil: string; city: string;
}
export interface ScholarInput {
  email: string; name: string; title: string; madhab: Desk; institution: string; paid: boolean; trusted: boolean; active: boolean;
  studies: Study[];
  work: Work[];
  about: string; languages: string[]; showInstitution: boolean; enrolment: string; barCouncil: string; city: string;
}

// ─── Chat with the team ──────────────────────────────────────────────────────

export interface SupportThread {
  uid: string; name: string | null; lastText: string; lastFrom: 'member' | 'team'; lastAt: Millis; waiting: boolean; waitingSince: Millis;
}
export interface SupportMessage { id: string; from: 'member' | 'team'; text: string; at: Millis }

export const api = {
  session: () => call<{ uid: string; email: string | null; role: Role; promoted: boolean; owner?: boolean; scholar?: boolean }>('adminSession'),
  stats: () => call<Stats>('adminStats'),

  reviewQueue: () => call<{ items: QueueItem[]; held: HeldProfile[] }>('listReviewQueue'),
  reviewProfile: (uid: string, version: number, decision: ReviewDecision, reason?: string, rejectedPhotos?: string[]) =>
    call<{ ok: true }>('reviewProfile', { uid, version, decision, reason, rejectedPhotos }),
  documentUrls: (uid: string, type: string, upload?: string | null) =>
    call<{ urls: string[] }>('getDocumentUrl', { uid, type, upload: upload ?? undefined }),
  /** [upload] names the file that was looked at, so another one is never decided by mistake. */
  reviewDocument: (uid: string, type: string, decision: DocDecision, reason?: string, upload?: string | null) =>
    call<{ ok: true }>('reviewDocument', { uid, type, decision, reason, upload: upload ?? undefined }),
  documents: () => call<{ documents: DocumentItem[] }>('adminListDocuments'),

  reports: () => call<{ reports: ReportItem[] }>('listReports'),
  resolveReport: (id: string, decision: 'dismiss' | 'uphold', note?: string) =>
    call<{ ok: true }>('resolveReport', { id, decision, note: note || undefined }),
  releaseHold: (uid: string) => call<{ ok: true }>('releaseHold', { uid }),
  hold: (uid: string, reason: string) => call<{ ok: true }>('adminHoldProfile', { uid, reason }),
  risk: () => call<{ members: RiskRow[] }>('adminRiskList'),

  search: (query: string) => call<{ members: MemberSummary[] }>('adminSearchMembers', { query }),
  listMembers: (page: number, pageSize: number, fresh = false) =>
    call<MemberPage>('adminListMembers', { page, pageSize, fresh }),
  member: (uid: string) => call<MemberFile>('adminGetMember', { uid }),
  history: (uid: string, before?: number | null) =>
    call<{ events: HistoryEvent[]; before: number | null }>('adminMemberHistory', { uid, before: before ?? undefined }),
  photos: (uid: string) =>
    call<{ published: string[]; draft: string[]; items?: { published: PhotoItem[]; draft: PhotoItem[] } }>('adminPhotoUrls', { uid }),
  removePhoto: (uid: string, path: string, reason: string) => call<{ ok: true }>('adminRemovePhoto', { uid, path, reason }),
  clearField: (uid: string, field: string, reason: string) => call<{ ok: true }>('adminClearField', { uid, field, reason }),
  closeChat: (uid: string, other: string, reason: string) => call<{ ok: true }>('adminCloseChat', { uid, other, reason }),
  announce: (a: { title?: string; body?: string; audience: Audience; deepLink: string; dryRun?: boolean }) =>
    call<{ count: number }>('adminAnnounce', { ...a }),
  announcements: () => call<{ announcements: Announcement[]; perDay: number }>('adminAnnouncements'),
  funnel: (days: number) => call<Funnel>('adminFunnel', { days }),
  updateProducts: (products: Record<string, Product>) => call<{ ok: true }>('adminUpdateProducts', { products }),
  universities: () => call<UniversityChanges>('adminGetUniversities'),
  updateUniversities: (c: UniversityChanges) => call<{ ok: true }>('adminUpdateUniversities', { ...c }),
  agentForm: () => call<AgentForm>('adminAgentForm'),
  agents: () => call<{ agents: Agent[] }>('adminAgents'),
  saveAgent: (a: AgentInput) => call<{ uid: string | null; invited: boolean }>('adminAgentSave', { ...a }),
  agentPeople: (uid: string) => call<{ people: AgentPerson[] }>('adminAgentPeople', { uid }),
  deleteAgent: (uid: string) => call<{ ok: true }>('adminAgentDelete', { uid }),
  saveAgentForm: (f: AgentForm) => call<{ ok: true }>('adminSaveAgentForm', { ...f }),
  setSuspended: (uid: string, suspended: boolean, reason: string, ban = false) =>
    call<{ ok: true }>('adminSetSuspended', { uid, suspended, reason, ban }),
  grant: (uid: string, credits: number, premiumDays: number, reason: string) =>
    call<{ ok: true }>('adminGrant', { uid, credits, premiumDays, reason }),
  deleteMember: (uid: string, confirm: string, reason: string, ban = false) =>
    call<{ status: string }>('adminDeleteMember', { uid, confirm, reason, ban }),
  bulk: (request: BulkRequest) => call<{ results: BulkResult[] }>('adminBulk', { ...request }),
  testMembers: () => call<{ members: MemberSummary[] }>('adminTestMembers'),
  bans: () => call<{ bans: Ban[] }>('adminListBans'),
  unban: (id: string, reason: string) => call<{ ok: true }>('adminUnban', { id, reason }),
  resumeDeletion: (uid: string) => call<{ ok: true }>('resumeDeletion', { uid }),

  purchases: () => call<{ purchases: Purchase[] }>('adminListPurchases'),
  team: () => call<{ team: TeamMember[]; invites?: TeamInvite[] }>('adminListTeam'),
  setRole: (email: string, role: Role) => call<{ ok: true; uid: string | null; invited: boolean }>('adminSetRole', { email, role }),
  config: () => call<AppConfig>('adminGetConfig'),
  updateLimits: (limits: Record<string, LimitValue>) => call<{ ok: true }>('adminUpdateLimits', { limits }),
  audit: (target?: string, before?: number) =>
    call<{ entries: AuditEntry[] }>('adminAuditLog', { target: target || undefined, before }),
  // Legal records: the owner alone. Every call is in the audit log.
  legalChats: (uid: string) => call<{ chats: LegalChat[]; hold: LegalHold | null }>('adminLegalChats', { uid }),
  legalRecordChat: (chatId: string, reason: string, caseRef: string) =>
    call<{ id: string; fingerprint: string; messages: number }>('adminLegalRecordChat', { chatId, reason, caseRef }),
  legalRecords: () => call<{ records: LegalRecordSummary[] }>('adminLegalRecords'),
  legalRecord: (id: string) => call<LegalRecord>('adminLegalRecord', { id }),
  legalRecordDelete: (id: string, reason: string) => call<{ ok: true }>('adminLegalRecordDelete', { id, reason }),
  legalHold: (uid: string, on: boolean, reason: string, caseRef = '') => call<{ ok: true }>('adminLegalHold', { uid, on, reason, caseRef }),

  qaQueue: () => call<QaQueue>('adminQaQueue'),
  qaDecide: (id: string, action: 'accept' | 'decline', reason?: string, change: { category?: QaCategory; madhab?: Desk } = {}) =>
    call<{ ok: true }>('adminQaDecide', { id, action, reason, ...change }),
  qaCheck: (id: string, action: 'publish' | 'return', note?: string) => call<{ ok: true }>('adminQaCheck', { id, action, note }),
  qaRemove: (id: string, reason: string) => call<{ ok: true }>('adminQaRemove', { id, reason }),
  qaSeed: (category: QaCategory, madhab: Desk, text: string) => call<{ id: string }>('adminQaSeed', { category, madhab, text }),
  supportList: () => call<{ items: SupportThread[] }>('adminSupportList'),
  supportThread: (uid: string) => call<{ uid: string; name: string | null; waiting: boolean; messages: SupportMessage[] }>('adminSupportThread', { uid }),
  supportReply: (uid: string, text: string) => call<{ ok: true }>('adminSupportReply', { uid, text }),
  supportDone: (uid: string) => call<{ ok: true }>('adminSupportDone', { uid }),
  scholars: () => call<{ scholars: Scholar[] }>('adminScholars'),
  saveScholar: (s: ScholarInput) => call<{ uid: string | null; invited?: boolean }>('adminScholarSave', { ...s }),
  deleteScholar: (uid: string) => call<{ ok: true }>('adminScholarDelete', { uid }),
  scholarDesk: () => call<ScholarDesk>('scholarQueue'),
  scholarClaim: (id: string, release = false) => call<{ ok: true }>('scholarClaim', { id, release }),
  scholarAnswer: (id: string, body: string, references: QaReference[]) =>
    call<{ published: boolean }>('scholarAnswer', { id, body, references }),
};
