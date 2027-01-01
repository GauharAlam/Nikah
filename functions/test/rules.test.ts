import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import sharp from 'sharp';
import { blurPathOf, blurred } from '../src/photos';
import * as r from '../src/rules';

const all: r.ProposalStatus[] = ['pending', 'accepted', 'declined', 'withdrawn', 'expired'];
const now = new Date('2026-11-01T12:00:00Z');

test('only pending can move, and only to a terminal status', () => {
  for (const f of all) for (const t of all) {
    assert.equal(r.canTransition(f, t), f === 'pending' && t !== 'pending', `${f}->${t}`);
  }
});

test('only the recipient answers and only the sender withdraws', () => {
  const p = { from: 'a', to: 'b' };
  assert.equal(r.actorAllowed('b', p, 'accepted'), true);
  assert.equal(r.actorAllowed('a', p, 'accepted'), false);
  assert.equal(r.actorAllowed('b', p, 'declined'), true);
  assert.equal(r.actorAllowed('a', p, 'declined'), false);
  assert.equal(r.actorAllowed('a', p, 'withdrawn'), true);
  assert.equal(r.actorAllowed('b', p, 'withdrawn'), false);
  assert.equal(r.actorAllowed('a', p, 'expired'), false);
});

test('pair ids do not depend on order', () => {
  assert.equal(r.pairId('b', 'a'), r.pairId('a', 'b'));
});

test('a counter from another day counts as zero', () => {
  assert.equal(r.countFor('2026-10-31', 5, r.dayKey(now)), 0);
  assert.equal(r.countFor('2026-11-01', 3, r.dayKey(now)), 3);
  assert.equal(r.countFor(undefined, undefined, r.dayKey(now)), 0);
});

test('age is computed against the birthday', () => {
  assert.equal(r.ageOn(Date.UTC(2008, 10, 1), now), 18);
  assert.equal(r.ageOn(Date.UTC(2008, 10, 2), now), 17);
});

const good: r.Draft = {
  fullName: 'A', gender: 'male', maritalStatus: 'Never married', marriageReadiness: 'Ready within 1 year',
  homeCity: 'Delhi', caste: 'Ansari', height: `5'10"`, almaMaters: ['AMU'],
  qualification: 'B.Tech', qualificationGraduate: true, profession: 'Engineer',
  dateOfBirth: Date.UTC(1998, 0, 1), photos: ['p'], intentConfirmed: true, dataConsent: true,
};

test('a complete draft has no problems', () => {
  assert.deepEqual(r.draftProblems(good, r.DEFAULT_LIMITS, now), []);
});

test('under-18, non-graduate, photo-less and missing fields are refused', () => {
  const p = (d: Partial<r.Draft>) => r.draftProblems({ ...good, ...d }, r.DEFAULT_LIMITS, now);
  assert.ok(p({ gender: 'female', dateOfBirth: Date.UTC(2010, 0, 1) }).some((x) => x.includes('18')));
  assert.ok(p({ qualificationGraduate: false }).some((x) => x.includes('graduates')));
  assert.ok(p({ photos: [] }).some((x) => x.includes('photo')));
  assert.ok(p({ almaMaters: [] }).some((x) => x.includes('Alma')));
  assert.ok(p({ gender: 'other' }).some((x) => x.includes('Gender')));
});

test('premium filters are stripped for free members', () => {
  const f: r.Filters = { minAge: 25, caste: 'Syed', education: 'MBA', profession: 'Doctor', location: 'Delhi' };
  assert.deepEqual(r.allowedFilters(f, false), { minAge: 25, caste: 'Syed' });
  assert.deepEqual(r.allowedFilters(f, true), f);
});

const card: r.Card = { age: 27, maritalStatus: 'Never married', caste: 'Syed', university: 'Aligarh Muslim University',
  education: 'MBA', profession: 'Doctor', location: 'Okhla, Delhi' };

test('filters combine', () => {
  assert.equal(r.matchesFilters(card, { minAge: 21, maxAge: 30, caste: 'Syed', location: 'delhi' }), true);
  assert.equal(r.matchesFilters(card, { minAge: 28 }), false);
  assert.equal(r.matchesFilters(card, { caste: 'Khan' }), false);
  assert.equal(r.matchesFilters(card, { caste: r.ANY, marital: undefined } as r.Filters), true);
});

test('blocked, matched, proposed and hidden profiles leave discovery', () => {
  const base = { blocked: false, hasProposal: false, matched: false };
  const t = now.getTime();
  assert.equal(r.visibleInDiscovery(base, t), true);
  assert.equal(r.visibleInDiscovery({ ...base, blocked: true }, t), false);
  assert.equal(r.visibleInDiscovery({ ...base, matched: true }, t), false);
  assert.equal(r.visibleInDiscovery({ ...base, hasProposal: true }, t), false);
  assert.equal(r.visibleInDiscovery({ ...base, hiddenUntil: t + 1 }, t), false);
  assert.equal(r.visibleInDiscovery({ ...base, hiddenUntil: t - 1 }, t), true);
});

test('numbers can be asked for only while matched after an accepted proposal', () => {
  assert.equal(r.matchAllowsContact('active'), true);
  for (const status of ['waiting', 'closed', 'lapsed', 'blocked', undefined]) {
    assert.equal(r.matchAllowsContact(status), false, String(status));
  }
});

test('only a withdrawn proposal lets the two people see each other again', () => {
  assert.equal(r.proposalHidesFromDiscovery('withdrawn'), false);
  for (const status of ['pending', 'accepted', 'declined', 'expired', undefined]) {
    assert.equal(r.proposalHidesFromDiscovery(status), true, String(status));
  }
});

test('intent and consent are required, and family profiles need the person\'s agreement', () => {
  const p = (d: Partial<r.Draft>) => r.draftProblems({ ...good, ...d }, r.DEFAULT_LIMITS, now);
  assert.ok(p({ intentConfirmed: false }).some((x) => x.includes('marriage')));
  assert.ok(p({ dataConsent: false }).some((x) => x.includes('Agree')));
  assert.ok(p({ managedBy: 'family' }).some((x) => x.includes('agreed')));
  assert.ok(p({ managedBy: 'family', candidateConsent: true }).some((x) => x.includes('phone')));
  assert.deepEqual(p({ managedBy: 'family', candidateConsent: true, subjectPhone: '+919000000000' }), []);
});

test('caste is optional, and the graduate rule is a setting', () => {
  assert.deepEqual(r.draftProblems({ ...good, caste: undefined }, r.DEFAULT_LIMITS, now), []);
  const open = { ...r.DEFAULT_LIMITS, graduatesOnly: false };
  assert.deepEqual(r.draftProblems({ ...good, qualificationGraduate: false }, open, now), []);
});

test('private photos reach only a match, and hidden caste reaches nobody', () => {
  const c = { photos: ['a'], caste: 'Syed', photoPrivacy: 'matches', showCaste: false };
  assert.deepEqual(r.redactCard(c, false).photos, []);
  assert.equal(r.redactCard(c, false).photosHidden, true, 'masked, but no blurred copy yet: no photo at all');
  assert.equal(r.redactCard(c, false).photosMasked, false);
  assert.deepEqual(r.redactCard(c, true).photos, ['a']);
  assert.equal(r.redactCard(c, true).caste, '');
  assert.equal('photoPrivacy' in r.redactCard(c, true), false);
  assert.deepEqual(r.redactCard({ photos: ['a'], photoPrivacy: 'everyone' }, false).photos, ['a']);
});

test('a masked profile shows blurred copies until a match, never the clear photos', () => {
  const c = { photos: ['a', 'b'], blurPaths: ['a-blur', 'b-blur'], photoPrivacy: 'matches' };
  const stranger = r.redactCard(c, false);
  assert.deepEqual(stranger.photos, ['a-blur', 'b-blur']);
  assert.equal(stranger.photosMasked, true);
  assert.equal(stranger.photosHidden, false);
  assert.equal('blurPaths' in stranger, false, 'where the copies are stays on the server');
  const match = r.redactCard(c, true);
  assert.deepEqual(match.photos, ['a', 'b']);
  assert.equal(match.photosMasked, false);
  // Copies for older photos only: hidden, rather than a mix.
  assert.deepEqual(r.redactCard({ ...c, blurPaths: ['a-blur'] }, false).photos, []);
  // Not masked: the clear photos, for everyone.
  assert.deepEqual(r.redactCard({ ...c, photoPrivacy: 'everyone' }, false).photos, ['a', 'b']);
});

test('the blurred copy is small, soft and next to the photo', async () => {
  assert.equal(blurPathOf('published/u1/3-0.jpg'), 'published/u1/3-0-blur.jpg');
  // A sharp black and white chequerboard: a blur must leave no hard edge.
  const size = 400;
  const pixels = Buffer.alloc(size * size * 3);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    pixels.fill(((x >> 3) + (y >> 3)) % 2 === 0 ? 0 : 255, (y * size + x) * 3, (y * size + x) * 3 + 3);
  }
  const photo = await sharp(pixels, { raw: { width: size, height: size, channels: 3 } }).jpeg().toBuffer();
  const out = await blurred(photo);
  const meta = await sharp(out).metadata();
  assert.equal(meta.format, 'jpeg');
  assert.equal(meta.width, 480);
  const { data } = await sharp(out).greyscale().raw().toBuffer({ resolveWithObject: true });
  let low = 255;
  let high = 0;
  for (const v of data) { low = Math.min(low, v); high = Math.max(high, v); }
  assert.ok(high - low < 40, `no black or white edge survives (${low} to ${high})`);
});

test('every member gives a school of thought, from the list', () => {
  assert.deepEqual(r.MADHABS, ['Hanafi', "Shafi'i", 'Maliki', 'Hanbali', 'Salafi', 'None']);
  for (const m of r.MADHABS) assert.equal(r.madhabProblem({ madhab: m }), null, m);
  assert.equal(r.madhabProblem({}), 'School of thought is required');
  assert.equal(r.madhabProblem({ madhab: '' }), 'School of thought is required');
  assert.equal(r.madhabProblem({ madhab: 'Sufi' }), 'Choose a school of thought from the list');
  assert.equal(r.DRAFT_TEXT.madhab, 200, 'saved like the other short answers');
  assert.ok(r.holdReasons({ fullName: 'Sara', madhab: 'call 98765 43210' }).includes('A phone number in their text'));
});

test('the monthly allowance renews, and bought credits are counted once', () => {
  const lim = { ...r.DEFAULT_LIMITS, monthlyContactCredits: 30 };
  assert.equal(r.availableContactCredits({}, lim, '2026-11'), 30);
  assert.equal(r.availableContactCredits({ creditMonth: '2026-11', creditsSpent: 30, purchasedCredits: 5 }, lim, '2026-11'), 5);
  // A new month restores the allowance only. The wallet is whatever was left.
  assert.equal(r.availableContactCredits({ creditMonth: '2026-11', creditsSpent: 30, purchasedCredits: 0 }, lim, '2026-12'), 30);
  assert.equal(r.availableContactCredits({ creditMonth: '2026-11', creditsSpent: 40, purchasedCredits: -5 }, lim, '2026-11'), 0);
});

test('Premium members get their own, larger monthly allowance', () => {
  const lim = { ...r.DEFAULT_LIMITS, monthlyContactCredits: 30, premiumMonthlyContactCredits: 60 };
  assert.equal(r.DEFAULT_LIMITS.premiumMonthlyContactCredits, 60);
  assert.equal(r.monthlyAllowance(lim, false), 30);
  assert.equal(r.monthlyAllowance(lim, true), 60);
  assert.equal(r.availableContactCredits({ creditMonth: '2026-11', creditsSpent: 30 }, lim, '2026-11', true), 30);
  assert.deepEqual(r.spendContactCredit({ creditMonth: '2026-11', creditsSpent: 30 }, lim, '2026-11', true),
    { source: 'monthly', update: { creditMonth: '2026-11', creditsSpent: 31 } });
  assert.equal(r.spendContactCredit({ creditMonth: '2026-11', creditsSpent: 30 }, lim, '2026-11', false), null);
  // A Premium setting set lower by mistake never gives Premium less than free.
  assert.equal(r.monthlyAllowance({ ...lim, premiumMonthlyContactCredits: 10 }, true), 30);
  assert.deepEqual(r.LIMIT_RULES.premiumMonthlyContactCredits, { kind: 'int', min: 0, max: 1000 });
});

