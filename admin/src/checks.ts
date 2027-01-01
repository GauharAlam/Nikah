// Things a reviewer should look at twice in a submitted profile. These are
// prompts, never verdicts: the reviewer decides.

export type FlagLevel = 'danger' | 'warn' | 'info';
export interface Flag { level: FlagLevel; text: string }

const PHONE = /(\+?\d[\d\s-]{8,}\d)/;
const CONTACT = /(https?:\/\/|www\.|\b[a-z0-9.-]+\.(com|in|net|org|me|io)\b|@[a-z0-9_.]{3,}|\b(insta(gram)?|telegram|whats\s?app|wa\.me|t\.me|snap(chat)?|facebook|fb\.com)\b)/i;
const MONEY = /\b(invest(ment|ing)?|crypto|bitcoin|btc|usdt|forex|trading|loan|profit|returns?|gift\s?card|western\s?union|paytm|upi|bank\s?transfer|send\s?money)\b/i;
const NAME_ODD = /[0-9@#$%^&*_=+<>{}[\]|\\/]/;

function textOf(draft: Record<string, unknown>): string {
  return ['aboutMe', 'careerDescription', 'familyBackground', 'familyValues', 'company', 'familyLocation']
    .map((k) => (typeof draft[k] === 'string' ? (draft[k] as string) : ''))
    .join('\n');
}

export function ageOf(dob: unknown, now = new Date()): number | null {
  if (typeof dob !== 'number') return null;
  const d = new Date(dob);
  let age = now.getFullYear() - d.getFullYear();
  if (now.getMonth() < d.getMonth() || (now.getMonth() === d.getMonth() && now.getDate() < d.getDate())) age--;
  return age;
}

export function profileFlags(
  draft: Record<string, unknown>,
  context: { photos: number; documents: { type: string; status: string }[]; isEdit: boolean },
  now = new Date(),
): Flag[] {
  const flags: Flag[] = [];
  const text = textOf(draft);
  const age = ageOf(draft.dateOfBirth, now);
  const name = typeof draft.fullName === 'string' ? draft.fullName.trim() : '';

  // The same ages as `minAgeFor` in functions/src/rules.ts.
  const least = draft.gender === 'male' ? 21 : 18;
  if (age !== null && age < 18) flags.push({ level: 'danger', text: `Under 18 (${age}). Must be rejected.` });
  else if (age !== null && age < least) flags.push({ level: 'danger', text: `A groom under 21 (${age}). Must be rejected.` });
  else if (age !== null && age < least + 3) flags.push({ level: 'warn', text: `Young: ${age} years old. Check the ID carefully.` });
  else if (age !== null && age > 70) flags.push({ level: 'warn', text: `Age ${age} looks unlikely. Check the date of birth.` });
  if (PHONE.test(text)) flags.push({ level: 'danger', text: 'A phone number is written in their text. Contact goes through requests only.' });
  if (CONTACT.test(text)) flags.push({ level: 'danger', text: 'Links, emails or social handles in their text. A common way to move people off the app.' });
  if (MONEY.test(text)) flags.push({ level: 'warn', text: 'Mentions money, loans or investing. A common scam pattern.' });
  if (!name) flags.push({ level: 'danger', text: 'No name.' });
  // Only Latin letters have capitals, so names in Urdu or Hindi script are never "all capitals".
  else if (NAME_ODD.test(name) || (/[A-Z]{2}/.test(name) && name === name.toUpperCase()) || name.split(/\s+/).length === 1) {
    flags.push({ level: 'warn', text: 'The name looks unusual: one word, all capitals, or symbols. Compare it with the ID.' });
  }
  if (context.photos === 0) flags.push({ level: 'danger', text: 'No photos.' });
  const id = context.documents.find((d) => d.type === 'name-proof');
  if (!id) flags.push({ level: 'warn', text: 'No government ID uploaded.' });
  else if (id.status === 'rejected') flags.push({ level: 'warn', text: 'Their government ID was rejected before.' });
  if (!context.isEdit && !context.documents.some((d) => d.type === 'live-photo')) flags.push({ level: 'warn', text: 'No live photo.' });
  if (draft.managedBy === 'family' && !draft.subjectPhone) {
    flags.push({ level: 'warn', text: 'Made by family, without the person\'s own phone number.' });
  }
  const about = typeof draft.aboutMe === 'string' ? draft.aboutMe.trim() : '';
  if (about.length > 0 && about.length < 30) flags.push({ level: 'info', text: 'Very short "About me".' });
  if (context.isEdit) flags.push({ level: 'info', text: 'An edit to a live profile. The current version stays live until you decide.' });
  return flags;
}
