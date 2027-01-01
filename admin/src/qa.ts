// Words for the Ask a scholar pages, and the same checks the server makes on
// an answer, so a scholar learns what is missing before sending.
import type { Desk, Madhab, QaCategory, QaReference, QaStatus, ReferenceType, Scholar, Study, Work } from './api';

export const MADHABS: Madhab[] = ['hanafi', 'shafii', 'maliki', 'hanbali'];
export const MADHAB_LABEL: Record<Madhab, string> = { hanafi: 'Hanafi', shafii: "Shafi'i", maliki: 'Maliki', hanbali: 'Hanbali' };

/** Everywhere a question can go: the four madhabs, the legal experts, then the relationship advisors. */
export const DESKS: Desk[] = [...MADHABS, 'legal', 'advisor'];
export const DESK_LABEL: Record<Desk, string> = { ...MADHAB_LABEL, legal: 'Legal expert', advisor: 'Relationship advisor' };
/** Whether [desk] is a madhab, answered by scholars. */
export const isScholarDesk = (desk: Desk): boolean => (MADHABS as Desk[]).includes(desk);

export const CATEGORIES: QaCategory[] = ['before_nikah', 'nikah', 'married_life', 'family', 'divorce', 'basics'];
export const LEGAL_CATEGORIES: QaCategory[] = ['marriage_law', 'nikahnama', 'maintenance', 'divorce_law'];
export const ADVISOR_CATEGORIES: QaCategory[] = ['choosing', 'talking', 'new_marriage', 'conflict'];
export const categoriesOf = (desk: Desk): QaCategory[] =>
  (desk === 'legal' ? LEGAL_CATEGORIES : desk === 'advisor' ? ADVISOR_CATEGORIES : CATEGORIES);
export const CATEGORY_LABEL: Record<QaCategory, string> = {
  before_nikah: 'Before nikah', nikah: 'Nikah', married_life: 'Married life', family: 'Family and in-laws',
  divorce: 'Talaq, khula and iddat', basics: 'Basics of deen',
  marriage_law: 'Marriage registration', nikahnama: 'Nikahnama and mahr', maintenance: 'Maintenance', divorce_law: 'Divorce law',
  choosing: 'Choosing a partner', talking: 'Talking to each other', new_marriage: 'Newly married', conflict: 'Disagreements at home',
};

export const TITLES = ['Mufti', 'Maulana', 'Alim', 'Alimah', 'Shaikh'];
export const ADVISOR_TITLES = ['Counsellor', 'Psychologist', 'Dr'];
export const titlesOf = (desk: Desk): string[] => (desk === 'legal' ? ['Advocate'] : desk === 'advisor' ? ADVISOR_TITLES : TITLES);

/** What a scholar may have studied, offered while typing. Any other words are fine too. */
export const COURSES = [
  'Hifz of the Quran', "Tajweed and Qira'at", 'Alim (Dars-e-Nizami)', 'Alimah', 'Fazilat', 'Takmeel-e-Hadith', 'Ifta (Mufti course)',
  'Takhassus in Fiqh', 'BA in Islamic Studies', 'MA in Islamic Studies', 'PhD in Islamic Studies',
];
export const LEGAL_COURSES = ['LLB', 'BA LLB', 'LLM', 'Diploma in Family Law'];
export const ADVISOR_COURSES = ['MA Psychology', 'MSc Clinical Psychology', 'MPhil Clinical Psychology', 'Diploma in Counselling', 'Master of Social Work'];
export const coursesOf = (desk: Desk): string[] => (desk === 'legal' ? LEGAL_COURSES : desk === 'advisor' ? ADVISOR_COURSES : COURSES);
export const STUDIES_MAX = 6;
export const emptyStudy: Study = { course: '', place: '', year: null };

/** Rows with nothing in them go, the rest is trimmed. */
export const cleanStudies = (rows: Study[]): Study[] => rows
  .map((r) => ({ course: r.course.trim(), place: r.place.trim(), year: r.year }))
  .filter((r) => r.course !== '' || r.place !== '' || r.year !== null);

/** The rows to change for [s]. A scholar added before this list existed has only a place, where they studied ifta. */
export const studiesOf = (s: Pick<Scholar, 'studies' | 'institution' | 'madhab'>): Study[] => {
  if (s.studies?.length) return s.studies;
  return s.institution && isScholarDesk(s.madhab) ? [{ course: 'Ifta (Mufti course)', place: s.institution, year: null }] : [];
};

/** What is missing before saving, or null. The server checks the same. */
export function studiesProblem(rows: Study[], thisYear = new Date().getFullYear()): string | null {
  for (const r of cleanStudies(rows)) {
    if (!r.course || !r.place) return 'For each study, write both what they studied and where.';
    if (r.year !== null && (r.year < 1940 || r.year > thisYear)) return 'Write the year they finished in full, such as 2015. If they are still studying, leave Year empty.';
  }
  return null;
}

export const WORK_MAX = 6;
export const emptyWork: Work = { role: '', place: '', from: null, to: null };