test('the wallet history shows each credit once, newest first', () => {
  const entries = r.walletEntries(
    [
      { at: 10, delta: 5, reason: 'purchase', kind: 'credits' },
      { at: 20, delta: 5, reason: 'purchase', kind: 'dailyIntroBoost' },
      { at: 30, delta: -1, reason: 'contact_request' },
      { at: 40, delta: 2, reason: 'invite_reward' },
      { at: 50, delta: 3, reason: 'admin_grant' },
      { at: 60, delta: -5, reason: 'refund', kind: 'credits' },
    ],
    [
      { at: 30, to: 'sara', status: 'declined', creditSource: 'purchased', respondedAt: 35 },
      { at: 70, to: 'hiba', status: 'pending', creditSource: 'monthly' },
      { at: 80, to: 'amna', status: 'expired', creditSource: 'monthly', refunded: true, refundedAt: 90 },
      { at: 85, to: 'zara', status: 'expired', creditSource: 'monthly' },
    ],
  );
  assert.deepEqual(entries.map((e) => [e.at, e.kind, e.delta, e.bucket]), [
    [90, 'contact_refund', 1, 'monthly'],
    [85, 'contact_request', -1, 'monthly'],
    [80, 'contact_request', -1, 'monthly'],
    [70, 'contact_request', -1, 'monthly'],
    [60, 'store_refund', -5, 'wallet'],
    [50, 'team_gift', 3, 'wallet'],
    [40, 'invite_reward', 2, 'wallet'],
    [35, 'contact_refund', 1, 'wallet'],
    [30, 'contact_request', -1, 'wallet'],
    [10, 'bought', 5, 'wallet'],
  ], 'boosts and the ledger copy of a request are left out; an unmarked monthly refund is not guessed');
  assert.equal(entries.find((e) => e.at === 70)?.otherId, 'hiba');
  assert.equal(r.walletEntries([], Array.from({ length: 80 }, (_, i) => ({ at: i, to: 'x', status: 'pending' }))).length, 60);
});

test('the personality quiz scores two scales into one of four types', () => {
  assert.equal(r.PERSONALITY_SCALES.length, 8);
  assert.deepEqual(r.scorePersonality([0, 0, 0, 0, 0, 0, 0, 0]).result, { type: 'organiser', e: 8, p: 8 });
  assert.deepEqual(r.scorePersonality([0, 3, 0, 3, 0, 3, 0, 3]).result, { type: 'spirited', e: 8, p: -8 });
  assert.deepEqual(r.scorePersonality([3, 0, 3, 0, 3, 0, 3, 0]).result, { type: 'planner', e: -8, p: 8 });
  assert.deepEqual(r.scorePersonality([3, 3, 3, 3, 3, 3, 3, 3]).result, { type: 'dreamer', e: -8, p: -8 });
  assert.deepEqual(r.scorePersonality([1, 2, 2, 1, 1, 2, 2, 1]).result, { type: 'organiser', e: 0, p: 0 }, 'even counts as the first side');
  assert.ok(r.scorePersonality([0, 0, 0]).problem);
  assert.ok(r.scorePersonality([0, 0, 0, 0, 0, 0, 0, 4]).problem);
  assert.ok(r.scorePersonality([0, 0, 0, 0, 0, 0, 0, 1.5]).problem);
  assert.ok(r.scorePersonality('all').problem);
});

test('a credit is taken from the allowance first, then the wallet', () => {
  const lim = { ...r.DEFAULT_LIMITS, monthlyContactCredits: 2 };
  assert.deepEqual(r.spendContactCredit({ purchasedCredits: 5 }, lim, '2026-11'),
    { source: 'monthly', update: { creditMonth: '2026-11', creditsSpent: 1 } });
  assert.deepEqual(r.spendContactCredit({ creditMonth: '2026-10', creditsSpent: 2 }, lim, '2026-11'),
    { source: 'monthly', update: { creditMonth: '2026-11', creditsSpent: 1 } });
  assert.deepEqual(r.spendContactCredit({ creditMonth: '2026-11', creditsSpent: 2, purchasedCredits: 5 }, lim, '2026-11'),
    { source: 'purchased', update: { purchasedCredits: 4 } });
  assert.equal(r.spendContactCredit({ creditMonth: '2026-11', creditsSpent: 2 }, lim, '2026-11'), null);
  assert.equal(r.spendContactCredit({ creditMonth: '2026-11', creditsSpent: 2, purchasedCredits: -1 }, lim, '2026-11'), null);
});

test('buying five credits gives five, not five every month', () => {
  const lim = { ...r.DEFAULT_LIMITS, monthlyContactCredits: 1 };
  let account: r.CreditAccount = { purchasedCredits: 5 };
  const spendAll = (month: string) => {
    let n = 0;
    for (let s = r.spendContactCredit(account, lim, month); s; s = r.spendContactCredit(account, lim, month)) {
      account = { ...account, ...s.update };
      n++;
    }
    return n;
  };
  assert.equal(spendAll('2026-11'), 6);
  assert.equal(spendAll('2026-12'), 1);
});

test('a refund goes back to the bucket the credit came from', () => {
  const used = { creditMonth: '2026-11', creditsSpent: 3, purchasedCredits: 1 };
  assert.deepEqual(r.refundContactCredit(used, '2026-11', 'monthly'), { creditsSpent: 2 });
  assert.deepEqual(r.refundContactCredit(used, '2026-11', 'purchased'), { purchasedCredits: 2 });
  // A wallet credit comes back in any month; a lapsed monthly one does not.
  assert.deepEqual(r.refundContactCredit(used, '2026-10', 'purchased'), { purchasedCredits: 2 });
  assert.equal(r.refundContactCredit(used, '2026-10', 'monthly'), null);
  assert.deepEqual(r.refundContactCredit({ creditMonth: '2026-11', creditsSpent: 0 }, '2026-11', 'monthly'), { creditsSpent: 0 });
  // Requests made before sources were recorded were always monthly.
  assert.deepEqual(r.refundContactCredit(used, '2026-11', undefined), { creditsSpent: 2 });
  assert.equal(r.refundContactCredit(used, undefined, undefined), null);
});

test('holds need enough different reporters', () => {
  assert.equal(r.shouldHold(2, r.DEFAULT_LIMITS), false);
  assert.equal(r.shouldHold(3, r.DEFAULT_LIMITS), true);
});

test('stale profiles leave discovery', () => {
  const base = { blocked: false, hasProposal: false, matched: false, staleDays: 45 };
  const t = now.getTime();
  assert.equal(r.visibleInDiscovery({ ...base, lastActiveAt: t - 46 * 86400000 }, t), false);
  assert.equal(r.visibleInDiscovery({ ...base, lastActiveAt: t - 44 * 86400000 }, t), true);
});

test('only a man and a woman are compatible', () => {
  assert.equal(r.gendersCompatible('male', 'female'), true);
  assert.equal(r.gendersCompatible('female', 'male'), true);
  assert.equal(r.gendersCompatible('male', 'male'), false);
  assert.equal(r.gendersCompatible('female', 'female'), false);
  assert.equal(r.gendersCompatible(undefined, 'female'), false);
});

test('free views count by the chosen window', () => {
  assert.equal(r.windowKey('total', now), 'total');
  assert.equal(r.windowKey('day', now), '2026-11-01');
  assert.equal(r.windowKey('month', now), '2026-11');
  assert.equal(r.DEFAULT_LIMITS.freeProfileLimit, 15);
});

test('views left never goes below zero', () => {
  assert.equal(r.viewsLeft(15, 10), 5);
  assert.equal(r.viewsLeft(15, 15), 0);
  assert.equal(r.viewsLeft(15, 40), 0);
});

test('codes are readable and validated', () => {
  let i = 0;
  const code = r.makeCode(() => (i++ % 10) / 10);
  assert.equal(code.length, 6);
  assert.equal(/[01IO]/.test(code), false);
  assert.equal(r.normalizeCode(' abc234 '), 'ABC234');
  assert.equal(r.normalizeCode('short'), null);
  assert.equal(r.normalizeCode(7), null);
});

test('invite rewards stop at the cap', () => {
  assert.equal(r.inviteReward(0, r.DEFAULT_LIMITS), 2);
  assert.equal(r.inviteReward(9, r.DEFAULT_LIMITS), 1);
  assert.equal(r.inviteReward(10, r.DEFAULT_LIMITS), 0);
});

test('match score rises with shared details and stays bounded', () => {
  const me = { age: 28, location: 'Delhi', country: 'India', sect: 'Sunni', marriageReadiness: 'Ready within 1 year', maritalStatus: 'Never married', partnerCaste: 'Syed' };
  const same = { ...me, caste: 'Syed' };
  assert.equal(r.matchScore({}, {}), 40);
  assert.ok(r.matchScore(me, same) > r.matchScore(me, { age: 45, location: 'London' }));
  assert.ok(r.matchScore(me, same) <= 98);
  assert.ok(r.matchScore(me, { country: 'India' }) > r.matchScore(me, {}));
});

test('match score weighs deen, stage of life, place, education, family and language', () => {
  const full = {
    age: 27, location: 'Lucknow, Uttar Pradesh', country: 'India', sect: 'Sunni', prayer: 'Five times a day',
    practices: ['Fasting', 'Quran'], marriageReadiness: 'Within a year', maritalStatus: 'Never married', children: 'None',
    education: 'M.Tech', profession: 'Engineer', familyValues: 'Traditional', familyType: 'Joint', language: 'Urdu',
    partnerCaste: 'Ansari', caste: 'Ansari',
  };
  assert.equal(r.matchScore(full, full), 98);
  // The same state counts for less than the same town, and more than the same country.
  const town = r.matchScore({ location: 'Lucknow, Uttar Pradesh' }, { location: 'lucknow, Uttar Pradesh' });
  const state = r.matchScore({ location: 'Lucknow, Uttar Pradesh' }, { location: 'Kanpur, Uttar Pradesh' });
  const country = r.matchScore({ location: 'Lucknow, Uttar Pradesh', country: 'India' }, { location: 'Pune, Maharashtra', country: 'India' });
  assert.ok(town > state && state > country && country > 40);
  assert.ok(r.matchScore({ sect: 'Sunni', prayer: 'Often' }, { sect: 'Sunni', prayer: 'Often' })
    > r.matchScore({ sect: 'Sunni' }, { sect: 'Sunni' }));
  assert.ok(r.matchScore({ age: 27 }, { age: 30 }) > r.matchScore({ age: 27 }, { age: 34 }));
  assert.ok(r.matchScore({ age: 27 }, { age: 34 }) > r.matchScore({ age: 27 }, { age: 40 }));
});

test('the mutual score is the lower of the two directions', () => {
  const a = { partnerCaste: 'Syed', caste: 'Khan' };
  const b = { partnerCaste: 'Pathan', caste: 'Syed' };
  assert.ok(r.matchScore(a, b) > r.matchScore(b, a));
  assert.equal(r.mutualScore(a, b), r.matchScore(b, a));
  assert.equal(r.mutualScore(a, b), r.mutualScore(b, a));
});

test('degree levels', () => {
  assert.equal(r.degreeLevel('PhD'), 4);
  assert.equal(r.degreeLevel('M.Tech'), 3);
  assert.equal(r.degreeLevel('MBA'), 3);
  assert.equal(r.degreeLevel('MBBS'), 2);
  assert.equal(r.degreeLevel('B.Sc'), 2);
  assert.equal(r.degreeLevel('Diploma'), 1);
  assert.equal(r.degreeLevel('Matriculation'), 1);
  assert.equal(r.degreeLevel(''), 0);
  assert.equal(r.degreeLevel(undefined), 0);
});

test('attention: a flooded profile and one that lets proposals expire rank lower', () => {
  assert.equal(r.attentionAdjust({}), 0);
  assert.equal(r.attentionAdjust({ pendingIn: 4 }), 0);
  assert.equal(r.attentionAdjust({ pendingIn: 5 }), -4);
  assert.equal(r.attentionAdjust({ pendingIn: 12 }), -8);
  // Too few answers to judge.
  assert.equal(r.attentionAdjust({ expiredIn: 2 }), 0);
  assert.equal(r.attentionAdjust({ answeredIn: 0, expiredIn: 4 }), -10);
  assert.equal(r.attentionAdjust({ answeredIn: 3, expiredIn: 1 }), -3);
  // Declining is an answer.
  assert.equal(r.attentionAdjust({ answeredIn: 10 }), 0);
  assert.equal(r.attentionAdjust({ pendingIn: -3 }), 0);
});

test('a complete, checked profile ranks a little higher', () => {
  assert.equal(r.qualityBonus({}), 0);
  assert.equal(r.qualityBonus({ aboutMe: 'x'.repeat(40), photoCount: 2, verifiedDocs: ['name-proof'] }), 7);
  assert.equal(r.qualityBonus({ aboutMe: 'short', photoCount: 1, verifiedDocs: ['education-proof'] }), 0);
  const t = Date.UTC(2026, 0, 30);
  assert.equal(r.deckRank(70, { pendingIn: 10, photoCount: 2 }, t), 70 - 8 + 2);
});

test('diversify avoids three in a row from one town and keeps the rest in order', () => {
  const ids = (xs: { id: string }[]) => xs.map((x) => x.id).join('');
  const town = (id: string, city: string) => ({ id, city });
  const items = [town('a', 'delhi'), town('b', 'delhi'), town('c', 'delhi'), town('d', 'pune'), town('e', 'delhi')];
  assert.equal(ids(r.diversify(items, (x) => x.city)), 'abdce');
  // Nobody from elsewhere nearby: the order stays.
  assert.equal(ids(r.diversify(items.slice(0, 3), (x) => x.city)), 'abc');
  // An unknown town is never grouped.
  assert.equal(ids(r.diversify([town('a', ''), town('b', ''), town('c', ''), town('d', 'x')], (x) => x.city)), 'abcd');
  assert.equal(r.diversify([], (x: string) => x).length, 0);
});

