import { describe, expect, it } from 'vitest';
import { CATEGORY_LABEL, DESKS, answerProblem, categoriesOf, cleanReferences, referenceTypesOf, titlesOf } from './qa';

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
  it('drops empty rows and trims the rest', () => {
    expect(cleanReferences([
      { type: 'quran', source: ' An-Nisa ', detail: ' 4:4 ' }, { type: 'book', source: ' ', detail: '' },
    ])).toEqual([{ type: 'quran', source: 'An-Nisa', detail: '4:4' }]);
  });
});

describe('desks', () => {
  it('keeps legal questions and scholars apart', () => {
    expect(categoriesOf('legal').some((c) => categoriesOf('hanafi').includes(c))).toBe(false);
    expect(titlesOf('legal')).toEqual(['Advocate']);
    expect(titlesOf('hanafi')).not.toContain('Advocate');
    expect(referenceTypesOf('legal')[0]).toBe('law');
    expect(referenceTypesOf('hanafi')).not.toContain('law');
    for (const d of DESKS) for (const c of categoriesOf(d)) expect(CATEGORY_LABEL[c]).toBeTruthy();
  });
});