/** Rows with nothing in them go, the rest is trimmed. */
export const cleanWork = (rows: Work[]): Work[] => rows
  .map((r) => ({ role: r.role.trim(), place: r.place.trim(), from: r.from, to: r.to }))
  .filter((r) => r.role !== '' || r.place !== '' || r.from !== null || r.to !== null);

/** What is missing before saving, or null. The server checks the same. */
export function workProblem(rows: Work[], thisYear = new Date().getFullYear()): string | null {
  for (const r of cleanWork(rows)) {
    if (!r.role || !r.place) return 'For each work, write both what they do and where.';
    if ([r.from, r.to].some((y) => y !== null && (y < 1940 || y > thisYear))) return 'Write the years of work in full, such as 2015, or leave them empty.';
    if (r.to !== null && (r.from === null || r.to < r.from)) return 'The year a work ended needs an earlier year it started.';
  }
  return null;
}

export const referenceTypesOf = (desk: Desk): ReferenceType[] => (
  desk === 'legal' ? ['law', 'quran', 'hadith', 'book'] : desk === 'advisor' ? ['book', 'quran', 'hadith'] : ['quran', 'hadith', 'book', 'fatwa']);
export const REFERENCE_LABEL: Record<ReferenceType, string> = {
  quran: 'Quran', hadith: 'Hadith', book: 'Book', fatwa: 'Fatwa of a Darul Ifta', law: 'Act or judgment',
};
/** What goes in the two boxes of each kind of reference. */
export const REFERENCE_HINT: Record<ReferenceType, [string, string]> = {
  quran: ['Surah, e.g. An-Nisa', 'Ayah, e.g. 4:4'],
  hadith: ['Collection, e.g. Sahih Bukhari', 'Number and grade, e.g. 5090, Sahih'],
  book: ['Book, e.g. Al-Hidayah', 'Volume and page'],
  fatwa: ['Darul Ifta', 'Fatwa number or link'],
  law: ['Act or case, e.g. Special Marriage Act, 1954', 'Section, or court and year'],
};

export const STATUS_LABEL: Record<QaStatus, string> = {
  review: 'Team is checking', open: 'Being answered', answered: 'Answer being read', published: 'Published',
  declined: 'Declined', removed: 'Taken down',
};

export const ANSWER_MIN = 40;
export const ANSWER_MAX = 6000;
export const REFERENCES_MAX = 10;

/** Why an answer cannot be sent yet, or null. The server checks the same. An advisor may leave the references out. */
export function answerProblem(body: string, refs: QaReference[], desk: Desk = 'hanafi'): string | null {
  const text = body.trim();
  if (text.length < ANSWER_MIN) return `Write at least ${ANSWER_MIN} characters.`;
  if (text.length > ANSWER_MAX) return `Keep the answer under ${ANSWER_MAX} characters.`;
  const filled = refs.filter((r) => r.source.trim() !== '' || r.detail.trim() !== '');
  if (filled.length === 0 && desk !== 'advisor') return 'Add at least one reference.';
  if (filled.length > REFERENCES_MAX) return `Use at most ${REFERENCES_MAX} references.`;
  if (filled.some((r) => r.source.trim().length < 2)) return 'Each reference needs its source, such as the surah or the book.';
  if (filled.some((r) => r.detail.trim().length < 1)) return 'Each reference needs its place, such as the ayah, number or page.';
  return null;
}

/** The references worth sending: empty rows are dropped, the rest trimmed. */
export const cleanReferences = (refs: QaReference[]): QaReference[] => refs
  .filter((r) => r.source.trim() !== '' || r.detail.trim() !== '')
  .map((r) => ({ type: r.type, source: r.source.trim(), detail: r.detail.trim() }));

/** Common reasons to decline a question. */
export const DECLINE_TEMPLATES = [
  'This is about your own case. Please meet a local mufti or Darul Qaza, who can hear all the details.',
  'This needs your own lawyer or the free Legal Services Authority in your district, who can see your papers.',
  'This is outside what our scholars answer here: marriage, family and the basics of deen.',
  'This needs someone who can meet you in person. If you feel unsafe at home, call the women\'s helpline 181 or the police at 112.',
  'This question is already answered. Please search the answers first.',
  'Please ask it without names or details that could identify someone.',
];

/** Where the app is downloaded from. */
export const APP_SITE = 'https://nikah-prod.web.app';

/** The message the owner sends an expert they added, on WhatsApp or by email. */
export function inviteMessage(s: { title: string; name: string; email: string; madhab: Desk }): string {
  const work = s.madhab === 'legal' ? 'a legal expert' : s.madhab === 'advisor' ? 'a relationship advisor' : 'a scholar';
  return [
    `Assalamu alaikum ${s.title} ${s.name},`,
    `The MyQalb team has added you as ${work}, to answer members' questions about marriage.`,
    `1. Download the MyQalb app: ${APP_SITE}`,
    `2. Choose "Continue with Google" and pick ${s.email}. No other email or phone number will work.`,
    '3. Your own page opens by itself, with the questions waiting for you.',
    'You never see who asked, and members never see your email or number.',
  ].join('\n');
}
