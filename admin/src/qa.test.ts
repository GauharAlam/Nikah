import { describe, expect, it } from 'vitest';
import {
  CATEGORY_LABEL, DESKS, answerProblem, categoriesOf, cleanReferences, cleanStudies, cleanWork, inviteMessage, isScholarDesk, referenceTypesOf, studiesOf, studiesProblem,
  titlesOf, workProblem,
} from './qa';

const body = 'An adult woman of sound mind may conclude her own nikah in the Hanafi madhab.';

describe('answerProblem', () => {
  it('asks for enough words and at least one full reference', () => {
    expect(answerProblem('Yes.', [{ type: 'quran', source: 'An-Nisa', detail: '4:4' }])).toMatch(/at least/);
    expect(answerProblem(body, [])).toBe('Add at least one reference.');
    expect(answerProblem(body, [{ type: 'quran', source: '', detail: '' }])).toBe('Add at least one reference.');
    expect(answerProblem(body, [{ type: 'quran', source: 'An-Nisa', detail: '' }])).toMatch(/place/);
    expect(answerProblem(body, [{ type: 'hadith', source: '', detail: '2085' }])).toMatch(/source/);
    expect(answerProblem(body, [{ type: 'hadith', source: 'Abu Dawud', detail: '2085' }])).toBeNull();
  });
  it('lets an advisor leave references out, but not half write one', () => {
    expect(answerProblem(body, [], 'advisor')).toBeNull();
    expect(answerProblem(body, [], 'legal')).toBe('Add at least one reference.');
    expect(answerProblem(body, [{ type: 'book', source: 'A book', detail: '' }], 'advisor')).toMatch(/place/);
  });
  it('drops empty rows and trims the rest', () => {
    expect(cleanReferences([
      { type: 'quran', source: ' An-Nisa ', detail: ' 4:4 ' }, { type: 'book', source: ' ', detail: '' },
    ])).toEqual([{ type: 'quran', source: 'An-Nisa', detail: '4:4' }]);
  });
});

describe('studies of a scholar', () => {
  const alim = { course: 'Alim', place: 'Nadwa', year: 2012 };
  it('needs what and where, and a full year or none', () => {
    expect(studiesProblem([])).toBeNull();
    expect(studiesProblem([alim, { course: ' ', place: '', year: null }])).toBeNull();
    expect(studiesProblem([{ ...alim, year: null }])).toBeNull();
    expect(studiesProblem([{ ...alim, place: ' ' }])).toMatch(/both/);
    expect(studiesProblem([{ ...alim, year: 12 }])).toMatch(/year/);
    expect(studiesProblem([{ ...alim, year: 2030 }], 2026)).toMatch(/year/);
  });
  it('drops empty rows, and starts an older scholar from the one place known', () => {
    expect(cleanStudies([{ course: ' Alim ', place: 'Nadwa ', year: 2012 }, { course: '', place: '', year: null }])).toEqual([alim]);
    expect(studiesOf({ institution: 'Nadwa', madhab: 'hanafi', studies: [alim] })).toEqual([alim]);
    expect(studiesOf({ institution: 'Nadwa', madhab: 'hanafi' })).toEqual([{ course: 'Ifta (Mufti course)', place: 'Nadwa', year: null }]);
    expect(studiesOf({ institution: '', madhab: 'hanafi', studies: [] })).toEqual([]);
  });
});

describe('work of an expert', () => {
  const imam = { role: 'Imam', place: 'Jama Masjid', from: 2016, to: null };
  it('needs what and where, and years in order', () => {
    expect(workProblem([imam, { role: ' ', place: '', from: null, to: null }])).toBeNull();
    expect(workProblem([{ ...imam, from: null }])).toBeNull();
    expect(workProblem([{ ...imam, place: '' }])).toMatch(/both/);
    expect(workProblem([{ ...imam, from: 16 }])).toMatch(/in full/);
    expect(workProblem([{ ...imam, to: 2010 }], 2026)).toMatch(/earlier year/);
    expect(workProblem([{ ...imam, from: null, to: 2010 }], 2026)).toMatch(/earlier year/);
    expect(cleanWork([{ ...imam, role: ' Imam ' }, { role: '', place: ' ', from: null, to: null }])).toEqual([imam]);
  });
});

describe('desks', () => {
  it('keeps legal questions and scholars apart', () => {
    expect(categoriesOf('legal').some((c) => categoriesOf('hanafi').includes(c))).toBe(false);
    expect(titlesOf('legal')).toEqual(['Advocate']);
    expect(titlesOf('hanafi')).not.toContain('Advocate');
    expect(referenceTypesOf('legal')[0]).toBe('law');
    expect(referenceTypesOf('hanafi')).not.toContain('law');
    expect(categoriesOf('advisor').some((c) => categoriesOf('hanafi').includes(c))).toBe(false);
    expect(DESKS.filter((d) => !isScholarDesk(d))).toEqual(['legal', 'advisor']);
    for (const d of DESKS) for (const c of categoriesOf(d)) expect(CATEGORY_LABEL[c]).toBeTruthy();
  });
});

describe('the invite message', () => {
  it('says who they are, where the app is and which email to use', () => {
    const text = inviteMessage({ title: 'Advocate', name: 'Sana Khan', email: 'sana@example.com', madhab: 'legal' });
    expect(text).toContain('Assalamu alaikum Advocate Sana Khan');
    expect(text).toContain('a legal expert');
    expect(text).toContain('https://nikah-prod.web.app');
    expect(text).toContain('pick sana@example.com');
  });
});
