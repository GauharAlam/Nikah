// Words for the Ask a scholar pages, and the same checks the server makes on
// an answer, so a scholar learns what is missing before sending.
import type { Desk, Madhab, QaCategory, QaReference, QaStatus, ReferenceType } from './api';

export const MADHABS: Madhab[] = ['hanafi', 'shafii', 'maliki', 'hanbali'];
export const MADHAB_LABEL: Record<Madhab, string> = { hanafi: 'Hanafi', shafii: "Shafi'i", maliki: 'Maliki', hanbali: 'Hanbali' };

/** Everywhere a question can go: the four madhabs, then the legal experts. */
export const DESKS: Desk[] = [...MADHABS, 'legal'];
export const DESK_LABEL: Record<Desk, string> = { ...MADHAB_LABEL, legal: 'Legal expert' };

export const CATEGORIES: QaCategory[] = ['before_nikah', 'nikah', 'married_life', 'family', 'divorce', 'basics'];
export const LEGAL_CATEGORIES: QaCategory[] = ['marriage_law', 'nikahnama', 'maintenance', 'divorce_law'];
export const categoriesOf = (desk: Desk): QaCategory[] => (desk === 'legal' ? LEGAL_CATEGORIES : CATEGORIES);
export const CATEGORY_LABEL: Record<QaCategory, string> = {
  before_nikah: 'Before nikah', nikah: 'Nikah', married_life: 'Married life', family: 'Family and in-laws',
  divorce: 'Talaq, khula and iddat', basics: 'Basics of deen',
  marriage_law: 'Marriage registration', nikahnama: 'Nikahnama and mahr', maintenance: 'Maintenance', divorce_law: 'Divorce law',
};

export const TITLES = ['Mufti', 'Maulana', 'Alim', 'Alimah', 'Shaikh'];
export const titlesOf = (desk: Desk): string[] => (desk === 'legal' ? ['Advocate'] : TITLES);

export const referenceTypesOf = (desk: Desk): ReferenceType[] => (desk === 'legal' ? ['law', 'quran', 'hadith', 'book'] : ['quran', 'hadith', 'book', 'fatwa']);
export const REFERENCE_LABEL: Record<ReferenceType, string> = {
  quran: 'Quran', hadith: 'Hadith', book: 'Fiqh book', fatwa: 'Fatwa of a Darul Ifta', law: 'Act or judgment',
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

/** Why an answer cannot be sent yet, or null. The server checks the same. */
export function answerProblem(body: string, refs: QaReference[]): string | null {
  const text = body.trim();
  if (text.length < ANSWER_MIN) return `Write at least ${ANSWER_MIN} characters.`;
  if (text.length > ANSWER_MAX) return `Keep the answer under ${ANSWER_MAX} characters.`;
  const filled = refs.filter((r) => r.source.trim() !== '' || r.detail.trim() !== '');
  if (filled.length === 0) return 'Add at least one reference.';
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
  'This question is already answered. Please search the answers first.',
  'Please ask it without names or details that could identify someone.',
];
