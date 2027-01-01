// Seeds the local emulators with a small, realistic set of members for the admin website.
// Run against a fresh `firebase emulators:start --project demo-nikah`. See admin/README.md.
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_STORAGE_EMULATOR_HOST = '127.0.0.1:9199';
const path = require('path');
const ROOT = path.resolve(__dirname, '../..');
// firebase-admin comes from the functions package, so this needs `npm ci` in functions/.
const F = path.join(ROOT, 'functions/node_modules/');
const { initializeApp } = require(F + 'firebase-admin/lib/app');
const { getAuth } = require(F + 'firebase-admin/lib/auth');
const { getFirestore, Timestamp } = require(F + 'firebase-admin/lib/firestore');
const { getStorage } = require(F + 'firebase-admin/lib/storage');
const fs = require('fs');

initializeApp({ projectId: 'demo-nikah', storageBucket: 'demo-nikah.appspot.com' });
const auth = getAuth();
const db = getFirestore();
const bucket = getStorage().bucket();
const now = Date.now();
const DAY = 86400000;
const img = fs.readFileSync(path.join(ROOT, 'assets/brand/nikah-logo.png'));

async function user(uid, props, claims = {}) {
  await auth.createUser({ uid, ...props }).catch(() => undefined);
  await auth.setCustomUserClaims(uid, claims);
}

async function live(uid, gender, extra = {}, account = {}) {
  await user(uid, { email: `${uid}@example.com`, emailVerified: true }, { approved: true });
  await db.doc(`profiles/${uid}`).set({
    id: uid, gender, live: true, dateOfBirth: Date.UTC(1997, 4, 12), caste: 'Siddiqui', maritalStatus: 'Never married',
    marriageReadiness: 'Ready within 1 year', university: 'Jamia Millia Islamia', education: 'MBA', profession: 'Teacher',
    location: 'Delhi, Delhi', country: 'India', sect: 'Sunni', height: `5' 4"`, aboutMe: 'Family first.',
    approvedAt: Timestamp.fromMillis(now - 20 * DAY), lastActiveAt: Timestamp.fromMillis(now - DAY), photoPaths: [`published/${uid}/1-0.jpg`],
    ...extra,
  });
  await bucket.file(`published/${uid}/1-0.jpg`).save(img, { contentType: 'image/png' });
  await db.doc(`accounts/${uid}`).set({ stage: 'approved', approvedAt: Timestamp.fromMillis(now - 20 * DAY), ...account });
}

