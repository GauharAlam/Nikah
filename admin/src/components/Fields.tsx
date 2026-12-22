import type { ReactNode } from 'react';
import { ageFrom, fmtDate } from './ui';

/** How a draft or stored profile is shown, grouped the way onboarding asks. */
const GROUPS: { title: string; fields: [string, string][] }[] = [
  {
    title: 'Basics',
    fields: [
      ['fullName', 'Name'], ['name', 'Name'], ['gender', 'Gender'], ['dateOfBirth', 'Date of birth'],
      ['maritalStatus', 'Marital status'], ['children', 'Children'], ['marriageReadiness', 'Marriage timeline'],
      ['height', 'Height'], ['managedBy', 'Managed by'], ['phone', 'Phone'], ['subjectPhone', 'Person\'s own phone'],
    ],
  },
  {
    title: 'Address',
    fields: [
      ['homeCity', 'Permanent: city'], ['homeState', 'Permanent: state'], ['homeCountry', 'Permanent: country'],
      ['location', 'Permanent address'], ['country', 'Country'],
      ['workSameAsHome', 'Current same as permanent'],
      ['workCity', 'Current: city'], ['currentState', 'Current: state'], ['currentCountry', 'Current: country'],
      ['familyLocation', 'Family lives in'],
    ],
  },
  {
    title: 'Education and work',
    fields: [
      ['almaMaters', 'Universities'], ['university', 'University'], ['qualification', 'Qualification'], ['education', 'Education'],
      ['graduationYear', 'Graduated'], ['educationStatus', 'Education status'], ['profession', 'Profession'],
      ['company', 'Employer'], ['employer', 'Employer'], ['employmentStatus', 'Employment'], ['incomeRange', 'Income'],
      ['careerDescription', 'About their work'],
    ],
  },
  {
    title: 'Faith and family',
    fields: [
      ['sect', 'Sect'], ['madhab', 'School of thought'], ['caste', 'Caste'], ['showCaste', 'Shows caste'], ['prayer', 'Prayer'], ['quranComfort', 'Quran'],
      ['practices', 'Practices'], ['preferredLanguage', 'Languages'], ['languages', 'Languages'],
      ['familyType', 'Family type'], ['familyValues', 'Family values'], ['siblings', 'Siblings'], ['brothers', 'Brothers'], ['sisters', 'Sisters'],
      ['familyBackground', 'Family background'],
    ],
  },
  {
    title: 'Interests and lifestyle',
    fields: [['interests', 'Interests'], ['smoking', 'Smoking'], ['fitness', 'Fitness']],
  },
  { title: 'In their words', fields: [['aboutMe', 'About me']] },
  {
    title: 'Partner preferences (private)',
    fields: [
      ['partnerMinAge', 'Youngest'], ['partnerMaxAge', 'Oldest'], ['partnerMaritalStatuses', 'Marital status'],
      ['partnerSects', 'Sects'], ['partnerCaste', 'Caste'], ['partnerCasteStrict', 'Caste is strict'],
      ['partnerStates', 'States'], ['partnerStatesStrict', 'Only these states'],
    ],
  },
  {
    title: 'Privacy',
    fields: [['photoPrivacy', 'Photos shown to'], ['allowFamilyShare', 'Family sharing'], ['allowContactRequests', 'Contact requests'], ['nearbyOptIn', 'Nearby discovery']],
  },
];

function show(key: string, value: unknown): ReactNode {
  if (value === null || value === undefined || value === '' || (Array.isArray(value) && value.length === 0)) return null;
  if (key === 'dateOfBirth') return `${fmtDate(value as number)} (${ageFrom(value)} years)`;
  if (key === 'photoPrivacy') return value === 'matches' ? 'Matches only' : 'Everyone';
  if (key === 'managedBy') return value === 'family' ? 'Family' : 'Themselves';
  if (typeof value === 'boolean') return value ? 'Yes' : 'No';
  if (Array.isArray(value)) return value.join(', ');
  if (typeof value === 'object') return null;
  return String(value);
}

export function ProfileFacts({ data }: { data: Record<string, unknown> }) {
  const seen = new Set<string>();
  return (
    <div>
      {GROUPS.map((g) => {
        const rows = g.fields
          .map(([key, label]) => [label, show(key, data[key])] as const)
          .filter(([label, v]) => {
            if (v === null || seen.has(label)) return false;
            seen.add(label);
            return true;
          });
        if (rows.length === 0) return null;
        return (
          <section key={g.title} className="facts-group">
            <h3 className="section-title">{g.title}</h3>
            <dl className="facts">
              {rows.map(([label, v]) => (
                <div key={label} style={{ display: 'contents' }}>
                  <dt>{label}</dt>
                  <dd style={{ whiteSpace: label === 'About me' || label.startsWith('About') || label.endsWith('background') ? 'pre-wrap' : undefined }}>{v}</dd>
                </div>
              ))}
            </dl>
          </section>
        );
      })}
    </div>
  );
}