test('near fits: age a little outside the range, everything else as asked', () => {
  const prefs = { partnerMinAge: 25, partnerMaxAge: 30, partnerSects: ['Sunni'] };
  assert.ok(r.fitsLoosely(prefs, { age: 32, sect: 'Sunni' }));
  assert.ok(r.fitsLoosely(prefs, { age: 23, sect: 'Sunni' }));
  assert.ok(!r.fitsLoosely(prefs, { age: 33, sect: 'Sunni' }));
  assert.ok(!r.fitsLoosely(prefs, { age: 28, sect: 'Shia' }));
  const me = { prefs: {}, seen: { age: 29 } };
  assert.ok(r.nearlyCompatible(me, { prefs: {}, seen: { age: 31 } }) === false, 'a strict fit is not a near fit');
  assert.ok(r.nearlyCompatible({ prefs, seen: { age: 29 } }, { prefs: {}, seen: { age: 32, sect: 'Sunni' } }));
  // Their own range is never stretched.
  assert.ok(!r.nearlyCompatible({ prefs: {}, seen: { age: 29 } }, { prefs, seen: { age: 28, sect: 'Sunni' } }));
});

test('deck cursors carry the near-fit part', () => {
  assert.deepEqual(r.parseCursor('n1700.4', 0), { at: 1700, skip: 4, loose: true });
  assert.deepEqual(r.parseCursor('1700.4', 0), { at: 1700, skip: 4 });
  assert.equal(r.formatCursor({ at: 1700, skip: 4, loose: true }), 'n1700.4');
  assert.equal(r.formatCursor({ at: 1700, skip: 4 }), '1700.4');
  assert.equal(r.parseCursor('x1700.4', 0), null);
});

test('the real type of a file comes from its bytes', () => {
  const b = (...v: number[]) => new Uint8Array(v);
  assert.equal(r.sniffType(b(0xff, 0xd8, 0xff, 0xe0)), 'image/jpeg');
  assert.equal(r.sniffType(b(0x89, 0x50, 0x4e, 0x47)), 'image/png');
  assert.equal(r.sniffType(b(0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50)), 'image/webp');
  assert.equal(r.sniffType(b(0x25, 0x50, 0x44, 0x46)), 'application/pdf');
  assert.equal(r.sniffType(new TextEncoder().encode('<svg></svg>')), null);
  assert.equal(r.sniffType(b()), null);
});

test('stages and document states allow only the right moves', () => {
  assert.ok(r.canSubmit('draft') && r.canSubmit('rejected') && r.canSubmit('changes_requested'));
  assert.ok(!r.canSubmit('approved') && !r.canSubmit('submitted'));
  assert.ok(r.documentAwaitsReview('pending') && r.documentAwaitsReview('under_review'));
  assert.ok(!r.documentAwaitsReview('approved') && !r.documentAwaitsReview(undefined));
  assert.ok(!r.canUploadDocument('approved') && r.canUploadDocument('resubmission_required'));
});

test('a bride from 18 and a groom from 21, and the setting only raises it', () => {
  const born = (age: number) => Date.UTC(now.getUTCFullYear() - age, now.getUTCMonth(), now.getUTCDate());
  const check = (gender: string, age: number, minAge = 18) =>
    r.ageProblem({ gender, dateOfBirth: born(age) }, { ...r.DEFAULT_LIMITS, minAge }, now);
  assert.equal(check('female', 17), 'A bride must be at least 18');
  assert.equal(check('female', 18), null);
  assert.equal(check('male', 20), 'A groom must be at least 21');
  assert.equal(check('male', 21), null, 'on the birthday itself');
  assert.equal(check('male', 20, 16), 'A groom must be at least 21');
  assert.equal(check('female', 22, 23), 'A bride must be at least 23');
  assert.equal(check('male', 22, 23), 'A groom must be at least 23');
});

test('looking around: too young never, no date only while old apps may still open', () => {
  const lim = (minAppBuild: number) => ({ ...r.DEFAULT_LIMITS, minAppBuild });
  const young = { gender: 'male', dateOfBirth: Date.UTC(now.getUTCFullYear() - 19, 0, 1) };
  assert.match(r.lookAroundProblem(young, lim(0), now)!, /at least 21/);
  assert.equal(r.lookAroundProblem({ gender: 'male' }, lim(r.DOB_FIRST_BUILD - 1), now), null);
  assert.equal(r.lookAroundProblem({ gender: 'male' }, lim(r.DOB_FIRST_BUILD), now), 'Date of birth is required');
  assert.match(r.lookAroundProblem({ gender: 'male', dateOfBirth: NaN }, lim(0), now)!, /required/);
});

test('eligibility is configurable but never below 18', () => {
  const d = { maritalStatus: 'Divorced', dateOfBirth: Date.UTC(2006, 0, 1) };
  const now = new Date(Date.UTC(2023, 0, 2));
  assert.ok(r.draftProblems(d, { ...r.DEFAULT_LIMITS, minAge: 16 }, now).some((p) => p.includes('at least 18')));
  assert.ok(r.draftProblems(d, { ...r.DEFAULT_LIMITS, firstMarriageOnly: true }, now).some((p) => p.includes('first-time')));
  assert.ok(!r.draftProblems(d, r.DEFAULT_LIMITS, now).some((p) => p.includes('first-time')));
});

test('one visibility rule decides who may be served a card', () => {
  const base = { live: true, activeMatch: false, blocked: false, oppositeGender: true };
  assert.ok(r.canViewProfile(base));
  assert.ok(!r.canViewProfile({ ...base, live: false }));
  assert.ok(r.canViewProfile({ ...base, live: false, activeMatch: true }));
  assert.ok(!r.canViewProfile({ ...base, blocked: true, activeMatch: true }));
  assert.ok(!r.canViewProfile({ ...base, oppositeGender: false }));
});

test('page sizes are bounded and junk is refused', () => {
  assert.equal(r.pageSize(undefined), r.DEFAULT_PAGE);
  assert.equal(r.pageSize(500), r.MAX_PAGE);
  assert.equal(r.pageSize(NaN), null);
  assert.equal(r.pageSize('5'), null);
  assert.equal(r.pageSize(0), null);
});

test('nearby compares cities, never anything finer', () => {
  assert.equal(r.cityOf('Delhi, Delhi'), 'delhi');
  assert.equal(r.cityOf(undefined), '');
});

test('family permissions name only features that exist', () => {
  assert.ok(r.validPermissions(['view_shortlist', 'manage_proposals']));
  // Chats only when the member grants it; it is never given by default.
  assert.ok(r.validPermissions(['read_chats']));
  assert.ok(!r.DEFAULT_FAMILY_PERMISSIONS.includes('read_chats'));
  assert.ok(!r.validPermissions(['read_documents']));
  assert.ok(!r.validPermissions('view_profile'));
  assert.ok(!r.FAMILY_PERMISSIONS.some((p) => /document|contact|phone|email/.test(p)));
});

test('deletion needs a recent sign-in', () => {
  const now = Date.now();
  assert.ok(r.recentlySignedIn(now - 60000, now));
  assert.ok(!r.recentlySignedIn(now - r.RECENT_SIGN_IN_MS - 1, now));
});

test('photos reach a viewer only as their privacy allows', () => {
  assert.deepEqual(r.visiblePhotos(['a'], 'everyone', false), ['a']);
  assert.deepEqual(r.visiblePhotos(['a'], 'matches', false), []);
  assert.deepEqual(r.visiblePhotos(['a'], 'matches', true), ['a']);
  assert.deepEqual(r.visiblePhotos(['a'], 'matches', false, ['a-blur']), ['a-blur']);
  assert.deepEqual(r.visiblePhotos(['a'], 'matches', true, ['a-blur']), ['a']);
  assert.deepEqual(r.visiblePhotos(undefined, 'everyone', true), []);
});

test('a store record grants only what it says, while it is active', () => {
  const v = { transactionId: 't', productId: 'p', state: 'active' as const, expiresAt: 2000 };
  assert.equal(r.purchaseProblem('p', v, 1000), null);
  assert.ok(r.purchaseProblem('q', v, 1000)?.includes('different product'));
  assert.ok(r.purchaseProblem('p', v, 3000)?.includes('expired'));
  assert.ok(r.purchaseProblem('p', { ...v, state: 'pending' }, 1000)?.includes('not active'));
  assert.ok(r.purchaseProblem('p', { ...v, state: 'refunded' }, 1000)?.includes('not active'));
  assert.ok(r.purchaseProblem('p', null, 1000)?.includes('could not'));
});

test('push preferences never silence account notices', () => {
  assert.ok(r.wantsPush(undefined, 'message'));
  assert.ok(!r.wantsPush({ messages: false }, 'message'));
  assert.ok(r.wantsPush({ messages: false }, 'proposal'));
  assert.ok(r.wantsPush({ messages: false, proposals: false }, 'review'));
});

test('a boost raises its own limit, for its own period only', () => {
  const lim = r.DEFAULT_LIMITS;
  const now = new Date('2026-11-12T10:00:00Z');
  const products = r.DEFAULT_PRODUCTS;

  const daily = r.grantBoost({}, products.nikah_daily_intro_boost, lim, now)!;
  assert.deepEqual(daily, { bonusProposalDay: '2026-11-12', bonusProposalsToday: 5 });
  assert.equal(r.proposalAllowance(lim, daily, '2026-11-12'), 10);
  assert.equal(r.proposalAllowance(lim, daily, '2026-11-13'), 5, 'gone the next day');
  assert.equal(r.grantBoost(daily, products.nikah_daily_intro_boost, lim, now)!.bonusProposalsToday, 10, 'a second one adds');
  assert.equal(r.grantBoost(daily, products.nikah_daily_intro_boost, lim, new Date('2026-11-13T01:00:00Z'))!.bonusProposalsToday, 5);

  const pending = r.grantBoost({}, products.nikah_pending_limit_boost, lim, now)!;
  assert.equal(r.pendingAllowance(lim, pending, now.getTime()), 25);
  assert.equal(r.pendingAllowance(lim, pending, now.getTime() + 29 * 86400000), 25);
  assert.equal(r.pendingAllowance(lim, pending, now.getTime() + 31 * 86400000), 15, 'gone after 30 days');

  const views = r.grantBoost({}, products.nikah_unlock_profile, lim, now)!;
  assert.deepEqual(views, { bonusViewKey: 'total', bonusProfileViews: 5 });
  assert.equal(r.profileViewAllowance(lim, views, 'total'), 20);
  const monthly = { ...lim, freeProfileWindow: 'month' as const };
  const bought = r.grantBoost({}, products.nikah_unlock_profile, monthly, now)!;
  assert.equal(r.profileViewAllowance(monthly, bought, '2026-11'), 20);
  assert.equal(r.profileViewAllowance(monthly, bought, '2026-12'), 15, 'a monthly window starts again');

  assert.equal(r.grantBoost({}, products.nikah_monthly, lim, now), null);
  assert.equal(r.grantBoost({}, products.nikah_credits_small, lim, now), null);
});

test('a refunded boost is taken back while it is still running, and never below zero', () => {
  const lim = r.DEFAULT_LIMITS;
  const now = new Date('2026-11-12T10:00:00Z');
  const p = r.DEFAULT_PRODUCTS;
  assert.deepEqual(r.revokeBoost({ bonusProposalDay: '2026-11-12', bonusProposalsToday: 10 }, p.nikah_daily_intro_boost, lim, now),
    { bonusProposalsToday: 5 });
  assert.equal(r.revokeBoost({ bonusProposalDay: '2026-11-11', bonusProposalsToday: 5 }, p.nikah_daily_intro_boost, lim, now), null);
  assert.deepEqual(r.revokeBoost({ bonusPendingLimit: 4, bonusPendingUntil: now.getTime() + 1000 }, p.nikah_pending_limit_boost, lim, now),
    { bonusPendingLimit: 0 });
  assert.equal(r.revokeBoost({ bonusPendingLimit: 10, bonusPendingUntil: now.getTime() - 1 }, p.nikah_pending_limit_boost, lim, now), null);
  assert.deepEqual(r.revokeBoost({ bonusViewKey: 'total', bonusProfileViews: 5 }, p.nikah_unlock_profile, lim, now),
    { bonusProfileViews: 0 });
});

test('a push is written in the member\'s language, and falls back to English', () => {
  assert.equal(r.localizePush('New proposal', 'hi'), 'नया प्रस्ताव');
  assert.equal(r.localizePush('New proposal', 'hinglish'), 'Naya proposal');
  assert.equal(r.localizePush('New proposal', 'en'), 'New proposal');
  assert.equal(r.localizePush('New proposal', undefined), 'New proposal');
  assert.equal(r.localizePush('New proposal', 'fr'), 'New proposal');
  // A reviewer's own words are never in the table, so they pass through.
  assert.equal(r.localizePush('Please replace the second photo.', 'hi'), 'Please replace the second photo.');
});