async function main() {
  await user('owner', { email: 'owner@nikah.test', emailVerified: true, password: 'test-pass-123' });
  await user('rev1', { email: 'reviewer@nikah.test', emailVerified: true, password: 'test-pass-123' }, { reviewer: true });
  await db.doc('staff/rev1').set({ email: 'reviewer@nikah.test', role: 'reviewer', updatedAt: Timestamp.now() });

  await live('ayesha', 'female', { name: 'Ayesha Rahman' });
  // An agent, and the one person they brought.
  await user('agent1', { phoneNumber: '+919800022222' }, { agent: true });
  await db.doc('accounts/agent1').set({ stage: 'draft', agent: true });
  await db.doc('agents/agent1').set({
    phone: '+919800022222', name: 'Rehana Begum', city: 'Patna', gender: 'female', note: '', active: true, points: 50, live: 1,
    addedAt: Timestamp.fromMillis(now - 30 * DAY), addedBy: 'owner',
  });
  await db.doc('agentReferrals/seed1').set({
    agent: 'agent1', status: 'joined', uid: 'ayesha', name: 'Kulsum Fatima', city: 'Patna', share: 'status', done: true, points: 50,
    createdAt: Timestamp.fromMillis(now - 28 * DAY), joinedAt: Timestamp.fromMillis(now - 27 * DAY),
  });
  await live('imran', 'male', { name: 'Imran Qureshi', profession: 'Engineer' }, { purchasedCredits: 3, premiumUntil: Timestamp.fromMillis(now + 20 * DAY), plan: 'nikah_monthly' });
  await live('zoya', 'female', { name: 'Zoya Ansari', held: true, live: false, reportCount: 3 }, { held: true });
  await live('farhan', 'male', { name: 'Farhan Malik', reportCount: 2 });

  // Two new profiles waiting for review. One is ordinary; one has scam signs.
  for (const [uid, draft] of [
    ['newsara', {
      fullName: 'Sara Khan', gender: 'female', dateOfBirth: Date.UTC(1999, 1, 3), maritalStatus: 'Never married',
      marriageReadiness: 'Ready within 6 months', homeCity: 'Lucknow', homeState: 'Uttar Pradesh', homeCountry: 'India',
      height: `5' 3"`, almaMaters: ['Aligarh Muslim University'], qualification: 'B.Tech / BE', qualificationGraduate: true,
      profession: 'Software Engineer', company: 'Infosys', sect: 'Sunni', caste: 'Shaikh', managedBy: 'self',
      aboutMe: 'I work as an engineer and love cooking for my family. Looking for someone kind and practising.',
      familyType: 'Joint family', siblings: '2', partnerMinAge: 25, partnerMaxAge: 32, partnerSects: ['Sunni'],
      intentConfirmed: true, dataConsent: true,
    }],
    ['newrizwan', {
      fullName: 'RIZWAN', gender: 'male', dateOfBirth: Date.UTC(new Date().getUTCFullYear() - 20, 0, 1), maritalStatus: 'Divorced',
      marriageReadiness: 'Actively looking to marry now', homeCity: 'Mumbai', homeCountry: 'India', height: `5' 10"`,
      almaMaters: ['University of Mumbai'], qualification: 'MBA', qualificationGraduate: true, profession: 'Business owner',
      aboutMe: 'I do crypto trading, can help you earn. WhatsApp me on 98765 43210', managedBy: 'self',
      intentConfirmed: true, dataConsent: true,
    }],
  ]) {
    await user(uid, { email: `${uid}@example.com`, emailVerified: true });
    const photo = `photos/${uid}/a.jpg`;
    await bucket.file(photo).save(img, { contentType: 'image/png' });
    await db.doc(`drafts/${uid}`).set({ ...draft, photos: [photo] });
    await db.doc(`submissions/${uid}`).set({ kind: 'new', version: 1, draft: { ...draft, photos: [photo] }, createdAt: Timestamp.fromMillis(now - 3600000) });
    await db.doc(`accounts/${uid}`).set({ stage: 'submitted', submittedAt: Timestamp.fromMillis(now - 3600000), submissionVersion: 1 });
  }
  const doc = 'verification/newsara/name-proof/id.jpg';
  await bucket.file(doc).save(img, { contentType: 'image/png' });
  await bucket.file('verification/newsara/name-proof/old.jpg').save(img, { contentType: 'image/png' });
  await db.doc('accounts/newsara/documents/name-proof').set({ status: 'pending', paths: [doc], submittedAt: Timestamp.fromMillis(now - 3000000),
    previous: [{ paths: ['verification/newsara/name-proof/old.jpg'], status: 'resubmission_required', reason: 'This document type is not accepted. Please upload a government ID.', submittedAt: Timestamp.fromMillis(now - 90000000), reviewedAt: null }] });
  await db.doc('accounts/ayesha/documents/education-proof').set({ status: 'pending', paths: [doc], submittedAt: Timestamp.fromMillis(now - 7200000) });

  // Reports: Zoya is held after three, Farhan has two, plus a system flag.
  const report = (by, target, reason, details, context = 'profile') => db.doc(`reports/${by}_${target}`).set({
    reporter: by, target, reason, details, context, status: 'open', createdAt: Timestamp.fromMillis(now - 5 * 3600000),
  });
  await report('ayesha', 'farhan', 'Asked for money', 'He asked me to send money for his mother\'s hospital bill after two days.', 'conversation');
  await report('x1', 'farhan', 'Asked to leave the app quickly', 'Wanted my WhatsApp straight away.', 'conversation');
  for (const by of ['x2', 'x3', 'x4']) await report(by, 'zoya', 'Fake profile', 'The photos look like a model from Instagram.');
  await db.doc('reports/system_farhan').set({ reporter: 'system', target: 'farhan', reason: 'High message volume', details: '', context: 'conversation', status: 'open', createdAt: Timestamp.now() });
  await db.doc('accounts/ayesha/blocks/farhan').set({ target: 'farhan' });
  await db.doc('accounts/imran/blocks/farhan').set({ target: 'farhan' });
  await db.doc('accounts/zoya/blocks/farhan').set({ target: 'farhan' });

  await db.doc('matches/ayesha_imran').set({ users: ['ayesha', 'imran'], status: 'active' });
  await db.doc('proposals/farhan_ayesha').set({ from: 'farhan', to: 'ayesha', status: 'pending', createdAt: Timestamp.now() });
  await db.doc('purchases/p1').set({ uid: 'imran', platform: 'android', productId: 'nikah_monthly', kind: 'subscription', state: 'active', expiresAt: now + 20 * DAY, createdAt: Timestamp.fromMillis(now - 10 * DAY) });
  await db.doc('purchases/p2').set({ uid: 'imran', platform: 'android', productId: 'nikah_credits_small', kind: 'credits', state: 'refunded', expiresAt: null, createdAt: Timestamp.fromMillis(now - 3 * DAY) });

  // A member who wrote to the team, a question to check, and someone to add as a legal expert.
  await db.doc('support/ayesha').set({
    lastText: 'How do I add my father to my chats?', lastFrom: 'member', lastAt: Timestamp.fromMillis(now - 2 * 3600000),
    waiting: true, waitingSince: Timestamp.fromMillis(now - 2 * 3600000), createdAt: Timestamp.fromMillis(now - 2 * 3600000), unreadMember: 0,
  });
  await db.doc('support/ayesha/messages/m1').set({ from: 'member', text: 'How do I add my father to my chats?', at: Timestamp.fromMillis(now - 2 * 3600000) });
  await db.doc('qa/q1').set({
    category: 'nikah', madhab: 'hanafi', text: 'Can the mahr be paid in parts after the nikah?', public: true, status: 'review',
    askedAt: Timestamp.fromMillis(now - 3600000), helpful: 0, reports: 0, listed: false,
  });
  await user('lawyer', { email: 'lawyer@nikah.test', emailVerified: true, password: 'test-pass-123' });
  await user('advisor', { email: 'advisor@nikah.test', emailVerified: true, password: 'test-pass-123' });
  console.log('seeded');
}
main().catch((e) => { console.error(e); process.exit(1); });