test('every notification the server sends has a translation', () => {
  const fs = require('node:fs') as typeof import('node:fs');
  const path = require('node:path') as typeof import('node:path');
  const dir = path.join(__dirname, '..', '..', 'src');
  const titles = new Set<string>();
  for (const file of fs.readdirSync(dir)) {
    const text = fs.readFileSync(path.join(dir, file), 'utf8');
    // notify(writer, uid, 'type', <title>, ...), where the title is one string or a `? :` of two.
    const call = /notify\(\s*\w+,\s*[^,]+,\s*'\w+',\s*((?:[^,'?]+\?\s*)?'[^']*'(?:\s*:\s*'[^']*')?)/g;
    for (const found of text.matchAll(call)) {
      for (const piece of found[1].matchAll(/'([^']+)'/g)) titles.add(piece[1]);
    }
  }
  assert.ok(titles.size >= 15, `found ${titles.size} titles`);
  for (const title of titles) assert.ok(r.PUSH_TEXT[title], `no translation for "${title}"`);
  for (const text of ['New message', 'You have a new message.', 'Open the app to see more.']) assert.ok(r.PUSH_TEXT[text], text);
});

test('a meeting slot must be a real, near, future time', () => {
  const now = Date.UTC(2026, 10, 12);
  const ok = { at: now + 86400000, mode: 'video', notes: 'After Asr' };
  assert.equal(r.meetingProblem(ok, now), null);
  assert.equal(r.meetingProblem({ ...ok, notes: undefined }, now), null);
  assert.ok(r.meetingProblem({ ...ok, at: now - 1 }, now));
  assert.ok(r.meetingProblem({ ...ok, at: now + 91 * 86400000 }, now));
  assert.ok(r.meetingProblem({ ...ok, at: 'tomorrow' }, now));
  assert.ok(r.meetingProblem({ ...ok, mode: 'hologram' }, now));
  assert.ok(r.meetingProblem({ ...ok, notes: 'x'.repeat(301) }, now));
});

test('the note of a video call may hold one Google Meet link, and nothing else that leads out of the app', () => {
  const cases = JSON.parse(readFileSync('../test/fixtures/meeting_note_cases.json', 'utf8')) as Record<'fine' | 'refused', string[]>;
  for (const t of cases.fine) assert.equal(r.meetingNoteProblem('video', t), null, t);
  for (const t of cases.refused) assert.match(r.meetingNoteProblem('video', t) ?? '', /Only one Google Meet link/, t);
  // Only where there is a video call to join.
  for (const mode of ['audio', 'in_person'] as const) {
    assert.match(r.meetingNoteProblem(mode, 'https://meet.google.com/abc-defg-hij') ?? '', /cannot be written here/);
    assert.equal(r.meetingNoteProblem(mode, 'After Asr'), null);
  }
  assert.match(r.chatTextProblem('https://meet.google.com/abc-defg-hij') ?? '', /Links/, 'never in the chat');
});

test('only the person asked answers a meeting; the proposer may withdraw it', () => {
  const open = { proposedBy: 'a', status: 'proposed' as const };
  assert.equal(r.meetingTransition(open, 'b', 'accept'), 'accepted');
  assert.equal(r.meetingTransition(open, 'b', 'decline'), 'declined');
  assert.equal(r.meetingTransition(open, 'b', 'reschedule'), 'rescheduled');
  assert.equal(r.meetingTransition(open, 'b', 'cancel'), null);
  assert.equal(r.meetingTransition(open, 'a', 'accept'), null, 'nobody accepts their own proposal');
  assert.equal(r.meetingTransition(open, 'a', 'reschedule'), null);
  assert.equal(r.meetingTransition(open, 'a', 'cancel'), 'cancelled');
  const agreed = { proposedBy: 'a', status: 'accepted' as const };
  assert.equal(r.meetingTransition(agreed, 'a', 'cancel'), 'cancelled');
  assert.equal(r.meetingTransition(agreed, 'b', 'cancel'), 'cancelled');
  assert.equal(r.meetingTransition(agreed, 'b', 'decline'), null);
  for (const status of ['declined', 'cancelled', 'rescheduled'] as const) {
    assert.equal(r.meetingTransition({ proposedBy: 'a', status }, 'b', 'accept'), null, status);
  }
});

test('a new project starts with the code\'s own limits and every product', () => {
  const config = r.initialAppConfig('com.gauharalam.nikah');
  assert.deepEqual(config.limits, r.DEFAULT_LIMITS);
  assert.deepEqual(Object.keys(config.products).sort(), [
    'nikah_credit_single', 'nikah_credits_small', 'nikah_daily_intro_boost', 'nikah_monthly',
    'nikah_pending_limit_boost', 'nikah_quarterly', 'nikah_unlock_profile', 'nikah_weekly',
  ]);
  assert.equal(config.policyVersion, r.POLICY_VERSION);
  // No price is ever stored: the store sets it.
  assert.ok(!JSON.stringify(config).match(/price|inr|₹/i));
  config.limits.proposalsPerDay = 99;
  assert.equal(r.DEFAULT_LIMITS.proposalsPerDay, 5, 'the defaults are copied, not shared');
  assert.throws(() => r.initialAppConfig('Nikah App'));
});

test('partner preferences keep valid values and name the bad ones', () => {
  const ok = r.parsePartnerPrefs({
    partnerMinAge: 24, partnerMaxAge: 30, partnerMaritalStatuses: ['Never married', 'Never married', 'No preference'],
    partnerSects: [], partnerCaste: ' Syed ', partnerCasteStrict: true, fullName: 'ignored',
  });
  assert.deepEqual(ok.problems, []);
  assert.deepEqual(ok.prefs, {
    partnerMinAge: 24, partnerMaxAge: 30, partnerMaritalStatuses: ['Never married'], partnerCaste: 'Syed', partnerCasteStrict: true,
  });
  assert.deepEqual(r.parsePartnerPrefs(undefined), { prefs: {}, problems: [] });
  assert.deepEqual(r.parsePartnerPrefs({ partnerMinAge: null, partnerCasteStrict: false }).prefs, {});

  const bad = r.parsePartnerPrefs({ partnerMinAge: 17, partnerMaxAge: 25.5, partnerSects: 'Sunni', partnerCasteStrict: 'yes' });
  assert.equal(bad.problems.length, 4);
  assert.deepEqual(bad.prefs, {});
  const flipped = r.parsePartnerPrefs({ partnerMinAge: 35, partnerMaxAge: 25 });
  assert.equal(flipped.problems.length, 1);
  assert.deepEqual(flipped.prefs, {});
  assert.equal(r.parsePartnerPrefs({ partnerSects: new Array(11).fill('Sunni') }).problems.length, 1);
});

test('a preference excludes people outside it, and unset means any', () => {
  const them: r.Seen = { age: 29, maritalStatus: 'Divorced', sect: 'Sunni', caste: 'Ansari' };
  assert.equal(r.fitsPrefs({}, them), true);
  assert.equal(r.fitsPrefs({ partnerMinAge: 25, partnerMaxAge: 29 }, them), true);
  assert.equal(r.fitsPrefs({ partnerMinAge: 30 }, them), false);
  assert.equal(r.fitsPrefs({ partnerMaxAge: 28 }, them), false);
  assert.equal(r.fitsPrefs({ partnerMaritalStatuses: ['Never married'] }, them), false);
  assert.equal(r.fitsPrefs({ partnerMaritalStatuses: ['Never married', 'Divorced'] }, them), true);
  assert.equal(r.fitsPrefs({ partnerSects: ['Shia'] }, them), false);
  assert.equal(r.fitsPrefs({ partnerSects: ['Sunni'] }, { ...them, sect: '' }), false);
});

test('caste is a soft preference unless the member makes it strict', () => {
  const them: r.Seen = { age: 29, caste: 'Ansari' };
  assert.equal(r.fitsPrefs({ partnerCaste: 'Syed' }, them), true);
  assert.equal(r.fitsPrefs({ partnerCaste: 'Syed', partnerCasteStrict: true }, them), false);
  assert.equal(r.fitsPrefs({ partnerCaste: 'Ansari', partnerCasteStrict: true }, them), true);
  // "Beyond Caste" and "No preference" are not a caste to insist on.
  assert.equal(r.fitsPrefs({ partnerCaste: 'Beyond Caste', partnerCasteStrict: true }, them), true);
  assert.equal(r.fitsPrefs({ partnerCaste: 'No preference', partnerCasteStrict: true }, them), true);
  // A hidden caste never passes a strict preference, so it cannot be inferred.
  const hidden = r.seenCaste({ caste: 'Syed', showCaste: false });
  assert.equal(hidden, '');
  assert.equal(r.fitsPrefs({ partnerCaste: 'Syed', partnerCasteStrict: true }, { age: 29, caste: hidden }), false);
});

test('partner states come first, or are the only ones shown when made strict', () => {
  const ok = r.parsePartnerPrefs({ partnerStates: ['Delhi', ' Bihar ', 'Delhi'], partnerStatesStrict: true });
  assert.deepEqual(ok, { prefs: { partnerStates: ['Delhi', 'Bihar'], partnerStatesStrict: true }, problems: [] });
  // "Only these states" without states means nothing.
  assert.deepEqual(r.parsePartnerPrefs({ partnerStatesStrict: true }).prefs, {});
  assert.equal(r.parsePartnerPrefs({ partnerStates: 'Delhi', partnerStatesStrict: 'yes' }).problems.length, 2);
  assert.equal(r.parsePartnerPrefs({ partnerStates: new Array(11).fill('Delhi') }).problems.length, 1);

  // From Bihar, living in Delhi: both states count.
  const them: r.Seen = { age: 29, states: ['Bihar', 'Delhi'] };
  assert.equal(r.inWantedState({ partnerStates: ['delhi'] }, them.states), true);
  assert.equal(r.inWantedState({ partnerStates: ['Kerala'] }, them.states), false);
  assert.equal(r.inWantedState({}, them.states), false);
  assert.equal(r.fitsPrefs({ partnerStates: ['Kerala'] }, them), true);
  assert.equal(r.fitsPrefs({ partnerStates: ['Kerala'], partnerStatesStrict: true }, them), false);
  assert.equal(r.fitsPrefs({ partnerStates: ['Kerala', 'Bihar'], partnerStatesStrict: true }, them), true);
  assert.equal(r.fitsPrefs({ partnerStates: ['Bihar'], partnerStatesStrict: true }, { age: 29 }), false);
  assert.equal(r.stateBonus({ partnerStates: ['Bihar'] }, them.states), r.PREFERRED_STATE_BONUS);
  assert.equal(r.stateBonus({ partnerStates: ['Goa'] }, them.states), 0);
  assert.equal(r.stateBonus(undefined, them.states), 0);
  // A wanted state outranks a newer, more active profile from elsewhere.
  assert.ok(r.PREFERRED_STATE_BONUS > 6 + 6);
});

test('matching is two-way', () => {
  const man = { prefs: { partnerMaxAge: 30 }, seen: { age: 45, maritalStatus: 'Divorced' } };
  const woman = { prefs: { partnerMaxAge: 35 }, seen: { age: 28, maritalStatus: 'Never married' } };
  // He wants her, but she asked for someone no older than 35.
  assert.equal(r.fitsPrefs(man.prefs, woman.seen), true);
  assert.equal(r.mutuallyCompatible(man, woman), false);
  assert.equal(r.mutuallyCompatible(woman, man), false);
  assert.equal(r.mutuallyCompatible({ ...man, seen: { ...man.seen, age: 33 } }, woman), true);
});

test('relaxed matching hides nobody over sect or marital status, and keeps the limits a member insists on', () => {
  const anyone = { prefs: {}, seen: { age: 27, maritalStatus: 'Never married' } };
  const man = (prefs: r.PartnerPrefs, age = 29) => ({ prefs, seen: { age, maritalStatus: 'Never married', sect: 'Sunni', caste: 'Ansari', states: ['Bihar'] } });
  // A new woman with no preferences and no sect sees everyone; those who asked for someone else come later.
  assert.deepEqual(r.deckStanding(anyone, man({}), true), { fit: 'fit', penalty: 0 });
  for (const prefs of [{ partnerSects: ['Sunni'] }, { partnerMaritalStatuses: ['Widowed'] }, { partnerMaxAge: 25 }]) {
    assert.deepEqual(r.deckStanding(anyone, man(prefs), true), { fit: 'fit', penalty: r.NOT_THEIR_PREFERENCE }, JSON.stringify(prefs));
    assert.equal(r.deckStanding(anyone, man(prefs), false), null, 'the switch brings the old rule back');
  }
  // Outside what the viewer asked for: shown, and marked.
  assert.deepEqual(r.deckStanding(man({ partnerSects: ['Sunni'] }), anyone, true), { fit: 'near', penalty: 0 });
  // Ages up to five years outside, on both sides.
  assert.ok(r.deckStanding(anyone, man({ partnerMaxAge: 22 }), true));
  assert.equal(r.deckStanding(anyone, man({ partnerMaxAge: 21 }), true), null);
  assert.ok(r.deckStanding({ ...anyone, prefs: { partnerMaxAge: 30 } }, man({}, 35), true));
  assert.equal(r.deckStanding({ ...anyone, prefs: { partnerMaxAge: 30 } }, man({}, 36), true), null);
  // "Only this caste" and "only these states" stay as asked, both ways.
  assert.equal(r.deckStanding(anyone, man({ partnerCaste: 'Syed', partnerCasteStrict: true }), true), null);
  assert.equal(r.deckStanding({ ...anyone, prefs: { partnerStates: ['Goa'], partnerStatesStrict: true } }, man({}), true), null);
});

test('rank favours better matches, then new and recently active profiles', () => {
  const day = 86400000;
  const t = now.getTime();
  assert.equal(r.rankScore(70, t - 30 * day, t - 30 * day, t), 70);
  assert.equal(r.rankScore(70, t - day, t - day, t), 82);
  assert.equal(r.rankScore(70, t - 30 * day, t - 10 * day, t), 73);
  assert.ok(r.rankScore(90, t - 90 * day, undefined, t) > r.rankScore(75, t - day, t - day, t));
});

test('the deck cursor round-trips, and old numeric cursors still work', () => {
  const t = now.getTime();
  assert.deepEqual(r.parseCursor(undefined, t), { at: t, skip: 0 });
  assert.deepEqual(r.parseCursor(r.formatCursor({ at: 1700000000000, skip: 10 }), t), { at: 1700000000000, skip: 10 });
  assert.deepEqual(r.parseCursor(1700000000000, t), { at: 1700000000000, skip: 0 });
  for (const bad of ['', 'abc', '1.2.3', '-1.0', '1.99999', 1.5, -4, {}]) assert.equal(r.parseCursor(bad, t), null, String(bad));
});

test('staff roles change only their own claims', () => {
  assert.deepEqual(r.claimsForRole({ approved: true }, 'admin'), { approved: true, admin: true, reviewer: true });
  assert.deepEqual(r.claimsForRole({ approved: true, admin: true, reviewer: true }, 'reviewer'), { approved: true, reviewer: true });
  assert.deepEqual(r.claimsForRole({ approved: true, admin: true, reviewer: true }, 'none'), { approved: true });
  assert.equal(r.roleOf({ admin: true, reviewer: true }), 'admin');
  assert.equal(r.roleOf({ reviewer: true }), 'reviewer');
  assert.equal(r.roleOf(undefined), 'none');
});

test('only a verified owner email becomes an admin', () => {
  const owners = r.parseAdminEmails(' Owner@Example.com, , not-an-email ,two@example.org');
  assert.deepEqual(owners, ['owner@example.com', 'two@example.org']);
  assert.equal(r.isOwner('OWNER@example.com', true, owners), true);
  assert.equal(r.isOwner('owner@example.com', false, owners), false, 'an unverified address proves nothing');
  assert.equal(r.isOwner('other@example.com', true, owners), false);
  assert.deepEqual(r.parseAdminEmails(undefined), []);
});

test('a password sign-in counts only once the email is proved', () => {
  const by = (how: string, claims: object = {}) => ({ firebase: { sign_in_provider: how }, ...claims });
  assert.equal(r.isUnprovedPassword(by('password')), true);
  assert.equal(r.isUnprovedPassword(by('password', { email_verified: false, approved: true, admin: true })), true, 'no role gets past it');
  assert.equal(r.isUnprovedPassword(by('password', { email_verified: true })), false);
  for (const how of ['phone', 'google.com', 'custom']) assert.equal(r.isUnprovedPassword(by(how)), false, how);
  assert.equal(r.isUnprovedPassword(undefined), false);
});

test('a login email and password are checked', () => {
  assert.equal(r.cleanEmail(' Sara@Gmail.com '), 'sara@gmail.com');
  for (const bad of ['', 'sara', 'sara@gmail', 'a b@c.com', `${'x'.repeat(120)}@c.com`, 5, undefined]) assert.equal(r.cleanEmail(bad), null, String(bad));
  assert.equal(r.passwordProblem('ten-chars!'), null);
  for (const bad of ['nine-char', '', undefined, 1234567890, 'x'.repeat(129)]) assert.ok(r.passwordProblem(bad), String(bad));
});

test('an invitation gives only a staff role, and only in time', () => {
  assert.equal(r.invitedRole({ role: 'reviewer', expiresAt: 2000 }, 1000), 'reviewer');
  assert.equal(r.invitedRole({ role: 'admin', expiresAt: 2000 }, 1000), 'admin');
  assert.equal(r.invitedRole({ role: 'admin', expiresAt: 1000 }, 1000), null, 'too late');
  assert.equal(r.invitedRole({ role: 'owner', expiresAt: 2000 }, 1000), null);
  assert.equal(r.invitedRole({ role: 'admin' }, 1000), null);
  assert.equal(r.invitedRole(undefined, 1000), null);
});

test('limit changes are checked one by one', () => {
  assert.deepEqual(r.parseLimitChanges({ proposalsPerDay: 7, graduatesOnly: false, freeProfileWindow: 'month' }),
    { changes: { proposalsPerDay: 7, graduatesOnly: false, freeProfileWindow: 'month' }, problems: [] });
  const bad = r.parseLimitChanges({ proposalsPerDay: 0, minAge: 17, graduatesOnly: 'no', freeProfileWindow: 'week', unknown: 1 });
  assert.deepEqual(bad.changes, {});
  assert.equal(bad.problems.length, 5);
  // Every limit has a rule, so the settings page can show them all.
  assert.deepEqual(Object.keys(r.LIMIT_RULES).sort(), Object.keys(r.DEFAULT_LIMITS).sort());
  assert.deepEqual(r.parseLimitChanges(r.DEFAULT_LIMITS).problems, [], 'the defaults are within range');
});

test('the risk score explains itself and never exceeds 100', () => {
  const quiet: r.RiskSignals = {
    openReports: 0, upheldReports: 0, systemFlags: 0, blockedBy: 0, rejectedDocuments: 0,
    accountAgeDays: 1, held: false, messagesToday: 0, proposalsToday: 0,
  };
  assert.deepEqual(r.riskScore(quiet, r.DEFAULT_LIMITS), { score: 0, level: 'low', reasons: [] }, 'a new account alone is not suspicious');
  const one = r.riskScore({ ...quiet, accountAgeDays: 30, openReports: 1 }, r.DEFAULT_LIMITS);
  assert.equal(one.level, 'low');
  assert.deepEqual(one.reasons, ['1 open report']);
  const bad = r.riskScore({ ...quiet, openReports: 3, upheldReports: 2, systemFlags: 1, blockedBy: 9, held: true }, r.DEFAULT_LIMITS);
  assert.equal(bad.score, 100);
  assert.equal(bad.level, 'high');
  assert.ok(bad.reasons.includes('Account is less than 3 days old'));
  assert.equal(r.riskScore({ ...quiet, accountAgeDays: 30, openReports: 3 }, r.DEFAULT_LIMITS).level, 'medium');
});

test('a member search says what kind of value it was given', () => {
  assert.deepEqual(r.classifyMemberQuery(' Sara@Example.com '), { kind: 'email', value: 'sara@example.com' });
  assert.deepEqual(r.classifyMemberQuery('98765 43210'), { kind: 'phone', value: '+919876543210' });
  assert.deepEqual(r.classifyMemberQuery('+44 7700 900123'), { kind: 'phone', value: '+447700900123' });
  assert.deepEqual(r.classifyMemberQuery('PKw5bYU2obRJ4MPG2HRcFHcAeBk1'), { kind: 'uid', value: 'PKw5bYU2obRJ4MPG2HRcFHcAeBk1' });
  assert.deepEqual(r.classifyMemberQuery('sara'), { kind: 'name', value: 'sara' });
  assert.equal(r.classifyMemberQuery('a'), null);
  assert.equal(r.classifyMemberQuery(42), null);
});

test('a visit counts once in six hours, and notifies at most every twelve', () => {
  const h = 3600000;
  assert.equal(r.shouldCountVisit(undefined, 0), true);
  assert.equal(r.shouldCountVisit(0, 5 * h), false);
  assert.equal(r.shouldCountVisit(0, 6 * h), true);
  assert.equal(r.shouldNoticeVisit(undefined, 0), true);
  assert.equal(r.shouldNoticeVisit(0, 11 * h), false);
  assert.equal(r.shouldNoticeVisit(0, 12 * h), true);
  assert.equal(r.NOTIFICATION_CATEGORIES.visit, 'visitors', 'members can turn visit pushes off');
  assert.ok(r.PUSH_TEXT['Someone visited your profile'], 'the push is translated');
});

test('visitor counts: this week, in all, and new since last look', () => {
  const day = 86400000;
  const now = 30 * day;
  const s = r.visitorSummary([{ at: now - day }, { at: now - 3 * day }, { at: now - 10 * day }], now - 2 * day, now);
  assert.deepEqual(s, { week: 2, total: 3, fresh: 1 });
});

test('profile of the day: the best unseen fit, never a weak one, never twice', () => {
  const c = [{ id: 'a', score: 70, rank: 76 }, { id: 'b', score: 80, rank: 80 }, { id: 'c', score: 55, rank: 90 }];
  assert.equal(r.pickProfileOfDay(c, new Set()), 'b');
  assert.equal(r.pickProfileOfDay(c, new Set(['b'])), 'a', 'a profile is never picked twice');
  assert.equal(r.pickProfileOfDay(c, new Set(['a', 'b'])), null, 'a weak fit is not sent just to send something');
  assert.equal(r.pickProfileOfDay([{ id: 'y', score: 70, rank: 70 }, { id: 'x', score: 70, rank: 70 }], new Set()), 'x', 'reruns pick the same');
});

test('suggestions go only to members active in the last 30 days', () => {
  const day = 86400000;
  assert.equal(r.recentlyActive(undefined, 100 * day), false);
  assert.equal(r.recentlyActive(70 * day, 100 * day), true);
  assert.equal(r.recentlyActive(69 * day, 100 * day), false);
});

test('a member shows as live for five minutes after the app checks in, unless they hide it', () => {
  const min = 60_000;
  const now = 1_000 * min;
  assert.equal(r.isLive(undefined, now, undefined), false);
  assert.equal(r.isLive(now - 2 * min, now, undefined), true, 'on by default');
  assert.equal(r.isLive(now - 5 * min, now, true), true);
  assert.equal(r.isLive(now - 6 * min, now, true), false, 'gone quiet');
  assert.equal(r.isLive(now - 1 * min, now, false), false, 'hidden by the member');
});

test('a proposal reminder comes once, in the last two days', () => {
  const day = 86400000;
  assert.equal(r.dueForProposalReminder(10 * day, 9 * day, false), true);
  assert.equal(r.dueForProposalReminder(10 * day, 9 * day, true), false, 'only once');
  assert.equal(r.dueForProposalReminder(10 * day, 7 * day, false), false, 'not yet');
  assert.equal(r.dueForProposalReminder(10 * day, 11 * day, false), false, 'already closed');
});

test('the finish-your-profile nudge falls on one daily run only', () => {
  const day = 86400000;
  const now = 100 * day;
  assert.equal(r.inNudgeWindow(now - 2.5 * day, now), true);
  assert.equal(r.inNudgeWindow(now - 1.5 * day, now), false);
  assert.equal(r.inNudgeWindow(now - 3.5 * day, now), false);
  assert.equal(r.weekKey(new Date(Date.UTC(2026, 10, 15))), r.weekKey(new Date(Date.UTC(2026, 10, 21))), 'Sunday to Saturday is one week');
  assert.notEqual(r.weekKey(new Date(Date.UTC(2026, 10, 21))), r.weekKey(new Date(Date.UTC(2026, 10, 22))));
  for (const t of ['Your profile of the day is ready', 'New members match your preferences', 'A proposal is waiting for your answer', 'Finish your profile']) {
    assert.ok(r.PUSH_TEXT[t], t);
  }
  assert.equal(r.NOTIFICATION_CATEGORIES.suggestion, 'suggestions', 'suggestions can be turned off');
});

test('dashboard trends count by day in India, oldest first', () => {
  const day = 86400000;
  const now = Date.UTC(2026, 10, 17, 12); // 17:30 in India
  const counts = r.dailyCounts([now, now - day, now - day, now - 20 * day, Date.UTC(2026, 10, 16, 19)], now, 3);
  // 19:00 UTC on the 16th is 00:30 on the 17th in India.
  assert.deepEqual(counts, [0, 2, 2]);
});

test('live at once by default, and review first can be switched on', () => {
  assert.equal(r.DEFAULT_LIMITS.reviewBeforeLive, false);
  assert.deepEqual(r.parseLimitChanges({ reviewBeforeLive: true }).changes, { reviewBeforeLive: true });
  assert.ok(r.parseLimitChanges({ reviewBeforeLive: 'yes' }).problems.length > 0);
  assert.equal(r.lookingFor('male'), 'female');
  assert.equal(r.lookingFor('female'), 'male');
  assert.equal(r.lookingFor(undefined), null);
  assert.ok(r.PUSH_TEXT['Your profile is live']);
});

test('warning signs hold a profile back; a plain one goes live', () => {
  assert.deepEqual(r.holdReasons({ fullName: 'Aisha Khan', aboutMe: 'I teach physics at a school in Aligarh.' }), []);
  assert.deepEqual(r.holdReasons({ fullName: 'Aisha', aboutMe: 'Born in 1998, graduated in 2020.' }), [], 'years are not phone numbers');
  assert.ok(r.holdReasons({ fullName: 'A', aboutMe: 'Call +91 98765-43210' }).includes('A phone number in their text'));
  assert.ok(r.holdReasons({ fullName: 'A', familyBackground: 'Find us on insta @aisha_k' }).includes('Links, emails or social handles in their text'));
  assert.ok(r.holdReasons({ fullName: 'A', company: 'see www.example.com' }).includes('Links, emails or social handles in their text'));
  assert.ok(r.holdReasons({ fullName: 'A', aboutMe: 'I can help you with crypto investment' }).includes('Money, loans or investing in their text'));
  assert.ok(r.holdReasons({ fullName: '  ' }).includes('No name'));
});

test('every function kept awake exists and refuses a call without sign-in first', async () => {
  const { readFileSync } = await import('node:fs');
  const { join } = await import('node:path');
  const dir = join(__dirname, '..', '..', 'src');
  const source = ['discovery', 'profiles', 'review', 'proposals', 'contacts', 'safety', 'account', 'admin', 'messaging', 'meetings', 'purchases', 'family', 'invites']
    .map((f) => readFileSync(join(dir, `${f}.ts`), 'utf8')).join('\n');
  for (const name of r.WARM_FUNCTIONS) {
    const at = source.indexOf(`export const ${name} = onCall(`);
    assert.ok(at >= 0, `${name} is a callable function`);
    const firstLine = source.slice(at, at + 200).split('\n')[1] ?? '';
    assert.match(firstLine, /(uidOf|anyUid|approvedUid|activeUid|reviewerUid)\(req\)/, `${name} checks sign-in first`);
  }
});

test('member pages start at 1, keep to the allowed sizes, and stop at the last page', () => {
  const items = Array.from({ length: 60 }, (_, i) => i);
  assert.deepEqual(r.pageOf(items, 1, 25).items, items.slice(0, 25));
  const last = r.pageOf(items, 3, 25);
  assert.deepEqual([last.items, last.page, last.pages, last.total], [items.slice(50), 3, 3, 60]);
  assert.equal(r.pageOf(items, 99, 25).page, 3, 'past the end shows the last page');
  assert.equal(r.pageOf(items, 0, 25).page, 1);
  assert.equal(r.pageOf(items, 'x', 25).page, 1);
  assert.equal(r.pageOf(items, 1, 7).pageSize, 25, 'only the offered sizes');
  assert.equal(r.pageOf(items, 1, 100).items.length, 60);
  assert.deepEqual(r.pageOf([], 1, 25), { items: [], page: 1, pages: 1, total: 0, pageSize: 25 });
});

test('the email shared for contact is the one given, else the sign-in email, and only a real address', () => {
  assert.equal(r.contactEmail(' Sara@Example.com ', 'g@gmail.com'), 'sara@example.com');
  assert.equal(r.contactEmail('', 'G@gmail.com'), 'g@gmail.com');
  assert.equal(r.contactEmail('not-an-email', undefined), null);
  assert.equal(r.contactEmail(undefined, undefined), null);
});

test('a verified mobile number is optional by default and can be switched on', () => {
  assert.equal(r.DEFAULT_LIMITS.requirePhone, false);
  assert.deepEqual(r.LIMIT_RULES.requirePhone, { kind: 'bool' });
  assert.equal(r.DEFAULT_LIMITS.requirePassword, false, 'on before Firebase allows passwords, it would lock everyone out');
});

test('a new chat needs her wali, only when that is switched on', () => {
  assert.equal(r.DEFAULT_LIMITS.requireWali, false, 'a wali joins with an SMS code, so it waits until that is tried');
  assert.deepEqual(r.LIMIT_RULES.requireWali, { kind: 'bool' });
  assert.ok(r.needsWali({ gender: 'female' }));
  assert.ok(r.needsWali({ gender: 'female', selfManaged: true }));
  assert.ok(!r.needsWali({ gender: 'female', selfManaged: false }), 'her family runs it, so they write themselves');
  assert.ok(!r.needsWali({ gender: 'male' }));
  assert.ok(!r.needsWali(undefined));
  assert.ok(r.WALI_RELATIONSHIPS.every((x) => r.FAMILY_RELATIONSHIPS.includes(x)));
  for (const x of ['mother', 'sister', 'aunt', 'other']) assert.ok(!r.WALI_RELATIONSHIPS.includes(x), x);
});

test('a typed email is looked up the ways it may have been saved', () => {
  assert.deepEqual(r.emailVariants('sara@gmail.com'), ['sara@gmail.com', 'Sara@gmail.com']);
  assert.deepEqual(r.emailVariants(' Sara.K@Gmail.com '), ['Sara.K@Gmail.com', 'sara.k@gmail.com', 'Sara.k@gmail.com']);
});

test('sign-in hints show only enough to recognise', () => {
  assert.equal(r.maskPhone('+919876543210'), '+91•••••••210');
  assert.equal(r.maskPhone('+447700900123'), '+44•••••••123');
  assert.equal(r.maskPhone('12'), '•••');
  assert.equal(r.maskEmail('sara@gmail.com'), 's•••@gmail.com');
  assert.equal(r.maskEmail('nope'), '•••');
});

test('an open chat takes a place on both sides; a waiting one only from who accepted', () => {
  const m = [
    { status: 'active' }, { status: 'closed' }, { status: 'lapsed' }, { status: 'blocked' },
    { status: 'waiting', waitingFor: 'me' }, { status: 'waiting', waitingFor: 'them' },
  ];
  assert.equal(r.chatSlotsUsed(m, 'me'), 2);
  assert.equal(r.chatSlotsUsed([], 'me'), 0);
});

test('a chat is quiet after the idle days, counted from when it opened if nobody wrote', () => {
  const day = 86400000;
  const now = 100 * day;
  assert.equal(r.isChatIdle(now - 30 * day, undefined, now, 30), true);
  assert.equal(r.isChatIdle(now - 29 * day, now - 90 * day, now, 30), false, 'the last message counts, not the opening');
  assert.equal(r.isChatIdle(undefined, now - 31 * day, now, 30), true);
  assert.equal(r.isChatIdle(undefined, undefined, now, 30), false);
});

test('the chat limit is a setting an admin can change within sane bounds', () => {
  assert.equal(r.DEFAULT_LIMITS.activeChatLimit, 4);
  assert.deepEqual(r.parseLimitChanges({ activeChatLimit: 6, chatIdleDays: 45, chatWaitDays: 3 }).problems, []);
  assert.equal(r.parseLimitChanges({ activeChatLimit: 0 }).problems.length, 1);
  assert.equal(r.parseLimitChanges({ activeChatLimit: 50 }).problems.length, 1);
});

test('bulk requests name an action and at most a hundred members', () => {
  assert.equal(typeof r.parseBulk({ action: 'nuke', uids: ['a'] }), 'string');
  assert.equal(typeof r.parseBulk({ action: 'hold', uids: [] }), 'string');
  assert.equal(typeof r.parseBulk({ action: 'hold', uids: Array.from({ length: 101 }, (_, i) => `u${i}`) }), 'string');
  assert.equal(typeof r.parseBulk({ action: 'hold', uids: ['a/b'] }), 'string');
  assert.deepEqual(r.parseBulk({ action: 'delete', uids: ['test-f-01', 'test-f-01', 'x'] }), { action: 'delete', uids: ['test-f-01', 'x'] });
  assert.equal(r.bulkDeleteWord(3), 'DELETE 3');
});

test('bans compare numbers and emails as they are typed, and show only a hint', () => {
  assert.equal(r.banKey('phone', '+91 98765 43210'), r.banKey('phone', '+919876543210'));
  assert.equal(r.banKey('email', ' Sara@Gmail.com '), r.banKey('email', 'sara@gmail.com'));
  assert.notEqual(r.banKey('email', 'sara@gmail.com'), r.banKey('phone', 'sara@gmail.com'));
  assert.equal(r.banHint('phone', '+919876543210'), '+91•••••210');
  assert.equal(r.banHint('email', 'Sara.Khan@gmail.com'), 'sa•••@gmail.com');
});

test('feature switches and the update and maintenance settings are admin settings', () => {
  for (const key of ['featureNearby', 'featureInvites', 'featureProfileOfDay', 'featureWeeklyDigest', 'maintenance'] as const) {
    assert.equal(r.DEFAULT_LIMITS[key], key !== 'maintenance');
    assert.deepEqual(r.parseLimitChanges({ [key]: false }).changes, { [key]: false });
  }
  assert.equal(r.DEFAULT_LIMITS.minAppBuild, 0);
  assert.deepEqual(r.parseLimitChanges({ minAppBuild: 12 }).changes, { minAppBuild: 12 });
  assert.equal(r.parseLimitChanges({ minAppBuild: -1 }).problems.length, 1);
  assert.deepEqual(r.appStatus({ ...r.DEFAULT_LIMITS, minAppBuild: 12, maintenance: true }), { minAppBuild: 12, maintenance: true });
});

test('an announcement audience: everyone, or by gender, home city and Premium', () => {
  assert.deepEqual(r.parseAudience({}), {});
  assert.deepEqual(r.parseAudience({ gender: 'female', city: ' Lucknow ', premium: true }), { gender: 'female', city: 'Lucknow', premium: true });
  assert.equal(typeof r.parseAudience({ gender: 'x' }), 'string');
  assert.equal(r.inAudience({ gender: 'female', city: 'Lucknow' }, { gender: 'female', location: 'lucknow, Uttar Pradesh' }, false), true);
  assert.equal(r.inAudience({ city: 'Lucknow' }, { location: 'Kanpur, Uttar Pradesh' }, false), false);
  assert.equal(r.inAudience({ premium: true }, {}, false), false);
  assert.equal(r.NOTIFICATION_CATEGORIES.announcement, 'suggestions', 'members can turn them off');
});

test('products from the admin website: store ids, known kinds and sane amounts, never prices', () => {
  const ok = r.parseProducts({ nikah_credits_large: { kind: 'credits', credits: 10 }, nikah_monthly: { kind: 'subscription', active: false, price: 99 } });
  assert.deepEqual(ok, { nikah_credits_large: { kind: 'credits', credits: 10, active: true }, nikah_monthly: { kind: 'subscription', active: false } });
  assert.equal(typeof r.parseProducts({ 'Bad Id': { kind: 'credits', credits: 1 } }), 'string');
  assert.equal(typeof r.parseProducts({ nikah_x: { kind: 'gold' } }), 'string');
  assert.equal(typeof r.parseProducts({ nikah_x: { kind: 'credits', credits: 0 } }), 'string');
  assert.equal(typeof r.parseProducts({}), 'string');
});

test('a mobile number is read however it is written', () => {
  for (const n of ['9876543210', '+91 98765 43210', '098765-43210', '919876543210', '(98765) 43210']) assert.equal(r.indianMobile(n), '+919876543210', n);
  for (const n of ['98765', '1234567890', '98765432101', '+1 9876543210', '', null, 9876543210]) assert.equal(r.indianMobile(n), null, String(n));
});

test('an agent, and someone they add, are checked', () => {
  const agent = { phone: '98765 43210', name: ' Salma  Khala ', city: 'Delhi', gender: 'female' };
  assert.deepEqual(r.parseAgent(agent), { phone: '+919876543210', name: 'Salma Khala', city: 'Delhi', gender: 'female', note: '', active: true });
  for (const bad of [{ phone: '123' }, { name: 'A' }, { name: '98765 43210' }, { city: '' }, { gender: 'x' }]) {
    assert.equal(typeof r.parseAgent({ ...agent, ...bad }), 'string', JSON.stringify(bad));
  }
  const lim = r.DEFAULT_LIMITS;
  const person = { name: 'Ayesha Khan', gender: 'female', age: 24, city: 'Lucknow', state: 'Uttar Pradesh', phone: '9876500001', graduate: true, agreed: true };
  assert.deepEqual(r.parseAgentPerson(person, lim), { name: 'Ayesha Khan', gender: 'female', age: 24, city: 'Lucknow', state: 'Uttar Pradesh', phone: '+919876500001' });
  assert.match(r.parseAgentPerson({ ...person, age: 17 }, lim) as string, /bride must be at least 18/);
  assert.match(r.parseAgentPerson({ ...person, gender: 'male', age: 20 }, lim) as string, /groom must be at least 21/);
  assert.match(r.parseAgentPerson({ ...person, agreed: false }, lim) as string, /Ask them first/);
  assert.match(r.parseAgentPerson({ ...person, graduate: false }, lim) as string, /degree/);
  assert.equal(typeof r.parseAgentPerson({ ...person, graduate: false }, { ...lim, graduatesOnly: false }), 'object');
  for (const bad of [{ name: 'Call 98765' }, { name: 'a@b' }, { age: 24.5 }, { age: '24' }, { age: 400 }, { city: 'x' }, { phone: '12' }]) {
    assert.equal(typeof r.parseAgentPerson({ ...person, ...bad }, lim), 'string', JSON.stringify(bad));
  }
});

test('an agent learns the step, never that somebody was refused or reported', () => {
  assert.equal(r.agentStep(undefined), 'filling');
  assert.equal(r.agentStep({ stage: 'changes_requested' }), 'filling');
  assert.equal(r.agentStep({ stage: 'submitted' }), 'checking');
  assert.equal(r.agentStep({ stage: 'approved' }), 'live');
  for (const a of [{ stage: 'rejected' }, { stage: 'approved', held: true }, { stage: 'approved', suspended: true }]) assert.equal(r.agentStep(a), 'notLive');
});

test('points need a week live and a check by the team', () => {
  const day = 86400000;
  const now = 100 * day;
  assert.equal(r.agentEarned({ stage: 'approved' }, now - 7 * day, now), true);
  assert.equal(r.agentEarned({ stage: 'approved' }, now - 6 * day, now), false);
  assert.equal(r.agentEarned({ stage: 'approved', reviewPending: true }, now - 9 * day, now), false);
  assert.equal(r.agentEarned({ stage: 'approved', held: true }, now - 9 * day, now), false);
  assert.equal(r.agentEarned({ stage: 'approved' }, undefined, now), false);
  assert.equal(r.agentEarned({ stage: 'submitted' }, now - 9 * day, now), false);
});

test('the links of the form for agents', () => {
  const formUrl = 'https://docs.google.com/forms/d/e/1FAIpQL-x_y/viewform?usp=sharing';
  const answersUrl = 'https://docs.google.com/spreadsheets/d/abc123/edit#gid=0';
  assert.deepEqual(r.parseAgentForm({ formUrl: ` ${formUrl} `, answersUrl }), { formUrl, answersUrl });
  assert.deepEqual(r.parseAgentForm({ formUrl: 'https://forms.gle/AbC12' }), { formUrl: 'https://forms.gle/AbC12', answersUrl: '' });
  assert.deepEqual(r.parseAgentForm({}), { formUrl: '', answersUrl: '' }, 'both can be taken out');
  assert.match(r.parseAgentForm({ formUrl: 'https://docs.google.com/forms/d/abc/edit' }) as string, /changing the form/);
  for (const bad of ['http://forms.gle/a', 'https://forms.gle.evil.com/a', 'https://evil.com/?https://forms.gle/a', 'javascript:alert(1)']) {
    assert.equal(typeof r.parseAgentForm({ formUrl: bad }), 'string', bad);
    assert.equal(typeof r.parseAgentForm({ answersUrl: bad }), 'string', bad);
  }
});

test('universities from the admin website', () => {
  const ok = r.parseUniversities({ added: [{ name: 'Integral University', code: 'IUL' }], hidden: [' Tezpur University '] });
  assert.deepEqual(ok, { added: [{ name: 'Integral University', code: 'IUL', group: 'More universities' }], hidden: ['Tezpur University'] });
  assert.equal(typeof r.parseUniversities({ added: [{ name: 'X', code: 'X' }] }), 'string');
  assert.equal(typeof r.parseUniversities({ added: [{ name: 'Same Uni', code: 'A' }, { name: 'same uni', code: 'B' }] }), 'string');
  assert.equal(typeof r.parseUniversities({ added: [{ name: 'Okay Uni', code: '<script>' }] }), 'string');
});

test('only some profile text can be cleared by the team', () => {
  assert.deepEqual(r.REMOVABLE_FIELDS.aboutMe, ['aboutMe', 'aboutMe']);
  assert.deepEqual(r.REMOVABLE_FIELDS.employer, ['employer', 'company']);
  assert.equal(r.REMOVABLE_FIELDS.name, undefined);
  assert.ok(r.PUSH_TEXT['Our team removed a photo'] && r.PUSH_TEXT['Our team removed part of your profile']);
});

test('a question to a scholar carries no phone number or link, and an answer needs a real reference', () => {
  assert.equal(r.qaQuestionProblem('Is mahr due at the nikah or can it be deferred?'), null);
  assert.match(r.qaQuestionProblem('short') ?? '', /at least/);
  assert.match(r.qaQuestionProblem('x'.repeat(r.QA_TEXT_MAX + 1)) ?? '', /under/);
  assert.match(r.qaQuestionProblem('Please call me at +91 98765 43210 about this') ?? '', /phone/);
  assert.match(r.qaQuestionProblem('See my question at www.example.com please') ?? '', /link/);
  assert.match(r.qaQuestionProblem('Write to me at someone@mail.in about my case') ?? '', /link/);
  assert.equal(r.qaQuestionProblem('Is it allowed to talk on WhatsApp before nikah?'), null, 'naming an app is fine');

  assert.equal(r.parseQaReferences([]).problem, 'Add at least one reference.');
  assert.ok(r.parseQaReferences([{ type: 'opinion', source: 'Me', detail: '1' }]).problem);
  assert.ok(r.parseQaReferences([{ type: 'quran', source: 'Al-Baqarah', detail: '' }]).problem);
  const ok = r.parseQaReferences([{ type: 'quran', source: ' An-Nisa ', detail: ' 4:4 ', extra: 'x' }]);
  assert.deepEqual(ok, { refs: [{ type: 'quran', source: 'An-Nisa', detail: '4:4' }], problem: null });

  assert.deepEqual([...r.QA_MADHABS], ['hanafi', 'shafii', 'maliki', 'hanbali']);
  assert.ok(r.qaMatches('Is the WALI needed for an adult?', 'adult wali'));
  assert.equal(r.qaMatches('Is the wali needed?', 'mahr wali'), false);
  assert.equal(r.NOTIFICATION_CATEGORIES.qa, 'account');
});

test('the rules and the server know the same draft fields', () => {
  const rules = readFileSync('../firebase/firestore.rules', 'utf8');
  const allowed = /hasOnly\(\[([\s\S]*?)\]\)/.exec(rules)![1].match(/'(\w+)'/g)!.map((k) => k.slice(1, -1));
  const short = /function shortTexts[\s\S]*?<= 3000/.exec(rules)![0];
  for (const [key, max] of Object.entries(r.DRAFT_TEXT)) {
    assert.ok(allowed.includes(key), `${key} may be saved`);
    if (max === 200) assert.ok(short.includes(`d.get('${key}', '')`), `${key} is checked by the rules`);
    else assert.ok(rules.includes(`under(d, '${key}', ${max})`), `${key} has the same limit`);
  }
  for (const [key, max] of Object.entries(r.DRAFT_LISTS)) assert.ok(rules.includes(`few(d, '${key}', ${max})`), key);
});

test('a draft with the wrong kind of value has problems, and is never read further', () => {
  const now = new Date('2026-12-14');
  const draft = (extra: object) => ({
    fullName: 'Sara Khan', gender: 'female', maritalStatus: 'Never married', marriageReadiness: 'Ready now', homeCity: 'Delhi',
    height: `5'4"`, almaMaters: ['AMU'], qualification: 'MBA', qualificationGraduate: true, profession: 'Doctor',
    dateOfBirth: Date.UTC(1998, 0, 1), photos: ['p'], intentConfirmed: true, dataConsent: true, ...extra,
  }) as r.Draft;
  const problems = (extra: object) => r.draftProblems(draft(extra), r.DEFAULT_LIMITS, now);
  assert.deepEqual(problems({}), []);
  assert.deepEqual(problems({ caste: null, practices: [] }), [], 'an empty part is not a wrong one');
  for (const bad of [{ profession: 5 }, { almaMaters: [1] }, { photos: 'p' }, { aboutMe: 'x'.repeat(1501) }, { practices: {} }]) {
    assert.equal(problems(bad).length, 1, JSON.stringify(bad).slice(0, 40));
  }
  assert.deepEqual(problems({ dateOfBirth: NaN }), ['Date of birth is required']);
  assert.deepEqual(problems({ dateOfBirth: 9e15 }), ['Date of birth is required']);
  assert.deepEqual(problems({ dateOfBirth: Date.UTC(1800, 0, 1) }), ['Check your date of birth']);
  assert.deepEqual(r.ownPhotos({ photos: [1, 'photos/a/1.jpg', 'photos/b/1.jpg', 'photos/a/../b/1.jpg'] }, 'a'), ['photos/a/1.jpg']);
});

test('who is shown, and whose approval still stands', () => {
  assert.equal(r.inGoodStanding({ stage: 'approved' }), true);
  assert.equal(r.inGoodStanding(undefined), true);
  for (const a of [{ held: true }, { suspended: true }, { stage: 'rejected' }, { stage: 'submitted' }, { stage: 'deleting' }]) {
    assert.equal(r.inGoodStanding({ stage: 'approved', ...a }), false, JSON.stringify(a));
  }
  assert.equal(r.showsProfile({ stage: 'approved', paused: true }), false);
  assert.equal(r.inGoodStanding({ stage: 'approved', paused: true }), true);
  assert.equal(r.isVerified(['name-proof']), false);
  assert.equal(r.isVerified(['education-proof', 'name-proof']), true);
});

test('numbers and handles are found in every field, and the app\'s own lists raise nothing', () => {
  const held = (extra: object) => r.holdReasons({ fullName: 'Sara Khan', ...extra });
  assert.equal(held({ profession: 'Call 98765 43210' }).length, 1);
  assert.equal(held({ almaMaters: ['AMU', 'telegram sara'] }).length, 1);
  assert.equal(held({ fullName: 'Sara 9876543210' }).length, 1);
  assert.deepEqual(held({ aboutMe: 'B.Com from AMU, 2018 - 2022' }), [], 'a degree and two years');
  assert.deepEqual(held({ profession: 'Forex trading' }), [], 'an honest profession');
  // Every choice the app offers, in every field, so no honest member is held back by a list.
  const texts = ['../lib/data/option_lists.dart', '../lib/data/india_places.dart']
    .flatMap((f) => [...readFileSync(f, 'utf8').matchAll(/'((?:[^'\\\n]|\\.)*)'/g)].map((m) => m[1]));
  assert.ok(texts.length > 1000);
  const flagged = texts.filter((t) => held({ profession: t, almaMaters: [t] }).length > 0);
  assert.deepEqual(flagged, []);
});

test('interests and lifestyle come only from the app\'s own lists, and may be left empty', () => {
  assert.deepEqual(r.choiceProblems({}), []);
  assert.deepEqual(r.choiceProblems({ brothers: '', sisters: '', smoking: '', fitness: '', interests: [] }), []);
  assert.deepEqual(r.choiceProblems({
    brothers: '2', sisters: '5 or more', smoking: 'Sometimes', fitness: 'Gym regularly', interests: ['Reading books', 'Trekking'],
  }), []);
  assert.equal(r.choiceProblems({ smoking: 'call me 98765' }).length, 1);
  assert.equal(r.choiceProblems({ brothers: '12' }).length, 1);
  assert.equal(r.choiceProblems({ interests: ['Reading books', 'My insta @me'] }).length, 1);
  assert.equal(r.choiceProblems({ interests: ['Travel', 'Travel'] }).length, 1, 'no repeats');
  assert.equal(r.choiceProblems({ interests: r.INTERESTS.slice(0, 9) }).length, 1, 'at most eight');
});

test('the app offers the same interest and lifestyle choices the server accepts', () => {
  const dart = readFileSync('../lib/data/option_lists.dart', 'utf8');
  const list = (name: string) => {
    const body = new RegExp(`List<String> ${name} = <String>\\[([\\s\\S]*?)\\];`).exec(dart)![1];
    return [...body.matchAll(/'([^']*)'/g)].map((m) => m[1]);
  };
  assert.deepEqual(list('interests'), r.INTERESTS);
  assert.deepEqual(list('siblingNumbers'), r.PROFILE_CHOICES.brothers);
  assert.deepEqual(list('siblingNumbers'), r.PROFILE_CHOICES.sisters);
  assert.deepEqual(list('smokingHabits'), r.PROFILE_CHOICES.smoking);
  assert.deepEqual(list('fitnessHabits'), r.PROFILE_CHOICES.fitness);
  assert.ok(dart.includes(`maxInterests = ${r.MAX_INTERESTS};`));
});

test('the non-smokers filter shows only people who said never', () => {
  const card = (smoking?: string) => ({
    age: 27, maritalStatus: 'Never married', caste: '', university: 'AMU', education: 'MBA', profession: 'Doctor',
    location: 'Delhi', smoking,
  });
  assert.ok(r.matchesFilters(card('Never'), { smoking: 'Never' }));
  assert.ok(!r.matchesFilters(card('Sometimes'), { smoking: 'Never' }));
  assert.ok(!r.matchesFilters(card(), { smoking: 'Never' }), 'not answered is left out');
  assert.ok(r.matchesFilters(card('Sometimes'), {}));
});

test('a chat message holds only text: no numbers, links, emails or handles', () => {
  const cases = JSON.parse(readFileSync('../test/fixtures/chat_text_cases.json', 'utf8')) as Record<'fine' | 'number' | 'link', string[]>;
  for (const t of cases.fine) assert.equal(r.chatTextProblem(t), null, t);
  for (const t of cases.number) assert.match(r.chatTextProblem(t) ?? '', /numbers/, t);
  for (const t of cases.link) assert.match(r.chatTextProblem(t) ?? '', /Links/, t);
});

test('a legal topic goes with the legal desk and a fiqh topic with a madhab, and an expert id hides the account', () => {
  assert.ok(r.isQaDesk('legal') && r.isQaDesk('hanafi') && !r.isQaDesk('jafari'));
  assert.ok(r.isDeskCategory('legal', 'maintenance') && !r.isDeskCategory('legal', 'nikah'));
  assert.ok(r.isDeskCategory('maliki', 'nikah') && !r.isDeskCategory('maliki', 'maintenance'));
  assert.ok(r.isDeskCategory('advisor', 'conflict') && !r.isDeskCategory('advisor', 'nikah') && !r.isDeskCategory('hanafi', 'conflict'));
  assert.ok(r.isDeskTitle('legal', 'Advocate') && r.isDeskTitle('advisor', 'Counsellor') && r.isDeskTitle('maliki', 'Mufti'));
  assert.ok(!r.isDeskTitle('advisor', 'Mufti') && !r.isDeskTitle('legal', 'Dr') && !r.isDeskTitle('hanafi', 'Counsellor'));
  assert.equal(r.expertId('abc'), r.expertId('abc'));
  assert.ok(!r.expertId('abc').includes('abc') && r.expertId('abc').length === 24);
  assert.equal(r.NOTIFICATION_CATEGORIES.support, 'account');
  assert.equal(r.wantsPush({ questions: false }, 'expert'), false, 'an expert may turn new questions off');
  for (const t of ['Open it to read it and answer.', 'Our team read it and sent it on.', 'Read the note from our team, then send it again.', 'Write to our team if you want to know more.']) assert.ok(r.PUSH_TEXT[t], t);
  for (const t of ['The MyQalb team replied', 'Open the chat to read it.', 'A legal expert answered your question.', 'A relationship advisor answered your question.']) assert.ok(r.PUSH_TEXT[t], t);
});

test('the team is told what to look at in a profile, and never sees an email or a number field', () => {
  const draft = { fullName: 'Huma', aboutMe: 'Simple family.', dateOfBirth: Date.UTC(1998, 1, 1), email: 'a@b.co', phone: '+919876543210' };
  const docs = ['name-proof', 'live-photo'];
  assert.deepEqual(r.thingsToCheck(draft, docs, false, now), []);
  assert.deepEqual(r.thingsToCheck(draft, [], false, now), ['No government ID yet', 'No live photo yet']);
  assert.deepEqual(r.thingsToCheck(draft, ['name-proof'], true, now), [], 'a live member is not asked for a live photo again here');
  const born = (years: number) => ({ ...draft, dateOfBirth: Date.UTC(now.getUTCFullYear() - years, now.getUTCMonth(), now.getUTCDate() - 1) });
  assert.match(r.thingsToCheck(born(17), docs, false, now)[0], /^Under 18/);
  assert.match(r.thingsToCheck(born(20), docs, false, now)[0], /^Very young/);
  assert.deepEqual(r.thingsToCheck(born(21), docs, false, now), []);
  const groom = (years: number) => r.thingsToCheck({ ...born(years), gender: 'male' }, docs, false, now);
  assert.match(groom(17)[0], /^Under 18/);
  assert.deepEqual(groom(20), ['A groom under 21. This profile must be rejected.']);
  assert.match(groom(21)[0], /^Very young/);
  assert.deepEqual(groom(24), []);
  assert.deepEqual(r.teamFacts(draft), { aboutMe: 'Simple family.' });
  for (const field of ['email', 'phone', 'waliPhone', 'photos', 'photoPaths', 'referredBy']) assert.ok(!r.TEAM_PROFILE_FIELDS.includes(field), field);
});

test('the team may turn off everything but reports, and every text it gets is translated', () => {
  assert.equal(r.wantsPush({ teamProfiles: false }, 'team_profile'), false);
  assert.equal(r.wantsPush({ teamChats: false }, 'team_chat'), false);
  assert.equal(r.wantsPush({ teamQuestions: false }, 'team_question'), false);
  assert.ok(r.wantsPush({ teamProfiles: false, teamChats: false, teamQuestions: false }, 'team_report'));
  for (const t of ['New profile to check', 'Profile held for your check', 'Changes to check', 'A document to check', 'New report', 'New report, high priority', 'A member wrote to the team', 'New community question']) assert.ok(r.PUSH_TEXT[t], t);
});

test('what a scholar studied: both what and where, a real year, and no empty rows', () => {
  assert.deepEqual(
    r.expertStudies([{ course: ' Alim ', place: 'Darul Uloom Deoband', year: '2012' }, { course: '', place: ' ', year: '' }, { course: 'Ifta', place: 'Nadwa' }], now),
    [{ course: 'Alim', place: 'Darul Uloom Deoband', year: 2012 }, { course: 'Ifta', place: 'Nadwa', year: null }],
  );
  assert.deepEqual(r.expertStudies([], now), []);
  assert.match(r.expertStudies([{ course: 'Ifta', place: '' }], now) as string, /both/);
  assert.match(r.expertStudies([{ course: '', place: '', year: 2012 }], now) as string, /both/);
  for (const year of [12, 2027, 2012.5, 'soon']) {
    assert.match(r.expertStudies([{ course: 'Ifta', place: 'Nadwa', year }], now) as string, /year/, String(year));
  }
  const seven = Array.from({ length: r.EXPERT_STUDIES_MAX + 1 }, () => ({ course: 'Ifta', place: 'Nadwa' }));
  assert.match(r.expertStudies(seven, now) as string, /up to/);
  assert.equal(typeof r.expertStudies('Ifta', now), 'string');
});

test('where an expert works: what and where, years in order, and no end means still there', () => {
  const imam = { role: 'Imam', place: 'Jama Masjid', from: 2015, to: null };
  assert.deepEqual(r.expertWork([{ ...imam, role: ' Imam ', from: '2015', to: '' }, { role: '', place: '', from: null }], now), [imam]);
  assert.deepEqual(r.expertWork([{ role: 'Teacher', place: 'Nadwa' }], now), [{ role: 'Teacher', place: 'Nadwa', from: null, to: null }]);
  assert.match(r.expertWork([{ ...imam, place: '' }], now) as string, /both/);
  assert.match(r.expertWork([{ ...imam, from: 15 }], now) as string, /in full/);
  assert.match(r.expertWork([{ ...imam, to: 2010 }], now) as string, /earlier year/);
  assert.match(r.expertWork([{ ...imam, from: null, to: 2010 }], now) as string, /earlier year/);
  assert.match(r.expertWork(Array.from({ length: r.EXPERT_WORK_MAX + 1 }, () => imam), now) as string, /up to/);
});

test('an advisor may answer without a reference, a scholar may not', () => {
  assert.deepEqual(r.parseQaReferences([], 'advisor'), { refs: [], problem: null });
  assert.deepEqual(r.parseQaReferences(undefined, 'advisor'), { refs: [], problem: null });
  assert.match(r.parseQaReferences([{ type: 'book', source: '', detail: '' }], 'advisor').problem ?? '', /source/);
  for (const desk of ['hanafi', 'legal', undefined]) assert.match(r.parseQaReferences([], desk).problem ?? '', /at least one/);
});

test('a new upload keeps the earlier ones, newest first and at most five', () => {
  const path = (n: number) => `verification/u/name-proof/${n}.jpg`;
  assert.deepEqual(r.uploadsAfter(undefined, [path(1)]), []);
  assert.deepEqual(r.uploadsAfter({ status: 'pending' }, [path(1)]), [], 'a document with no file has nothing to keep');
  let d: any = { status: 'rejected', paths: [path(0)], rejectionReason: 'Too dark' };
  for (let n = 1; n <= 7; n++) d = { status: 'pending', paths: [path(n)], previous: r.uploadsAfter(d, [path(n)]) };
  assert.deepEqual(d.previous.map((u: any) => r.uploadId(u.paths)), ['6.jpg', '5.jpg', '4.jpg', '3.jpg', '2.jpg']);
  assert.ok(d.previous.every((u: any) => u.status === 'replaced'));
  // Sent twice, after a lost answer: it is not its own earlier upload.
  assert.equal(r.uploadsAfter(d, [path(7)]).some((u) => r.uploadId(u.paths) === '7.jpg'), false);
  const first = r.uploadsAfter({ status: 'rejected', paths: [path(0)], rejectionReason: 'Too dark' }, [path(1)])[0];
  assert.deepEqual([first.status, first.reason], ['rejected', 'Too dark']);
});

test('a private journey step is istikhara, or yes, no and not decided', () => {
  assert.deepEqual(r.journeyInput({ istikhara: true }), { istikhara: true, decision: undefined });
  assert.deepEqual(r.journeyInput({ decision: null }), { istikhara: undefined, decision: null });
  for (const bad of [undefined, {}, { istikhara: 'yes' }, { decision: 'maybe' }, { decision: true }]) assert.equal(r.journeyInput(bad), null);
  assert.equal(r.hasAnswer({ deen1: ' ' }), false);
  assert.equal(r.hasAnswer(undefined), false);
  assert.equal(r.hasAnswer({ deen1: '', money1: 'None' }), true);
});

test('a live photo needs a place and a time that is about now', () => {
  const now = Date.UTC(2026, 11, 26, 10);
  const good = { at: now - 60000, lat: 28.613912345, lng: 77.209, accuracy: 1800.4, place: ' Delhi, India ', mocked: false };
  assert.deepEqual(r.parseLiveCapture(good, now), {
    at: now - 60000, lat: 28.61391, lng: 77.209, accuracy: 1800, place: 'Delhi, India', mocked: false,
  });
  assert.equal((r.parseLiveCapture({ ...good, mocked: true }, now) as r.LiveCapture).mocked, true);
  for (const bad of [null, undefined, 'x', {}, { ...good, lat: 91 }, { ...good, lng: NaN }, { ...good, lat: '28' }, { ...good, accuracy: null }]) {
    assert.match(r.parseLiveCapture(bad, now) as string, /Turn on location/);
  }
  assert.match(r.parseLiveCapture({ ...good, at: undefined }, now) as string, /automatic date and time/);
  assert.match(r.parseLiveCapture({ ...good, at: now - r.LIVE_PHOTO_MAX_AGE_MS - 1 }, now) as string, /too old/);
  assert.match(r.parseLiveCapture({ ...good, at: now + 10 * 60000 }, now) as string, /too old/);
  assert.equal(typeof r.parseLiveCapture({ ...good, at: now + 60000 }, now), 'object', 'a clock a little ahead is fine');
});

test('an earlier live photo keeps its own time and place', () => {
  const capture = { at: 1, lat: 2, lng: 3, accuracy: 4, place: 'Patna', mocked: false };
  const d = { status: 'pending', paths: ['verification/a/live-photo/1.jpg'], capture };
  const previous = r.uploadsAfter(d, ['verification/a/live-photo/2.jpg']);
  assert.deepEqual(previous[0].capture, capture);
  const list = r.uploadList({ paths: ['verification/a/live-photo/2.jpg'], capture: { ...capture, place: 'Gaya' }, previous });
  assert.equal(list.capture?.place, 'Gaya');
  assert.equal(list.previous[0].capture?.place, 'Patna');
  assert.equal('capture' in r.uploadList({ paths: ['verification/a/name-proof/1.jpg'] }), false);
});

test('a script that calls without pause is stopped, and a person never is', () => {
  const limit = new r.BurstLimit(3, 1000);
  assert.deepEqual([0, 1, 2, 3, 4].map((t) => limit.allow('a', t)), [true, true, true, false, false]);
  assert.equal(limit.allow('b', 5), true, 'each account on its own');
  assert.equal(limit.allow('a', 1000), true, 'and again once the time is over');
  // One call every two seconds, for ten minutes.
  assert.ok(r.BURST_MAX >= r.BURST_MINUTES * 60 / 2);
});

test('a Google Play subscription is read with the order number in its new and its old place', () => {
  const line = { productId: 'premium_monthly', expiryTime: '2027-01-29T00:00:00Z' };
  const bought = { transactionId: 'GPA.1', productId: 'premium_monthly', expiresAt: Date.UTC(2027, 0, 29), state: 'active' };
  assert.deepEqual(r.playSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE', lineItems: [{ ...line, latestSuccessfulOrderId: 'GPA.1' }] }), bought);
  assert.deepEqual(r.playSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_CANCELED', latestOrderId: 'GPA.1', lineItems: [line] }), bought);
  assert.equal(r.playSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE', lineItems: [line] }), null, 'nothing is given without an order');
  assert.equal(r.playSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_PENDING', lineItems: [line] })?.state, 'pending');
  assert.equal(r.playSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ON_HOLD', lineItems: [{ ...line, latestSuccessfulOrderId: 'GPA.1' }] })?.state, 'expired');
  assert.equal(r.playSubscription({}), null);
});
