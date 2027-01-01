// Decision logic with no Firebase dependency, so every rule is unit-testable.
import { createHash } from 'node:crypto';

export type ProposalStatus = 'pending' | 'accepted' | 'declined' | 'withdrawn' | 'expired';

export type ViewWindow = 'total' | 'month' | 'day';

export interface Limits {
  proposalsPerDay: number;
  decisionsPerDay: number;
  pendingLimit: number;
  monthlyContactCredits: number;
  /** Contact credits each month for a Premium member, in place of [monthlyContactCredits]. */
  premiumMonthlyContactCredits: number;
  hideDays: number;
  proposalExpiryDays: number;
  minPhotos: number;
  requireIdProof: boolean;
  /** On: a live photo, for verification only, is needed to submit a profile. */
  requireLivePhoto: boolean;
  /** On: a verified mobile number (an SMS code) is needed to submit a profile. */
  requirePhone: boolean;
  requirePassword: boolean;
  graduatesOnly: boolean;
  staleDays: number;
  reportHoldThreshold: number;
  contactExpiryDays: number;
  freeProfileLimit: number;
  freeProfileWindow: ViewWindow;
  inviteRewardCredits: number;
  inviteRewardCap: number;
  /** Credits the invited friend gets when their profile is approved. */
  inviteFriendCredits: number;
  minAge: number;
  firstMarriageOnly: boolean;
  suspiciousMessagesPerDay: number;
  /** On: nobody is visible until a reviewer approves. Off: live at once, reviewed after. */
  reviewBeforeLive: boolean;
  /**
   * On: Today shows people outside a partner preference too, after those who
   * fit. For while there are few members. Off: both must fit in full.
   */
  relaxedMatching: boolean;
  /** Conversations a member may have open at once, so MyQalb never feels like a dating app. */
  activeChatLimit: number;
  /** A conversation with no message for this long closes itself and frees its place. */
  chatIdleDays: number;
  /** How long an accepted match waits for the proposer to make room. */
  chatWaitDays: number;
  /** On: in a new chat nobody writes until the woman's wali is in it. */
  requireWali: boolean;
  /** Feature switches. Off hides the feature in the app and the server refuses it. */
  featureNearby: boolean;
  featureInvites: boolean;
  featureProfileOfDay: boolean;
  featureWeeklyDigest: boolean;
  agentPoints: number;
  agentWaitingMax: number;
  /** Builds below this must update before using the app. 0: no build is too old. */
  minAppBuild: number;
  /** On: the app shows a maintenance screen to everyone. */
  maintenance: boolean;
}

// 5 (0/5 PROPOSALS SENT), 10 decisions and 15 waiting are observed in the
// reference app. Credits, hide days and expiry are assumptions; override them
// in config/app.
export const DEFAULT_LIMITS: Limits = {
  proposalsPerDay: 5,
  decisionsPerDay: 10,
  pendingLimit: 15,
  monthlyContactCredits: 30,
  premiumMonthlyContactCredits: 60,
  hideDays: 7,
  proposalExpiryDays: 30,
  minPhotos: 1,
  requireIdProof: true,
  requireLivePhoto: true,
  // Off while SMS codes are paused; members may still add a number.
  requirePhone: false,
  // Turned on once Email/Password is switched on in Firebase: before that, nobody could get past it.
  requirePassword: false,
  graduatesOnly: true,
  staleDays: 45,
  reportHoldThreshold: 3,
  contactExpiryDays: 14,
  freeProfileLimit: 15,
  freeProfileWindow: 'total',
  inviteRewardCredits: 2,
  inviteRewardCap: 10,
  inviteFriendCredits: 2,
  minAge: 18,
  firstMarriageOnly: false,
  suspiciousMessagesPerDay: 300,
  reviewBeforeLive: false,
  relaxedMatching: true,
  activeChatLimit: 4,
  chatIdleDays: 30,
  chatWaitDays: 7,
  // A wali joins with an SMS code. Turned on once that is tried on a real phone: without it, no new chat could start.
  requireWali: false,
  featureNearby: true,
  featureInvites: true,
  featureProfileOfDay: true,
  featureWeeklyDigest: true,
  // For one profile an agent brought, once it has been live for a week and the team has checked it.
  agentPoints: 50,
  agentWaitingMax: 20,
  minAppBuild: 0,
  maintenance: false,
};

/** Version of the terms and privacy policy a member accepts. Overridden by config/app. */
export const POLICY_VERSION = '2026-11-01';

export const CONSENTS: Record<string, string> = {
  data_processing: 'Use of profile details, photos and documents for review and matching',
  marriage_intent: 'Confirmation that this profile is for marriage and is accurate',
  family_authorised: 'Confirmation by a family member that the person agreed to this profile',
  subject_confirmed: 'Confirmation by the person themselves, from their own phone',
  agent_added: 'Confirmation by the person, from their own phone, that an agent may have added them and may see how their profile goes',
  live_photo: 'A live photo with its date, time and place, recorded only to verify the member and never shown on a profile',
};

export type StoreState = 'active' | 'expired' | 'refunded' | 'pending';

/** What a store says about one transaction. */
export interface VerifiedPurchase {
  transactionId: string; productId: string; state: StoreState; expiresAt?: number;
}

const PLAY_STATES: Record<string, StoreState> = {
  SUBSCRIPTION_STATE_ACTIVE: 'active', SUBSCRIPTION_STATE_IN_GRACE_PERIOD: 'active',
  SUBSCRIPTION_STATE_CANCELED: 'active', SUBSCRIPTION_STATE_PENDING: 'pending',
  SUBSCRIPTION_STATE_ON_HOLD: 'expired', SUBSCRIPTION_STATE_PAUSED: 'expired',
  SUBSCRIPTION_STATE_EXPIRED: 'expired',
};

/**
 * A subscription as Google Play describes it. Google moved the order number
 * from the purchase (`latestOrderId`) to the item bought, so both are read. One
 * not paid yet has no order.
 */
export function playSubscription(d: {
  subscriptionState?: string | null; latestOrderId?: string | null;
  lineItems?: { productId?: string | null; expiryTime?: string | null; latestSuccessfulOrderId?: string | null }[];
}): VerifiedPurchase | null {
  const line = d.lineItems?.[0];
  const state = PLAY_STATES[d.subscriptionState ?? ''] ?? 'pending';
  const order = line?.latestSuccessfulOrderId ?? d.latestOrderId ?? '';
  if (!line?.productId || (order === '' && state !== 'pending')) return null;
  return {
    transactionId: order, productId: line.productId, expiresAt: line.expiryTime ? Date.parse(line.expiryTime) : undefined, state,
  };
}

export type ProductKind =
  'subscription' | 'credits' | 'daily_proposal_boost' | 'pending_limit_boost' | 'profile_views_boost';

/** `credits` for a credit pack; `amount`, and `days` where it expires, for a boost. */
export interface Product { kind: ProductKind; credits?: number; amount?: number; days?: number; active?: boolean }

// Placeholders until the store listings exist. config/app `products` overrides them.
// Prices are set in the store, never here.
export const DEFAULT_PRODUCTS: Record<string, Product> = {
  nikah_monthly: { kind: 'subscription' },
  nikah_weekly: { kind: 'subscription' },
  nikah_quarterly: { kind: 'subscription' },
  nikah_credit_single: { kind: 'credits', credits: 1 },
  nikah_credits_small: { kind: 'credits', credits: 5 },
  nikah_daily_intro_boost: { kind: 'daily_proposal_boost', amount: 5 },
  nikah_pending_limit_boost: { kind: 'pending_limit_boost', amount: 10, days: 30 },
  nikah_unlock_profile: { kind: 'profile_views_boost', amount: 5 },
};

/** Why a store record grants nothing, or null when it is good. */
export function purchaseProblem(productId: string, v: VerifiedPurchase | null, now: number): string | null {
  if (!v) return 'Purchase could not be verified.';
  if (v.productId !== productId) return 'Purchase is for a different product.';
  if (v.state !== 'active') return 'This purchase is not active.';
  if (v.expiresAt !== undefined && v.expiresAt <= now) return 'This purchase has expired.';
  return null;
}

export const NOTIFICATION_CATEGORIES: Record<string, string> = {
  review: 'account', verification: 'account', proposal: 'proposals', match: 'matches', message: 'messages',
  contact: 'contacts', family: 'family', subscription: 'account', meeting: 'matches', visit: 'visitors',
  suggestion: 'suggestions', nudge: 'account', announcement: 'suggestions', qa: 'account',
  support: 'account', expert: 'questions', agent: 'account',
  // Work for the team. A report always comes: someone may be in trouble.
  team_report: 'account', team_profile: 'teamProfiles', team_chat: 'teamChats', team_question: 'teamQuestions',
};

/** Whether a member wants a push for this kind of event. Everything is on by default. */
export function wantsPush(prefs: Record<string, unknown> | undefined, type: string): boolean {
  const category = NOTIFICATION_CATEGORIES[type];
  return category === 'account' || prefs?.[category] !== false;
}

export type PushLanguage = 'en' | 'hi' | 'hinglish';
export const PUSH_LANGUAGES: PushLanguage[] = ['en', 'hi', 'hinglish'];

// Every title and body a push can carry, as [Hindi, Hinglish]. The English text
// is the key, and the same text is the key in the app's own table, so a
// notification reads the same on the lock screen and inside the app.
export const PUSH_TEXT: Record<string, [string, string]> = {
  "Chat update": ["चैट अपडेट", "Chat update"],
  "Contact request": ["संपर्क अनुरोध", "Contact request"],
  "Our team removed a photo": ["हमारी टीम ने एक फ़ोटो हटाई", "Hamari team ne ek photo hatayi"],
  "Our team removed part of your profile": ["हमारी टीम ने आपकी प्रोफ़ाइल का एक हिस्सा हटाया", "Hamari team ne aapki profile ka ek hissa hataya"],
  "Contact shared": ["संपर्क साझा हुआ", "Contact share hua"],
  "You earned contact credits": ["आपको संपर्क क्रेडिट मिले", "Aapko contact credits mile"],
  "You got free contact credits": ["आपको मुफ़्त संपर्क क्रेडिट मिले", "Aapko free contact credits mile"],
  "A gift for joining with a friend's invite.": ["दोस्त के बुलावे से जुड़ने का तोहफ़ा।", "Dost ke invite se judne ka tohfa."],
  "Family update": ["परिवार की जानकारी", "Family update"],
  "Good news in your journey": ["आपके सफ़र में अच्छी ख़बर", "Aapke safar mein achchi khabar"],
  "New proposal": ["नया प्रस्ताव", "Naya proposal"],
  "Your profile of the day is ready": ["आज की प्रोफ़ाइल तैयार है", "Aaj ki profile taiyaar hai"],
  "Open MyQalb to see who we picked for you.": ["देखें हमने आपके लिए किसे चुना।", "Dekhein humne aapke liye kise chuna."],
  "New members match your preferences": ["नए सदस्य आपकी पसंद से मिलते हैं", "Naye members aapki pasand se milte hain"],
  "See who joined this week.": ["देखें इस हफ़्ते कौन जुड़ा।", "Dekhein is hafte kaun juda."],
  "A proposal is waiting for your answer": ["एक प्रस्ताव आपके जवाब का इंतज़ार कर रहा है", "Ek proposal aapke jawab ka intezaar kar raha hai"],
  "It closes in 2 days unless you answer.": ["जवाब न देने पर यह 2 दिन में बंद हो जाएगा।", "Jawab na dene par yeh 2 din mein band ho jayega."],
  "Finish your profile": ["अपनी प्रोफ़ाइल पूरी करें", "Apni profile poori karein"],
  "Add your photos and ID, then send it for review.": ["अपनी फ़ोटो और ID जोड़ें, फिर जाँच के लिए भेजें।", "Apni photos aur ID jodein, phir review ke liye bhejein."],
  "Your profile is live": ["आपकी प्रोफ़ाइल लाइव है", "Aapki profile live hai"],
  "Members can now see you. Our team will also check it soon.": ["अब सदस्य आपको देख सकते हैं। हमारी टीम जल्द इसे जाँचेगी भी।", "Ab members aapko dekh sakte hain. Hamari team jald ise check bhi karegi."],
  "Your profile was checked": ["आपकी प्रोफ़ाइल जाँच ली गई", "Aapki profile check ho gayi"],
  "Our team checked your profile. Thank you.": ["हमारी टीम ने आपकी प्रोफ़ाइल जाँच ली। शुक्रिया।", "Hamari team ne aapki profile check kar li. Shukriya."],
  "New profile to check": ["जाँचने के लिए नई प्रोफ़ाइल", "Check karne ke liye nayi profile"],
  "A new member is live. Open it to check them.": ["एक नया सदस्य लाइव है। जाँचने के लिए खोलें।", "Ek naya member live hai. Check karne ke liye kholein."],
  "It stays hidden until you check it.": ["आपकी जाँच तक यह छिपी रहेगी।", "Aapke check karne tak yeh chhupi rahegi."],
  "Changes to check": ["जाँचने के लिए बदलाव", "Check karne ke liye badlav"],
  "A member changed their live profile.": ["एक सदस्य ने अपनी लाइव प्रोफ़ाइल बदली है।", "Ek member ne apni live profile badli hai."],
  "A document to check": ["जाँचने के लिए दस्तावेज़", "Check karne ke liye document"],
  "A member sent a new file.": ["एक सदस्य ने नई फ़ाइल भेजी है।", "Ek member ne nayi file bheji hai."],
  "New report": ["नई रिपोर्ट", "Nayi report"],
  "New report, high priority": ["नई रिपोर्ट, बहुत ज़रूरी", "Nayi report, bahut zaroori"],
  "Open it to see what happened.": ["क्या हुआ, देखने के लिए खोलें।", "Kya hua, dekhne ke liye kholein."],
  "A member wrote to the team": ["एक सदस्य ने टीम को लिखा है", "Ek member ne team ko likha hai"],
  "Open the chat to answer.": ["जवाब देने के लिए चैट खोलें।", "Jawab dene ke liye chat kholein."],
  "New community question": ["कम्युनिटी में नया सवाल", "Community mein naya sawal"],
  "Read it before an expert sees it.": ["जानकार तक पहुँचने से पहले इसे पढ़ें।", "Expert tak pahunchne se pehle ise padhein."],
  "Profile held for your check": ["आपकी जाँच के लिए रोकी गई प्रोफ़ाइल", "Aapke check ke liye roki gayi profile"],
  "A new profile has warning signs. It stays hidden until you check it.": ["एक नई प्रोफ़ाइल में चेतावनी के संकेत हैं। जाँच तक यह छिपी रहेगी।", "Ek nayi profile mein warning signs hain. Check tak yeh chhupi rahegi."],
  "Someone visited your profile": ["किसी ने आपकी प्रोफ़ाइल देखी", "Kisi ne aapki profile dekhi"],
  "See who in Activity.": ["एक्टिविटी में देखें कौन।", "Activity mein dekhein kaun."],
  "Proposal update": ["प्रस्ताव की जानकारी", "Proposal update"],
  "Your profile needs attention": ["आपकी प्रोफ़ाइल पर ध्यान दें", "Aapki profile par dhyan dein"],
  "Purchase confirmed": ["ख़रीद की पुष्टि हुई", "Purchase confirm hua"],
  "A gift from the team": ["टीम की ओर से एक तोहफ़ा", "Team ki taraf se ek tohfa"],
  "Purchase refunded": ["ख़रीद की धनवापसी हुई", "Purchase refund hua"],
  "Document approved": ["दस्तावेज़ स्वीकृत", "Document approved"],
  "Document needs attention": ["दस्तावेज़ पर ध्यान दें", "Document par dhyan dein"],
  "Your profile was taken down": ["आपकी प्रोफ़ाइल हटा दी गई", "Aapki profile hata di gayi"],
  "Your changes were not published": ["आपके बदलाव प्रकाशित नहीं हुए", "Aapke changes publish nahi hue"],
  "Your changes are live": ["आपके बदलाव लाइव हैं", "Aapke changes live hain"],
  "Your profile is approved": ["आपकी प्रोफ़ाइल स्वीकृत हुई", "Aapki profile approve hui"],
  "Your profile needs changes": ["आपकी प्रोफ़ाइल में बदलाव चाहिए", "Aapki profile mein changes chahiye"],
  "Your profile is being reviewed": ["आपकी प्रोफ़ाइल की जाँच हो रही है", "Aapki profile ka review ho raha hai"],
  "Your profile is live again": ["आपकी प्रोफ़ाइल फिर से लाइव है", "Aapki profile phir se live hai"],
  "New match": ["नया मैच", "Naya match"],
  "New message": ["नया संदेश", "Naya message"],
  "Meeting proposed": ["मुलाक़ात का प्रस्ताव", "Meeting ka proposal"],
  "Meeting update": ["मुलाक़ात की जानकारी", "Meeting update"],
  "Someone you added said yes": ["आपके जोड़े हुए किसी ने हाँ कहा", "Aapke add kiye hue kisi ne haan kaha"],
  "They are now filling in their profile.": ["वे अब अपनी प्रोफ़ाइल भर रहे हैं।", "Woh ab apni profile bhar rahe hain."],
  "You earned points": ["आपको पॉइंट मिले", "Aapko points mile"],
  "A profile you brought has been live for a week.": ["आपकी लाई हुई एक प्रोफ़ाइल एक हफ़्ते से लाइव है।", "Aapki laayi hui ek profile ek hafte se live hai."],
  "Open the app to see more.": ["और जानने के लिए ऐप खोलें।", "Aur jaanne ke liye app kholein."],
  "You have a new message.": ["आपके लिए एक नया संदेश है।", "Aapke liye ek naya message hai."],
  "Interest is mutual. Add your wali to start the chat.": ["रुचि दोनों तरफ़ से है। बात शुरू करने के लिए अपने वली को जोड़ें।", "Interest dono taraf se hai. Chat shuru karne ke liye apne wali ko jodein."],
  "Interest is mutual. The chat opens once her wali joins.": ["रुचि दोनों तरफ़ से है। उनके वली के जुड़ते ही चैट खुल जाएगी।", "Interest dono taraf se hai. Unke wali ke judte hi chat khul jayegi."],
  "Chat is open": ["चैट खुल गई", "Chat khul gayi"],
  "Her wali has joined. You can start talking now.": ["उनके वली जुड़ गए हैं। अब आप बात शुरू कर सकते हैं।", "Unke wali jud gaye hain. Ab aap baat shuru kar sakte hain."],
  "Interest is mutual. Chat is now open.": ["रुचि दोनों तरफ़ से है। अब बात शुरू हो सकती है।", "Interest dono taraf se hai. Ab chat khul gayi hai."],
  "Your proposal was accepted": ["आपका प्रस्ताव स्वीकार हुआ", "Aapka proposal accept hua"],
  "End one of your conversations to start this one. It waits a few days for you.": [
    "इसे शुरू करने के लिए अपनी एक बातचीत बंद करें। यह कुछ दिन आपका इंतज़ार करेगी।",
    "Ise shuru karne ke liye apni ek baat-cheet band karein. Yeh kuch din aapka intezaar karegi.",
  ],
  "The chat opens once they make room. We will tell you.": [
    "उनके जगह बनाते ही बातचीत खुल जाएगी। हम आपको बताएँगे।",
    "Unke jagah banate hi chat khul jayegi. Hum aapko batayenge.",
  ],
  "A conversation has ended": ["एक बातचीत बंद हुई", "Ek baat-cheet band hui"],
  "It was closed with respect. May Allah write what is best for you.": [
    "इसे इज़्ज़त से बंद किया गया। अल्लाह आपके लिए ख़ैर लिखे।",
    "Ise izzat se band kiya gaya. Allah aapke liye khair likhe.",
  ],
  "A quiet conversation was closed": ["एक शांत बातचीत बंद हुई", "Ek khamosh baat-cheet band hui"],
  "No messages for a long while, so it closed to make room.": [
    "काफ़ी समय से कोई संदेश नहीं था, इसलिए जगह बनाने के लिए यह बंद हो गई।",
    "Kaafi samay se koi message nahi tha, isliye jagah banane ke liye yeh band ho gayi.",
  ],
  "A match could not start": ["एक मैच शुरू नहीं हो सका", "Ek match shuru nahi ho saka"],
  "There was no room for this chat in time.": ["समय पर इस बातचीत के लिए जगह नहीं बनी।", "Waqt par is chat ke liye jagah nahi bani."],
  "The MyQalb team replied": ["MyQalb टीम ने जवाब दिया", "MyQalb team ne jawab diya"],
  "Open the chat to read it.": ["पढ़ने के लिए चैट खोलें।", "Padhne ke liye chat kholein."],
  "A relationship advisor answered your question.": ["रिश्ते के सलाहकार ने आपके सवाल का जवाब दिया।", "Rishte ke salahkaar ne aapke sawal ka jawab diya."],
  "A legal expert answered your question.": ["एक क़ानूनी जानकार ने आपके सवाल का जवाब दिया।", "Ek legal expert ne aapke sawal ka jawab diya."],
  "A new question for you": ["आपके लिए एक नया सवाल", "Aapke liye ek naya sawal"],
  "Open it to read it and answer.": ["पढ़ने और जवाब देने के लिए खोलें।", "Padhne aur jawab dene ke liye kholein."],
  "Your answer is published": ["आपका जवाब पहुँच गया", "Aapka jawab pahunch gaya"],
  "Our team read it and sent it on.": ["हमारी टीम ने इसे पढ़कर आगे भेज दिया।", "Hamari team ne ise padh kar aage bhej diya."],
  "Your answer came back": ["आपका जवाब वापस आया है", "Aapka jawab wapas aaya hai"],
  "Read the note from our team, then send it again.": [
    "हमारी टीम का नोट पढ़ें, फिर दोबारा भेजें।", "Hamari team ka note padhein, phir dobara bhejein.",
  ],
  "Your answer was taken down": ["आपका जवाब हटा दिया गया", "Aapka jawab hata diya gaya"],
  "Write to our team if you want to know more.": ["ज़्यादा जानने के लिए हमारी टीम को लिखें।", "Zyada jaanne ke liye hamari team ko likhein."],
  "Your question was answered": ["आपके सवाल का जवाब आ गया", "Aapke sawal ka jawab aa gaya"],
  "A scholar answered your question with references.": [
    "एक आलिम ने हवालों के साथ आपके सवाल का जवाब दिया।",
    "Ek Alim ne hawalon ke saath aapke sawal ka jawab diya.",
  ],
  "Your question could not be taken": ["आपका सवाल लिया नहीं जा सका", "Aapka sawal liya nahi ja saka"],
  "Open it to see why.": ["वजह देखने के लिए खोलें।", "Wajah dekhne ke liye kholein."],
};

/** [text] in the member's language. Unknown text and unknown languages stay in English. */
export function localizePush(text: string, lang: unknown): string {
  const row = PUSH_TEXT[text];
  if (!row) return text;
  return lang === 'hi' ? row[0] : lang === 'hinglish' ? row[1] : text;
}

/** A profile can be sent for review from these stages. */
export const canSubmit = (stage: string): boolean =>
  ['draft', 'rejected', 'changes_requested'].includes(stage);

/** Taken down by the team before, so the next one waits for the team instead of going live at once. */
export const needsReviewFirst = (stage: string): boolean => ['rejected', 'changes_requested'].includes(stage);

/** What `accounts/{uid}` says about whether a member may be seen and may act. */
export interface Standing { stage?: string; held?: boolean; suspended?: boolean; paused?: boolean }

/**
 * Whether an approval still stands. A sign-in token keeps saying "approved" for
 * up to an hour after the team took it back; the account does not.
 */
export const inGoodStanding = (a: Standing | undefined): boolean =>
  a?.suspended !== true && a?.held !== true && (a?.stage === undefined || a.stage === 'approved');

/** Whether an approved profile is shown to others: never while held or suspended, nor while its owner paused it. */
export const showsProfile = (a: Standing | undefined): boolean => inGoodStanding(a) && a?.paused !== true;

/** The Verified badge needs both of these checked by the team. */
export const isVerified = (approvedDocs: unknown): boolean =>
  Array.isArray(approvedDocs) && approvedDocs.includes('name-proof') && approvedDocs.includes('education-proof');

export type ReviewDecision = 'approve' | 'changes' | 'reject';
export const isReviewDecision = (v: unknown): v is ReviewDecision =>
  v === 'approve' || v === 'changes' || v === 'reject';

/** A photo taken in the app at that moment, for verification only. Never on a profile. */
export const LIVE_PHOTO = 'live-photo';
export const DOC_TYPES = ['name-proof', 'education-proof', 'employment-proof', LIVE_PHOTO];
export type DocDecision = 'approve' | 'reject' | 'resubmit';
export const DOC_OUTCOME: Record<DocDecision, string> = {
  approve: 'approved', reject: 'rejected', resubmit: 'resubmission_required',
};

/** Only a document waiting for a decision can receive one. */
export const documentAwaitsReview = (status: unknown): boolean =>
  status === 'pending' || status === 'under_review';

/** An approved document stays approved until a reviewer says otherwise. */
export const canUploadDocument = (status: unknown): boolean => status !== 'approved';

/** A document a reviewer turned down. An admin may still change their mind. */
export const documentTurnedDown = (status: unknown): boolean =>
  status === 'rejected' || status === 'resubmission_required';

/** Earlier uploads kept on a document, so staff can compare them with the new one. */
export const MAX_EARLIER_UPLOADS = 5;

/** One upload of a document. `replaced` means the member sent a new one before anyone decided. */
export interface DocUpload { paths: string[]; status: string; reason: string | null; submittedAt: unknown; reviewedAt: unknown; capture?: LiveCapture }

/** When and where a live photo was taken. `mocked`: the phone said an app gave it a made-up place. */
export interface LiveCapture { at: number; lat: number; lng: number; accuracy: number; place: string; mocked: boolean }

/** A live photo is sent soon after it is taken, so an older one, or a phone with a wrong clock, is refused. */
export const LIVE_PHOTO_MAX_AGE_MS = 30 * 60000;
const LIVE_PHOTO_CLOCK_AHEAD_MS = 5 * 60000;

/** What the app says about a live photo, checked, or why it is refused. */
export function parseLiveCapture(raw: unknown, now: number): LiveCapture | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const num = (v: unknown, max: number): v is number => typeof v === 'number' && Number.isFinite(v) && Math.abs(v) <= max;
  if (!num(d.lat, 90) || !num(d.lng, 180) || !num(d.accuracy, 1000000)) return 'Turn on location, then take the photo again.';
  if (typeof d.at !== 'number' || !Number.isFinite(d.at)) return 'Turn on automatic date and time, then take the photo again.';
  if (d.at > now + LIVE_PHOTO_CLOCK_AHEAD_MS || d.at < now - LIVE_PHOTO_MAX_AGE_MS) {
    return 'This photo is too old, or the time on your phone is wrong. Check the date and time, then take it again.';
  }
  const round = (v: number) => Math.round(v * 1e5) / 1e5;
  return {
    at: d.at, lat: round(d.lat), lng: round(d.lng), accuracy: Math.round(Math.abs(d.accuracy)),
    place: typeof d.place === 'string' ? d.place.trim().slice(0, 120) : '', mocked: d.mocked === true,
  };
}

/** What an upload is called: the name of its first file, which is never used twice. */
export const uploadId = (paths: unknown): string =>
  (Array.isArray(paths) && typeof paths[0] === 'string' ? paths[0].split('/').pop() ?? '' : '');

const earlierOf = (d: Record<string, any> | undefined): DocUpload[] => (Array.isArray(d?.previous) ? d!.previous : []);

/** The earlier upload of [d] called [id]. */
export const earlierUpload = (d: Record<string, any> | undefined, id: string): DocUpload | undefined =>
  earlierOf(d).find((u) => uploadId(u.paths) === id);

/** The earlier uploads of [d] once [nextPaths] takes the place of its file, newest first. */
export function uploadsAfter(d: Record<string, any> | undefined, nextPaths: string[]): DocUpload[] {
  const now: DocUpload[] = uploadId(d?.paths) === '' ? [] : [{
    paths: d!.paths, status: documentTurnedDown(d!.status) ? d!.status : 'replaced',
    reason: d!.rejectionReason ?? null, submittedAt: d!.submittedAt ?? null,
    reviewedAt: documentTurnedDown(d!.status) ? d!.reviewedAt ?? null : null,
    ...(d!.capture ? { capture: d!.capture } : {}),
  }];
  const next = uploadId(nextPaths);
  return [...now, ...earlierOf(d)].filter((u) => uploadId(u.paths) !== next).slice(0, MAX_EARLIER_UPLOADS);
}

/** The uploads of a document as staff see them in a list. Never a path. */
export function uploadList(d: Record<string, any>) {
  const at = (v: any): number | null => (typeof v?.toMillis === 'function' ? v.toMillis() : null);
  return {
    upload: uploadId(d.paths) || null, ...(d.capture ? { capture: d.capture as LiveCapture } : {}),
    previous: earlierOf(d).map((u) => ({
      upload: uploadId(u.paths), count: u.paths.length, status: u.status, reason: u.reason ?? null, submittedAt: at(u.submittedAt),
      ...(u.capture ? { capture: u.capture } : {}),
    })),
  };
}

export const PHOTO_TYPES = ['image/jpeg', 'image/png', 'image/webp'];
export const DOCUMENT_TYPES = [...PHOTO_TYPES, 'application/pdf'];
export const MAX_UPLOAD_BYTES = 10 * 1024 * 1024;

/** The real type of a file from its first bytes. Client-declared types prove nothing. */
export function sniffType(b: Uint8Array): string | null {
  const at = (i: number, ...v: number[]) => v.every((x, j) => b[i + j] === x);
  if (at(0, 0xff, 0xd8, 0xff)) return 'image/jpeg';
  if (at(0, 0x89, 0x50, 0x4e, 0x47)) return 'image/png';
  if (at(0, 0x52, 0x49, 0x46, 0x46) && at(8, 0x57, 0x45, 0x42, 0x50)) return 'image/webp';
  if (at(0, 0x25, 0x50, 0x44, 0x46)) return 'application/pdf';
  return null;
}

const TRANSITIONS: Record<ProposalStatus, ProposalStatus[]> = {
  pending: ['accepted', 'declined', 'withdrawn', 'expired'],
  accepted: [],
  declined: [],
  withdrawn: [],
  expired: [],
};

export function canTransition(from: ProposalStatus, to: ProposalStatus): boolean {
  return TRANSITIONS[from].includes(to);
}

/** Only the recipient answers; only the sender withdraws. */
export function actorAllowed(
  actor: string, proposal: { from: string; to: string }, to: ProposalStatus,
): boolean {
  if (to === 'accepted' || to === 'declined') return actor === proposal.to;
  if (to === 'withdrawn') return actor === proposal.from;
  return false;
}

/** Proposals and contact requests only run between a man and a woman. */
export function gendersCompatible(a: unknown, b: unknown): boolean {
  return (a === 'male' && b === 'female') || (a === 'female' && b === 'male');
}

/** Codes avoid look-alike characters, so they survive being read aloud. */
const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

export function makeCode(random: () => number, length = 6): string {
  let out = '';
  for (let i = 0; i < length; i++) out += CODE_ALPHABET[Math.floor(random() * CODE_ALPHABET.length)];
  return out;
}

export function normalizeCode(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const code = raw.trim().toUpperCase();
  return /^[A-Z0-9]{6}$/.test(code) ? code : null;
}

/** Credits an inviter earns, stopping at the lifetime cap. */
export function inviteReward(earnedSoFar: number | undefined, limits: Limits): number {
  return Math.min(limits.inviteRewardCredits, Math.max(0, limits.inviteRewardCap - (earnedSoFar ?? 0)));
}

export const FAMILY_OPINIONS = ['good', 'discuss', 'no'];

/** Only permissions with a real, enforced feature behind them. */
/** `read_chats` lets a guardian read and write in the member's open chats. Both people in a chat are told. */
export const FAMILY_PERMISSIONS = ['view_shortlist', 'view_profile', 'view_proposals', 'manage_proposals', 'read_chats'];
export const DEFAULT_FAMILY_PERMISSIONS = ['view_shortlist'];
export const FAMILY_RELATIONSHIPS = ['father', 'mother', 'brother', 'sister', 'uncle', 'aunt', 'guardian', 'other'];
/** Who counts as the wali a new chat needs: men of the family, or a guardian. Same list as `waliRelationships` in the app. */
export const WALI_RELATIONSHIPS = ['father', 'brother', 'uncle', 'guardian'];
export const FAMILY_INVITE_DAYS = 7;
export const FAMILY_INVITE_RESENDS = 3;

export const validPermissions = (v: unknown): v is string[] =>
  Array.isArray(v) && v.every((p) => FAMILY_PERMISSIONS.includes(p));

/** Phone numbers and codes are compared by hash, so neither is stored. */
export const hashOf = (value: string): string => createHash('sha256').update(value).digest('hex');

export const RECENT_SIGN_IN_MS = 10 * 60 * 1000;
export const recentlySignedIn = (signedInAt: number, now: number): boolean =>
  now - signedInAt <= RECENT_SIGN_IN_MS;

export const PHOTO_URL_MINUTES = 60;

export interface ScoreInput {
  age?: number; country?: string; location?: string; sect?: string; caste?: string;
  marriageReadiness?: string; maritalStatus?: string; partnerCaste?: string;
  prayer?: string; practices?: string[]; children?: string; education?: string; profession?: string;
  familyValues?: string; familyType?: string; language?: string;
}

/** Roughly how far a qualification goes: 4 doctorate, 3 master's, 2 bachelor's, 1 other, 0 unknown. */
export function degreeLevel(qualification?: string): number {
  const q = (qualification ?? '').trim().toLowerCase().replace(/[.\s]/g, '');
  if (q === '') return 0;
  if (/^(phd|dphil|doctor|doctorate|dm|mch)/.test(q)) return 4;
  if (/^(m[a-z]*|ms|md|mba|mtech|llm|ca|cs|cfa|pgd)/.test(q) && !/^(mbbs|matric)/.test(q)) return 3;
  if (/^(b[a-z]*|mbbs|llb|graduate|ba|bsc|bcom)/.test(q)) return 2;
  return 1;
}

/** How much two lists share, from 0 to 1. */
function overlap(a?: string[], b?: string[]): number {
  if (!a?.length || !b?.length) return 0;
  const x = new Set(a.map((v) => v.toLowerCase()));
  const shared = b.filter((v) => x.has(v.toLowerCase())).length;
  return shared / Math.max(a.length, b.length);
}

/**
 * How well two profiles fit, from shared details only, as a percentage from
 * 40 to 98. Six parts out of 100: deen 25, stage of life 20, place 20,
 * education and work 15, family 10, language 5, and 5 for the caste this
 * member said they would like. Nothing about looks, income or skin.
 */
export function matchScore(me: ScoreInput, them: ScoreInput): number {
  const same = (a?: string, b?: string) => !!a && !!b && a.trim().toLowerCase() === b.trim().toLowerCase();
  const part = (s: string | undefined, i: number) => (s ?? '').split(',')[i]?.trim().toLowerCase() ?? '';
  let raw = 0;
  // Deen.
  if (same(me.sect, them.sect)) raw += 12;
  if (same(me.prayer, them.prayer)) raw += 8;
  raw += Math.round(5 * overlap(me.practices, them.practices));
  // Stage of life.
  if (same(me.marriageReadiness, them.marriageReadiness)) raw += 8;
  if (same(me.maritalStatus, them.maritalStatus)) raw += 5;
  if (same(me.children, them.children)) raw += 2;
  if (me.age !== undefined && them.age !== undefined) {
    const gap = Math.abs(me.age - them.age);
    raw += gap <= 5 ? 5 : gap <= 8 ? 2 : 0;
  }
  // Place: the same town, else the same state, else the same country.
  if (part(me.location, 0) !== '' && part(me.location, 0) === part(them.location, 0)) raw += 20;
  else if (part(me.location, 1) !== '' && part(me.location, 1) === part(them.location, 1)) raw += 12;
  else if (same(me.country, them.country)) raw += 6;
  // Education and work.
  const [mine, theirs] = [degreeLevel(me.education), degreeLevel(them.education)];
  if (mine > 0 && theirs > 0) raw += mine === theirs ? 8 : Math.abs(mine - theirs) === 1 ? 5 : 0;
  if (same(me.profession, them.profession)) raw += 7;
  // Family.
  if (same(me.familyValues, them.familyValues)) raw += 6;
  if (same(me.familyType, them.familyType)) raw += 4;
  if (same(me.language, them.language)) raw += 5;
  if (me.partnerCaste && them.caste && me.partnerCaste === them.caste) raw += 5;
  return Math.min(98, Math.round(40 + raw * 0.6));
}

/** The fit both ways: the lower of the two, since a proposal needs both to say yes. */
export const mutualScore = (a: ScoreInput, b: ScoreInput): number => Math.min(matchScore(a, b), matchScore(b, a));

/** Counters kept on a profile about the proposals it receives. Never shown to members. */
export interface Attention { pendingIn?: number; answeredIn?: number; expiredIn?: number }

/**
 * Less of a member who already has many proposals waiting, so a few profiles
 * are not flooded while others go unseen; and less of one who lets proposals
 * expire unanswered. Declining is an answer and costs nothing.
 */
export function attentionAdjust(a: Attention): number {
  const pending = Math.max(0, a.pendingIn ?? 0);
  const answered = Math.max(0, a.answeredIn ?? 0);
  const expired = Math.max(0, a.expiredIn ?? 0);
  let adjust = pending >= 10 ? -8 : pending >= 5 ? -4 : 0;
  if (answered + expired >= 3) adjust -= Math.round(10 * (expired / (answered + expired)));
  return adjust;
}

/** A little more for a profile that is complete and checked. */
export function qualityBonus(d: { aboutMe?: string; photoCount?: number; verifiedDocs?: string[] }): number {
  let bonus = 0;
  if ((d.aboutMe ?? '').trim().length >= 40) bonus += 2;
  if ((d.photoCount ?? 0) >= 2) bonus += 2;
  if ((d.verifiedDocs ?? []).includes('name-proof')) bonus += 3;
  return bonus;
}

/**
 * Keeps the order, but avoids three in a row from the same town: the next
 * one from elsewhere, among the following few, moves up.
 */
export function diversify<T>(items: T[], keyOf: (t: T) => string, look = 4): T[] {
  const rest = [...items];
  const out: T[] = [];
  while (rest.length > 0) {
    const n = out.length;
    const repeat = n >= 2 && keyOf(out[n - 1]) !== '' && keyOf(out[n - 1]) === keyOf(out[n - 2]);
    let i = 0;
    if (repeat) {
      const j = rest.slice(0, look + 1).findIndex((t) => keyOf(t) !== keyOf(out[n - 1]));
      if (j > 0) i = j;
    }
    out.push(rest.splice(i, 1)[0]);
  }
  return out;
}

/** The value every picker uses for "any". */
export const ANY = 'No preference';

/**
 * Who a member is looking for. Private: it is stored on their own profile and
 * never leaves the server in anyone else's card. An unset field means any.
 */
export interface PartnerPrefs {
  partnerMinAge?: number; partnerMaxAge?: number;
  partnerMaritalStatuses?: string[]; partnerSects?: string[];
  partnerCaste?: string; partnerCasteStrict?: boolean;
  /** States the member would like a partner from, matched against both their addresses. */
  partnerStates?: string[]; partnerStatesStrict?: boolean;
}

export const PARTNER_PREF_KEYS: (keyof PartnerPrefs)[] = [
  'partnerMinAge', 'partnerMaxAge', 'partnerMaritalStatuses', 'partnerSects', 'partnerCaste', 'partnerCasteStrict',
  'partnerStates', 'partnerStatesStrict',
];
/** How far up Today a profile from a state the viewer asked for moves. More than recency and activity together. */
export const PREFERRED_STATE_BONUS = 15;
export const PREF_AGE_MIN = 18;
export const PREF_AGE_MAX = 70;
const PREF_LIST_MAX = 10;
const PREF_TEXT_MAX = 40;

/** Values a partner caste can hold that mean "no caste preference". */
const NO_CASTE_PREFERENCE = new Set(['', ANY, 'Beyond Caste', 'Prefer not to say']);

/** The caste a member asked for, or undefined when they have no preference. */
export function wantedCaste(p: PartnerPrefs): string | undefined {
  const c = (p.partnerCaste ?? '').trim();
  return NO_CASTE_PREFERENCE.has(c) ? undefined : c;
}

/**
 * The valid preferences in [raw], and what was wrong with the rest. Stored
 * profiles are read through this too, so a bad value can never break matching.
 */
export function parsePartnerPrefs(raw: unknown): { prefs: PartnerPrefs; problems: string[] } {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const prefs: PartnerPrefs = {};
  const problems: string[] = [];
  const age = (key: 'partnerMinAge' | 'partnerMaxAge') => {
    const v = d[key];
    if (v === undefined || v === null) return;
    if (typeof v === 'number' && Number.isInteger(v) && v >= PREF_AGE_MIN && v <= PREF_AGE_MAX) prefs[key] = v;
    else problems.push(`${key} must be a whole number from ${PREF_AGE_MIN} to ${PREF_AGE_MAX}`);
  };
  age('partnerMinAge');
  age('partnerMaxAge');
  if (prefs.partnerMinAge !== undefined && prefs.partnerMaxAge !== undefined && prefs.partnerMinAge > prefs.partnerMaxAge) {
    problems.push('The youngest age must not be above the oldest');
    delete prefs.partnerMinAge;
    delete prefs.partnerMaxAge;
  }
  const list = (key: 'partnerMaritalStatuses' | 'partnerSects' | 'partnerStates') => {
    const v = d[key];
    if (v === undefined || v === null) return;
    const ok = Array.isArray(v) && v.length <= PREF_LIST_MAX &&
      v.every((x) => typeof x === 'string' && x.trim() !== '' && x.length <= PREF_TEXT_MAX);
    if (!ok) {
      problems.push(`${key} must be up to ${PREF_LIST_MAX} short values`);
      return;
    }
    const values = [...new Set((v as string[]).map((x) => x.trim()))].filter((x) => x !== ANY);
    if (values.length > 0) prefs[key] = values;
  };
  list('partnerMaritalStatuses');
  list('partnerSects');
  list('partnerStates');
  const caste = d.partnerCaste;
  if (caste !== undefined && caste !== null) {
    if (typeof caste === 'string' && caste.length <= PREF_TEXT_MAX) {
      if (caste.trim() !== '') prefs.partnerCaste = caste.trim();
    } else {
      problems.push(`partnerCaste must be up to ${PREF_TEXT_MAX} characters`);
    }
  }
  const flag = (key: 'partnerCasteStrict' | 'partnerStatesStrict') => {
    const v = d[key];
    if (v === undefined || v === null) return;
    if (typeof v === 'boolean') {
      if (v) prefs[key] = true;
    } else {
      problems.push(`${key} must be true or false`);
    }
  };
  flag('partnerCasteStrict');
  flag('partnerStatesStrict');
  // "Only these states" means nothing without states.
  if (!prefs.partnerStates) delete prefs.partnerStatesStrict;
  return { prefs, problems };
}

/**
 * What one member can see of another for matching. Caste is blank when hidden.
 * [states] holds the state of their permanent address and of their current one.
 */
export interface Seen { age: number; maritalStatus?: string; sect?: string; caste?: string; states?: string[] }

/** Whether one of [states] is one the member asked for. False when they asked for none. */
export function inWantedState(prefs: PartnerPrefs, states: string[] | undefined): boolean {
  if (!prefs.partnerStates?.length || !states?.length) return false;
  const wanted = new Set(prefs.partnerStates.map((s) => s.trim().toLowerCase()));
  return states.some((s) => wanted.has(s.trim().toLowerCase()));
}

/** The lift on Today for a profile from a state the viewer asked for. */
export const stateBonus = (prefs: PartnerPrefs | undefined, states: string[] | undefined): number =>
  prefs && inWantedState(prefs, states) ? PREFERRED_STATE_BONUS : 0;

export const seenCaste = (d: { caste?: unknown; showCaste?: unknown }): string =>
  d.showCaste === false || typeof d.caste !== 'string' ? '' : d.caste;

/**
 * Whether [them] is someone a member with [prefs] asked to see. A preference
 * on sect or marital status excludes anyone who has not given one. A strict
 * caste also excludes anyone who keeps their caste hidden, so a hidden caste
 * can never be worked out from who appears.
 */
export function fitsPrefs(prefs: PartnerPrefs, them: Seen): boolean {
  if (prefs.partnerMinAge !== undefined && them.age < prefs.partnerMinAge) return false;
  if (prefs.partnerMaxAge !== undefined && them.age > prefs.partnerMaxAge) return false;
  if (prefs.partnerMaritalStatuses?.length && !prefs.partnerMaritalStatuses.includes(them.maritalStatus ?? '')) return false;
  if (prefs.partnerSects?.length && !prefs.partnerSects.includes(them.sect ?? '')) return false;
  const caste = wantedCaste(prefs);
  if (prefs.partnerCasteStrict === true && caste !== undefined && them.caste !== caste) return false;
  if (prefs.partnerStatesStrict === true && prefs.partnerStates?.length && !inWantedState(prefs, them.states)) return false;
  return true;
}

/**
 * Nearly what [prefs] asked for: age up to [years] outside the range, all
 * else as asked. Offered, labelled, only once the strict deck runs out.
 */
export function fitsLoosely(prefs: PartnerPrefs, them: Seen, years = 2): boolean {
  return fitsPrefs({
    ...prefs,
    partnerMinAge: prefs.partnerMinAge === undefined ? undefined : prefs.partnerMinAge - years,
    partnerMaxAge: prefs.partnerMaxAge === undefined ? undefined : prefs.partnerMaxAge + years,
  }, them);
}

/**
 * Not a strict fit, but nearly what the viewer [a] asked for. What [b] asked
 * for still holds in full: nobody is shown to someone outside their own range.
 */
export function nearlyCompatible(a: { prefs: PartnerPrefs; seen: Seen }, b: { prefs: PartnerPrefs; seen: Seen }): boolean {
  return !mutuallyCompatible(a, b) && fitsLoosely(a.prefs, b.seen) && fitsPrefs(b.prefs, a.seen);
}

/** Both people fit what the other is looking for. */
export function mutuallyCompatible(a: { prefs: PartnerPrefs; seen: Seen }, b: { prefs: PartnerPrefs; seen: Seen }): boolean {
  return fitsPrefs(a.prefs, b.seen) && fitsPrefs(b.prefs, a.seen);
}

/** How far outside an age range people are still shown while matching is relaxed. */
export const RELAXED_AGE_YEARS = 5;
/** How far down Today someone moves when the viewer is not who they asked for. */
export const NOT_THEIR_PREFERENCE = 30;

/**
 * What still holds while matching is relaxed: an age near the range, and the
 * "only this caste" and "only these states" a member switched on themselves.
 * Sect and marital status then only change the order.
 */
export function fitsRelaxed(prefs: PartnerPrefs, them: Seen): boolean {
  return fitsLoosely({ ...prefs, partnerMaritalStatuses: undefined, partnerSects: undefined }, them, RELAXED_AGE_YEARS);
}

/**
 * How [b] stands on [a]'s Today. 'fit': who [a] asked for. 'near': shown after
 * them, marked as outside [a]'s preferences. Null: not shown. [penalty] is how
 * far down they go when [a] is not who [b] asked for. That is never said to
 * [a], as preferences are private.
 */
export function deckStanding(
  a: { prefs: PartnerPrefs; seen: Seen }, b: { prefs: PartnerPrefs; seen: Seen }, relaxed: boolean,
): { fit: 'fit' | 'near'; penalty: number } | null {
  if (!relaxed) {
    if (mutuallyCompatible(a, b)) return { fit: 'fit', penalty: 0 };
    return nearlyCompatible(a, b) ? { fit: 'near', penalty: 0 } : null;
  }
  if (!fitsRelaxed(a.prefs, b.seen) || !fitsRelaxed(b.prefs, a.seen)) return null;
  return { fit: fitsPrefs(a.prefs, b.seen) ? 'fit' : 'near', penalty: fitsPrefs(b.prefs, a.seen) ? 0 : NOT_THEIR_PREFERENCE };
}

/**
 * Deck order: how much two people have in common first, then a little for a
 * profile that is new or was active lately, so new members are still seen.
 */
export function rankScore(match: number, approvedAt: number | undefined, lastActiveAt: number | undefined, now: number): number {
  const day = 86400000;
  let rank = match;
  if (approvedAt !== undefined && now - approvedAt < 7 * day) rank += 6;
  if (lastActiveAt !== undefined) {
    if (now - lastActiveAt < 3 * day) rank += 6;
    else if (now - lastActiveAt < 14 * day) rank += 3;
  }
  return rank;
}

/**
 * The full deck order for one profile: the fit, how new and active it is, how
 * complete it is, and how much attention it already has.
 */
export function deckRank(match: number, d: {
  approvedAt?: number; lastActiveAt?: number; aboutMe?: string; photoCount?: number; verifiedDocs?: string[];
} & Attention, now: number): number {
  return rankScore(match, d.approvedAt, d.lastActiveAt, now) + qualityBonus(d) + attentionAdjust(d);
}

/**
 * Where the next page starts: below the approval time [at], after [skip]
 * ranked profiles of that window. Opaque to the app.
 */
/** Past the strict deck, into profiles that nearly fit. */
export interface DeckCursor { at: number; skip: number; loose?: boolean }

/** Null for a value that is not a cursor. A missing cursor starts at [now]. */
export function parseCursor(raw: unknown, now: number): DeckCursor | null {
  if (raw === undefined || raw === null) return { at: now, skip: 0 };
  // Apps built before ranking send the approval time alone.
  if (typeof raw === 'number') return Number.isSafeInteger(raw) && raw > 0 ? { at: raw, skip: 0 } : null;
  if (typeof raw !== 'string') return null;
  const m = /^(n?)(\d{1,15})\.(\d{1,4})$/.exec(raw);
  return m ? { at: Number(m[2]), skip: Number(m[3]), ...(m[1] ? { loose: true } : {}) } : null;
}

export const formatCursor = (c: DeckCursor): string => `${c.loose ? 'n' : ''}${c.at}.${c.skip}`;

export const pairId = (a: string, b: string): string => [a, b].sort().join('_');

/** What the chat limit needs to know about one match. */
export interface ChatSlot { status?: string; waitingFor?: string }

/**
 * Whose wali a new chat needs: the woman's. Not when her family runs the
 * profile, as then it is the family who writes.
 */
export const needsWali = (profile: { gender?: unknown; selfManaged?: unknown } | undefined): boolean =>
  profile?.gender === 'female' && profile.selfManaged !== false;

/**
 * Places [uid] is using. An open chat takes one place on each side. A match
 * waiting for someone to make room takes a place only from the one who
 * accepted, who has room; the one it waits for has none to give yet.
 */
export function chatSlotsUsed(matches: ChatSlot[], uid: string): number {
  return matches.filter((m) => m.status === 'active' || (m.status === 'waiting' && m.waitingFor !== uid)).length;
}

/** An open chat closes after [idleDays] with no message, counted from when it opened if none was sent. */
export function isChatIdle(lastAt: number | undefined, openedAt: number | undefined, nowMillis: number, idleDays: number): boolean {
  const since = lastAt ?? openedAt;
  return since !== undefined && nowMillis - since >= idleDays * 86400000;
}
export const proposalId = (from: string, to: string): string => `${from}_${to}`;

export function dayKey(now: Date): string {
  return now.toISOString().slice(0, 10);
}

export function monthKey(now: Date): string {
  return now.toISOString().slice(0, 7);
}

/** Counter value for [key], treating a stale key as zero. */
export function countFor(storedKey: string | undefined, count: number | undefined, key: string): number {
  return storedKey === key ? count ?? 0 : 0;
}

/** The counting period a free profile view belongs to. */
export function windowKey(window: ViewWindow, now: Date): string {
  if (window === 'day') return dayKey(now);
  if (window === 'month') return monthKey(now);
  return 'total';
}

export function viewsLeft(limit: number, used: number): number {
  return Math.max(0, limit - used);
}

export function ageOn(dobMillis: number, now: Date): number {
  const dob = new Date(dobMillis);
  let age = now.getUTCFullYear() - dob.getUTCFullYear();
  const before = now.getUTCMonth() < dob.getUTCMonth() ||
    (now.getUTCMonth() === dob.getUTCMonth() && now.getUTCDate() < dob.getUTCDate());
  if (before) age--;
  return age;
}

/** The youngest a bride and a groom may be: the ages for marriage in India. The app has the same in `lib/models/marriage_age.dart`. */
export const BRIDE_MIN_AGE = 18;
export const GROOM_MIN_AGE = 21;

/** The youngest age for [gender]. The *Minimum age* setting can only raise it. */
export function minAgeFor(gender: unknown, limits: Limits): number {
  return Math.max(gender === 'male' ? GROOM_MIN_AGE : BRIDE_MIN_AGE, limits.minAge);
}

/** The first app that asks for a date of birth when the account is made. */
export const DOB_FIRST_BUILD = 20;

/**
 * Why someone without a profile may not look around, or null. An app from
 * before [DOB_FIRST_BUILD] never asked, so a missing date only counts once the
 * *Oldest app allowed* setting has closed those.
 */
export function lookAroundProblem(d: { gender?: unknown; dateOfBirth?: unknown }, limits: Limits, now: Date): string | null {
  if (typeof d.dateOfBirth !== 'number' && limits.minAppBuild < DOB_FIRST_BUILD) return null;
  return ageProblem(d, limits, now);
}

/** What is wrong with the age in a draft that has a date of birth, or null. */
export function ageProblem(d: { gender?: unknown; dateOfBirth?: unknown }, limits: Limits, now: Date): string | null {
  // A date that is not a real one has no age, and would pass a plain "younger than" check.
  const age = typeof d.dateOfBirth === 'number' ? ageOn(d.dateOfBirth, now) : NaN;
  if (Number.isNaN(age)) return 'Date of birth is required';
  const min = minAgeFor(d.gender, limits);
  if (age < min) return `${d.gender === 'male' ? 'A groom' : d.gender === 'female' ? 'A bride' : 'You'} must be at least ${min}`;
  return age > MAX_AGE ? 'Check your date of birth' : null;
}

export interface Draft {
  email?: string;
  fullName?: string; gender?: string; maritalStatus?: string; marriageReadiness?: string;
  homeCity?: string; homeCountry?: string; dateOfBirth?: number; caste?: string; height?: string;
  almaMaters?: string[]; qualification?: string; qualificationGraduate?: boolean;
  profession?: string; photos?: string[]; subjectPhone?: string;
  managedBy?: string; intentConfirmed?: boolean; dataConsent?: boolean; candidateConsent?: boolean;
  madhab?: string;
}

/** Schools of thought a member can choose. "None" is a real answer, so every profile has one. */
export const MADHABS = ['Hanafi', "Shafi'i", 'Maliki', 'Hanbali', 'Salafi', 'None'];

/**
 * What stops a draft being sent because of its school of thought. Checked when
 * a member sends their profile or an edit, not when a reviewer approves, so a
 * profile sent before the question existed can still be approved.
 */
export function madhabProblem(d: { madhab?: unknown }): string | null {
  if (d.madhab === undefined || d.madhab === null || d.madhab === '') return 'School of thought is required';
  return MADHABS.includes(d.madhab as string) ? null : 'Choose a school of thought from the list';
}

const SHORT_TEXT = 200;
/** Every text a draft may hold, and its longest length. `firebase/firestore.rules` has the same numbers. */
export const DRAFT_TEXT: Record<string, number> = {
  fullName: 80, email: 120, company: 80, aboutMe: 1500, careerDescription: 1000,
  familyBackground: 1000, familyValues: 500, familyLocation: 120, partnerCaste: 40,
  ...Object.fromEntries([
    'managedBy', 'gender', 'maritalStatus', 'marriageReadiness', 'homeCity', 'homeState', 'homeCountry', 'workCity',
    'currentState', 'currentCountry', 'caste', 'height', 'phoneCode', 'phoneNumber', 'phone', 'qualification', 'profession', 'incomeRange', 'sect',
    'children', 'photoPrivacy', 'inviteCode', 'prayer', 'prayerFrequency', 'quranComfort', 'preferredLanguage',
    'familyType', 'siblings', 'graduationYear', 'educationStatus', 'employmentStatus', 'subjectName', 'subjectPhone',
    'relationship', 'madhab', 'brothers', 'sisters', 'smoking', 'fitness',
  ].map((k) => [k, SHORT_TEXT])),
};
/** Every list of texts a draft may hold, and the most entries in it. The same numbers are in the rules. */
export const DRAFT_LISTS: Record<string, number> = {
  almaMaters: 5, photos: 6, practices: 40, extraPractices: 40, halalLifestyle: 40, interests: 8,
};

/**
 * Optional answers that must come from the app's own lists, or be empty. The
 * same lists are in `lib/data/option_lists.dart`, and a test keeps them equal.
 */
export const PROFILE_CHOICES: Record<string, string[]> = {
  brothers: ['0', '1', '2', '3', '4', '5 or more'],
  sisters: ['0', '1', '2', '3', '4', '5 or more'],
  smoking: ['Never', 'Sometimes', 'Regularly'],
  fitness: ['Gym regularly', 'Sometimes', 'Not really'],
};
export const INTERESTS = [
  'Reading books', 'Trekking', 'Travel', 'Cooking', 'Sports', 'Fitness', 'Photography', 'Art and craft',
  'Writing', 'Volunteering', 'Quran study', 'Islamic history', 'Gaming', 'Gardening', 'Technology', 'Nature walks',
];
export const MAX_INTERESTS = 8;

/** Optional answers that are not one of the app's choices. */
export function choiceProblems(d: Record<string, unknown>): string[] {
  const out: string[] = [];
  for (const [key, allowed] of Object.entries(PROFILE_CHOICES)) {
    const v = d[key];
    if (v !== undefined && v !== null && v !== '' && !allowed.includes(v as string)) out.push(`Choose ${key} from the list`);
  }
  const interests = d.interests;
  if (interests !== undefined && interests !== null) {
    const list = interests as string[];
    if (list.length > MAX_INTERESTS || new Set(list).size !== list.length || !list.every((i) => INTERESTS.includes(i))) {
      out.push('Choose interests from the list');
    }
  }
  return out;
}
export const MAX_AGE = 100;

/**
 * Parts of a draft that are not the kind of value they should be. The app never
 * writes these, but a script could, and one such profile would break every list
 * it appears in.
 */
export function draftShapeProblems(d: Record<string, unknown>): string[] {
  const out: string[] = [];
  for (const [key, max] of Object.entries(DRAFT_TEXT)) {
    const v = d[key];
    if (v !== undefined && v !== null && (typeof v !== 'string' || v.length > max)) out.push(`${key} is not valid`);
  }
  for (const [key, max] of Object.entries(DRAFT_LISTS)) {
    const v = d[key];
    if (v === undefined || v === null) continue;
    if (!Array.isArray(v) || v.length > max || !v.every((x) => typeof x === 'string' && x.length <= 300)) {
      out.push(`${key} is not valid`);
    }
  }
  return out;
}

/** The photos in [draft] that really are this member's own uploads. */
export const ownPhotos = (draft: Record<string, unknown> | undefined, uid: string): string[] =>
  (Array.isArray(draft?.photos) ? draft.photos : [])
    .filter((p): p is string => typeof p === 'string' && p.startsWith(`photos/${uid}/`) && !p.includes('..'));

/** Returns the problems that stop this draft being submitted. */
export function draftProblems(d: Draft, limits: Limits, now: Date): string[] {
  const out: string[] = draftShapeProblems(d as Record<string, unknown>);
  // Nothing below may read a value of the wrong kind.
  if (out.length > 0) return out;
  out.push(...choiceProblems(d as Record<string, unknown>));
  const need = (v: unknown, name: string) => {
    if (v === undefined || v === null || v === '') out.push(`${name} is required`);
  };
  need(d.fullName, 'Full name');
  if (d.gender !== 'male' && d.gender !== 'female') out.push('Gender is required');
  need(d.maritalStatus, 'Marital status');
  need(d.marriageReadiness, 'Marriage readiness');
  need(d.homeCity, 'Home city');
  need(d.height, 'Height');
  need(d.qualification, 'Education');
  need(d.profession, 'Profession');
  if (!d.almaMaters || d.almaMaters.length === 0) out.push('Alma mater is required');
  const young = ageProblem(d, limits, now);
  if (young) out.push(young);
  if (limits.firstMarriageOnly && d.maritalStatus !== undefined && d.maritalStatus !== 'Never married') {
    out.push('This community is for first-time marriages');
  }
  if (limits.graduatesOnly && d.qualificationGraduate === false) {
    out.push('This community is for graduates and degree students');
  }
  if ((d.photos?.length ?? 0) < limits.minPhotos) out.push('Add at least one photo');
  if (d.intentConfirmed !== true) out.push('Confirm that you are here for marriage');
  if (d.dataConsent !== true) out.push('Agree to how your details are used');
  if (d.managedBy === 'family' && d.candidateConsent !== true) {
    out.push('Confirm that the person has agreed to this profile');
  }
  if (d.managedBy === 'family' && !d.subjectPhone) out.push('Enter the phone number of the person this profile is for');
  return out;
}

/** The boost fields of `accounts/{uid}`. Each bonus belongs to one period and lapses with it. */
export interface BoostAccount {
  bonusProposalDay?: string; bonusProposalsToday?: number;
  bonusPendingLimit?: number; bonusPendingUntil?: number;
  bonusViewKey?: string; bonusProfileViews?: number;
}

const activePending = (a: BoostAccount, nowMillis: number): number =>
  (a.bonusPendingUntil ?? 0) > nowMillis ? Math.max(0, a.bonusPendingLimit ?? 0) : 0;

/** Proposals a free member may send on [day]: the limit plus a boost bought that day. */
export function proposalAllowance(limits: Limits, a: BoostAccount, day: string): number {
  return limits.proposalsPerDay + countFor(a.bonusProposalDay, a.bonusProposalsToday, day);
}

/** Unanswered proposals a free member may have waiting. */
export function pendingAllowance(limits: Limits, a: BoostAccount, nowMillis: number): number {
  return limits.pendingLimit + activePending(a, nowMillis);
}

/** Free profile views in the window [viewKey]: the limit plus views bought in that window. */
export function profileViewAllowance(limits: Limits, a: BoostAccount, viewKey: string): number {
  return limits.freeProfileLimit + countFor(a.bonusViewKey, a.bonusProfileViews, viewKey);
}

/**
 * The account fields a bought boost writes, or null for a product that is not
 * a boost. A second boost in the same period adds to the first.
 */
export function grantBoost(a: BoostAccount, product: Product, limits: Limits, now: Date): BoostAccount | null {
  const amount = Math.max(0, product.amount ?? 0);
  if (product.kind === 'daily_proposal_boost') {
    const day = dayKey(now);
    return { bonusProposalDay: day, bonusProposalsToday: countFor(a.bonusProposalDay, a.bonusProposalsToday, day) + amount };
  }
  if (product.kind === 'pending_limit_boost') {
    const until = now.getTime() + Math.max(1, product.days ?? 30) * 86400000;
    return {
      bonusPendingLimit: activePending(a, now.getTime()) + amount,
      bonusPendingUntil: Math.max(until, a.bonusPendingUntil ?? 0),
    };
  }
  if (product.kind === 'profile_views_boost') {
    const key = windowKey(limits.freeProfileWindow, now);
    return { bonusViewKey: key, bonusProfileViews: countFor(a.bonusViewKey, a.bonusProfileViews, key) + amount };
  }
  return null;
}

/**
 * The fields a store refund writes to take a boost back. A boost whose period
 * has passed has nothing left to take, so that returns null.
 */
export function revokeBoost(a: BoostAccount, product: Product, limits: Limits, now: Date): BoostAccount | null {
  const amount = Math.max(0, product.amount ?? 0);
  const less = (v: number) => Math.max(0, v - amount);
  if (product.kind === 'daily_proposal_boost') {
    return a.bonusProposalDay === dayKey(now) ? { bonusProposalsToday: less(a.bonusProposalsToday ?? 0) } : null;
  }
  if (product.kind === 'pending_limit_boost') {
    return (a.bonusPendingUntil ?? 0) > now.getTime() ? { bonusPendingLimit: less(a.bonusPendingLimit ?? 0) } : null;
  }
  if (product.kind === 'profile_views_boost') {
    return a.bonusViewKey === windowKey(limits.freeProfileWindow, now)
      ? { bonusProfileViews: less(a.bonusProfileViews ?? 0) } : null;
  }
  return null;
}

export interface Filters {
  minAge?: number; maxAge?: number; maritalStatus?: string; caste?: string; almaMater?: string;
  education?: string; profession?: string; location?: string; sect?: string;
  country?: string; query?: string;
  /** 'Never' shows only people who said they never smoke. Someone who did not answer is left out. */
  smoking?: string;
}
export const PREMIUM_FILTERS: (keyof Filters)[] = ['education', 'profession', 'location', 'country'];

/** Premium-gated filters are dropped server-side for free members. */
export function allowedFilters(f: Filters, premium: boolean): Filters {
  if (premium) return f;
  const copy = { ...f };
  for (const key of PREMIUM_FILTERS) delete copy[key];
  return copy;
}

export interface Card {
  age: number; maritalStatus: string; caste: string; university: string;
  education: string; profession: string; location: string; sect?: string; country?: string; smoking?: string;
}

/** The first part of a location, which is the coarsest thing nearby ever compares. */
export const cityOf = (location?: string): string => (location ?? '').split(',')[0].trim().toLowerCase();

export const DEFAULT_PAGE = 10;
export const MAX_PAGE = 20;

/** A page size, or null when the value is not one. */
export function pageSize(raw: unknown): number | null {
  if (raw === undefined || raw === null) return DEFAULT_PAGE;
  if (typeof raw !== 'number' || !Number.isInteger(raw) || raw < 1) return null;
  return Math.min(raw, MAX_PAGE);
}

/** The single rule for who may be served a stored card. */
export function canViewProfile(v: {
  live: boolean; activeMatch: boolean; blocked: boolean; oppositeGender: boolean;
}): boolean {
  if (v.blocked || !v.oppositeGender) return false;
  return v.live || v.activeMatch;
}

export function matchesFilters(c: Card, f: Filters): boolean {
  const on = (v?: string) => v !== undefined && v !== '' && v !== ANY;
  if (f.minAge !== undefined && c.age < f.minAge) return false;
  if (f.maxAge !== undefined && c.age > f.maxAge) return false;
  if (on(f.maritalStatus) && c.maritalStatus !== f.maritalStatus) return false;
  if (on(f.caste) && c.caste !== f.caste) return false;
  if (on(f.almaMater) && !c.university.includes(f.almaMater!)) return false;
  if (on(f.education) && c.education !== f.education) return false;
  if (on(f.sect) && c.sect !== f.sect) return false;
  if (on(f.profession) && c.profession !== f.profession) return false;
  if (on(f.location) && !c.location.toLowerCase().includes(f.location!.toLowerCase())) return false;
  if (on(f.country) && c.country !== f.country) return false;
  if (on(f.smoking) && c.smoking !== f.smoking) return false;
  if (on(f.query)) {
    const text = [c.university, c.profession, c.education, c.location].join(' ').toLowerCase();
    if (!text.includes(f.query!.trim().toLowerCase())) return false;
  }
  return true;
}

export interface Hidden {
  blocked: boolean; hiddenUntil?: number; hasProposal: boolean; matched: boolean;
  lastActiveAt?: number; staleDays?: number;
}

/**
 * Whether two people may ask for and share numbers: only once a proposal was
 * accepted and their chat is open. Not while it waits for a free chat place,
 * so numbers never get round the limit on open conversations.
 */
export function matchAllowsContact(matchStatus: unknown): boolean {
  return matchStatus === 'active';
}

/**
 * Whether a proposal in this state keeps the two people out of each other's
 * deck. A withdrawn one does not: the sender changed their mind, and only
 * "Not for me" hides a profile. Waiting, accepted, declined and expired ones do.
 */
export function proposalHidesFromDiscovery(status: unknown): boolean {
  return status !== 'withdrawn';
}

export function visibleInDiscovery(h: Hidden, nowMillis: number): boolean {
  if (h.blocked || h.hasProposal || h.matched) return false;
  if (h.lastActiveAt !== undefined && h.staleDays !== undefined &&
      nowMillis - h.lastActiveAt > h.staleDays * 86400000) return false;
  return !(h.hiddenUntil !== undefined && h.hiddenUntil > nowMillis);
}

export const REPORT_REASONS = ['Asked for money', 'Pushed investment or crypto', 'Asked to leave the app quickly', 'Fake profile', 'Already married', 'Inappropriate photos or messages', 'Harassment'];
/** Money, or a marriage that already exists: these are looked at first. See docs/SAFETY_ESCALATION.md. */
export const REPORT_REASONS_HIGH = ['Asked for money', 'Pushed investment or crypto', 'Already married'];
export const REPORT_DETAILS_MAX = 500;
export const REPORT_DECISIONS: Record<string, string> = { dismiss: 'dismissed', uphold: 'upheld' };

export type PhotoPrivacy = 'everyone' | 'matches';

/**
 * Which stored photos a viewer may receive links for. A masked profile
 * ("matches") shows its blurred copies until a match, or none if they are not
 * made yet. The clear photos never reach someone who is not matched.
 */
export function visiblePhotos(
  paths: string[] | undefined, privacy: unknown, viewerMatched: boolean, blurPaths?: string[],
): string[] {
  if (privacy !== 'matches' || viewerMatched) return paths ?? [];
  return blurPaths?.length === (paths ?? []).length ? blurPaths : [];
}

/** What a viewer may see of a stored card. Applied before any card leaves the server. */
export function redactCard<T extends {
  photos?: string[]; caste?: string; photoPrivacy?: string; showCaste?: boolean; photoPaths?: string[];
  family?: Record<string, unknown>; name?: string; employer?: string; blurPaths?: string[];
}>(
  card: T, viewerMatched: boolean,
): T & { photosHidden: boolean; photosMasked: boolean } {
  const masked = card.photoPrivacy === 'matches' && !viewerMatched;
  const photos = visiblePhotos(card.photos, card.photoPrivacy, viewerMatched, card.blurPaths);
  const { photoPrivacy, showCaste, photoPaths, family, employer, blurPaths, ...rest } = card;
  return {
    ...(rest as T), photos,
    // Masked: blurred photos when they are ready, otherwise none at all.
    photosMasked: masked && photos.length > 0, photosHidden: masked && photos.length === 0,
    caste: showCaste === false ? '' : card.caste ?? '',
    // Full name, employer and family details are for matched members only.
    name: viewerMatched ? card.name : String(card.name ?? '').split(' ')[0],
    ...(viewerMatched ? { family, employer: employer ?? '' } : {}),
  };
}

export type CreditSource = 'monthly' | 'purchased';

/** The credit fields of `accounts/{uid}`. */
export interface CreditAccount { creditMonth?: string; creditsSpent?: number; purchasedCredits?: number }

const monthlyUsed = (a: CreditAccount, month: string): number => countFor(a.creditMonth, a.creditsSpent, month);
const wallet = (a: CreditAccount): number => Math.max(0, a.purchasedCredits ?? 0);

/** This month's allowance: Premium members get their own, larger one. */
export function monthlyAllowance(limits: Limits, premium: boolean): number {
  return premium ? Math.max(limits.premiumMonthlyContactCredits, limits.monthlyContactCredits) : limits.monthlyContactCredits;
}

/**
 * Contact credits a member can spend now. The monthly allowance renews each
 * month and never carries over; bought and earned credits are a wallet that is
 * used up and never expires. The client shows the same sum.
 */
export function availableContactCredits(a: CreditAccount, limits: Limits, month: string, premium = false): number {
  return Math.max(0, monthlyAllowance(limits, premium) - monthlyUsed(a, month)) + wallet(a);
}

/**
 * Takes one credit, from the monthly allowance first and then the wallet.
 * Returns the bucket it came from and the account fields to write, or null
 * when nothing is left.
 */
export function spendContactCredit(
  a: CreditAccount, limits: Limits, month: string, premium = false,
): { source: CreditSource; update: CreditAccount } | null {
  const used = monthlyUsed(a, month);
  if (used < monthlyAllowance(limits, premium)) {
    return { source: 'monthly', update: { creditMonth: month, creditsSpent: used + 1 } };
  }
  if (wallet(a) > 0) return { source: 'purchased', update: { purchasedCredits: wallet(a) - 1 } };
  return null;
}

/**
 * Returns a credit to the bucket it came from, as account fields to write, or
 * null when there is nothing to return. A wallet credit always comes back. A
 * monthly credit comes back only while its month's counter is still running,
 * because that allowance has otherwise lapsed. Requests from before sources
 * were recorded count as monthly.
 */
export function refundContactCredit(
  a: CreditAccount, requestMonth: string | undefined, source: CreditSource | undefined,
): CreditAccount | null {
  if (source === 'purchased') return { purchasedCredits: (a.purchasedCredits ?? 0) + 1 };
  if (requestMonth === undefined || a.creditMonth !== requestMonth) return null;
  return { creditsSpent: Math.max(0, (a.creditsSpent ?? 0) - 1) };
}

// ─── Personality quiz ─────────────────────────────────────────────────────────

/**
 * Eight questions, each on one of two scales: `e` (outgoing or reflective) and
 * `p` (planner or free-spirited). The four answers of every question score
 * +2, +1, -1, -2 on its scale, so each scale runs from -8 to 8. The words of
 * the questions live in the app; only the answer numbers reach the server.
 */
export const PERSONALITY_SCALES: ReadonlyArray<'e' | 'p'> = ['e', 'p', 'e', 'p', 'e', 'p', 'e', 'p'];
const ANSWER_SCORES = [2, 1, -1, -2];

export type PersonalityType = 'organiser' | 'spirited' | 'planner' | 'dreamer';

export interface Personality { type: PersonalityType; e: number; p: number }

/** The type for a pair of scale scores. Zero counts as the first side. */
export function personalityType(e: number, p: number): PersonalityType {
  if (e >= 0) return p >= 0 ? 'organiser' : 'spirited';
  return p >= 0 ? 'planner' : 'dreamer';
}

/** Scores a full set of answers, or says what is wrong with it. */
export function scorePersonality(answers: unknown): { result?: Personality; problem?: string } {
  if (!Array.isArray(answers) || answers.length !== PERSONALITY_SCALES.length) {
    return { problem: `Answer all ${PERSONALITY_SCALES.length} questions.` };
  }
  let e = 0;
  let p = 0;
  for (let i = 0; i < answers.length; i++) {
    const a = answers[i];
    if (!Number.isInteger(a) || a < 0 || a >= ANSWER_SCORES.length) return { problem: 'Choose one answer for each question.' };
    if (PERSONALITY_SCALES[i] === 'e') e += ANSWER_SCORES[a]; else p += ANSWER_SCORES[a];
  }
  return { result: { type: personalityType(e, p), e, p } };
}

/** One line in a member's credit history. `bucket` says which balance moved. */
export interface WalletEntry {
  at: number;
  delta: number;
  kind: 'bought' | 'store_refund' | 'team_gift' | 'invite_reward' | 'invite_welcome' | 'contact_request' | 'contact_refund';
  bucket: 'monthly' | 'wallet';
  otherId?: string;
}

/** A `creditLedger` row, with its time in milliseconds. */
export interface LedgerRow { at: number; delta: number; reason: string; kind?: string }

/** A contact request the member sent, with its times in milliseconds. */
export interface RequestRow {
  at: number; to: string; status: string; creditSource?: CreditSource; refunded?: boolean; refundedAt?: number; respondedAt?: number;
}

const LEDGER_KINDS: Record<string, WalletEntry['kind']> = {
  admin_grant: 'team_gift', invite_reward: 'invite_reward', invite_welcome: 'invite_welcome',
};

/**
 * The member's credit history, newest first. Wallet rows come from the
 * ledger. Spending and refunds come from the contact requests themselves,
 * because monthly credits are never in the ledger; the ledger's own
 * `contact_*` rows are skipped so nothing shows twice. Boosts are not credits.
 */
export function walletEntries(ledger: LedgerRow[], requests: RequestRow[], max = 60): WalletEntry[] {
  const out: WalletEntry[] = [];
  for (const l of ledger) {
    if (l.reason === 'purchase' || l.reason === 'refund') {
      if (l.kind !== 'credits' || l.delta === 0) continue;
      out.push({ at: l.at, delta: l.delta, kind: l.reason === 'purchase' ? 'bought' : 'store_refund', bucket: 'wallet' });
      continue;
    }
    const kind = LEDGER_KINDS[l.reason];
    if (kind && l.delta !== 0) out.push({ at: l.at, delta: l.delta, kind, bucket: 'wallet' });
  }
  for (const r of requests) {
    const bucket = r.creditSource === 'purchased' ? 'wallet' : 'monthly';
    out.push({ at: r.at, delta: -1, kind: 'contact_request', bucket, otherId: r.to });
    // Older requests were not marked: a wallet credit always came back.
    const back = r.refunded ?? (bucket === 'wallet' && ['declined', 'expired', 'closed'].includes(r.status));
    if (back) {
      out.push({ at: r.refundedAt ?? r.respondedAt ?? r.at, delta: 1, kind: 'contact_refund', bucket, otherId: r.to });
    }
  }
  return out.sort((a, b) => b.at - a.at).slice(0, max);
}

export function shouldHold(distinctReporters: number, limits: Limits): boolean {
  return distinctReporters >= limits.reportHoldThreshold;
}

export const JOURNEY_STEPS = ['talking', 'questions', 'families', 'istikhara', 'decision'] as const;
export const isJourneyStep = (v: unknown): boolean => JOURNEY_STEPS.includes(v as (typeof JOURNEY_STEPS)[number]);

/** At least one of the Important Questions has an answer in it. */
export const hasAnswer = (answers: unknown): boolean =>
  typeof answers === 'object' && answers !== null
  && Object.values(answers).some((a) => typeof a === 'string' && a.trim() !== '');

export type JourneyDecision = 'yes' | 'no' | null;
/** A private step, checked. A null decision takes back the one before. Null when it is not valid. */
export function journeyInput(data: any): { istikhara?: boolean; decision?: JourneyDecision } | null {
  const { istikhara, decision } = data ?? {};
  if (istikhara === undefined && decision === undefined) return null;
  if (istikhara !== undefined && typeof istikhara !== 'boolean') return null;
  if (decision !== undefined && ![null, 'yes', 'no'].includes(decision)) return null;
  return { istikhara, decision };
}

export const MEETING_MODES = ['video', 'audio', 'in_person'] as const;
export type MeetingMode = (typeof MEETING_MODES)[number];
export type MeetingStatus = 'proposed' | 'accepted' | 'declined' | 'cancelled' | 'rescheduled';
export type MeetingAction = 'accept' | 'decline' | 'cancel' | 'reschedule';
export const MEETING_NOTES_MAX = 300;
export const MEETING_MAX_DAYS_AHEAD = 90;
/** Open proposals one match may hold, so a slot list cannot be used to pester. */
export const MEETING_OPEN_LIMIT = 3;

/** Why a proposed slot is refused, or null when it is fine. */
export function meetingProblem(m: { at: unknown; mode: unknown; notes: unknown }, nowMillis: number): string | null {
  if (!MEETING_MODES.includes(m.mode as MeetingMode)) return 'Choose how you would like to meet.';
  if (typeof m.at !== 'number' || !Number.isFinite(m.at)) return 'Choose a date and time.';
  if (m.at <= nowMillis) return 'Choose a time in the future.';
  if (m.at > nowMillis + MEETING_MAX_DAYS_AHEAD * 86400000) return 'Choose a time within the next three months.';
  if (m.notes !== undefined && (typeof m.notes !== 'string' || m.notes.length > MEETING_NOTES_MAX)) {
    return 'Notes are too long.';
  }
  return typeof m.notes === 'string' ? meetingNoteProblem(m.mode as MeetingMode, m.notes) : null;
}

/**
 * The status [action] leads to, or null when [actor] may not take it. Only the
 * person asked may answer or suggest another time. The proposer may withdraw
 * an open proposal, and either side may cancel a meeting already agreed.
 */
export function meetingTransition(
  meeting: { proposedBy: string; status: MeetingStatus }, actor: string, action: MeetingAction,
): MeetingStatus | null {
  const mine = meeting.proposedBy === actor;
  if (meeting.status === 'proposed') {
    if (action === 'cancel') return mine ? 'cancelled' : null;
    if (mine) return null;
    return action === 'accept' ? 'accepted' : action === 'decline' ? 'declined' : 'rescheduled';
  }
  if (meeting.status === 'accepted' && action === 'cancel') return 'cancelled';
  return null;
}

/**
 * The `config/app` document a new project starts with. It is built from the
 * defaults above, so the deployed values and the code can never disagree.
 */
export function initialAppConfig(appId: string): {
  appId: string; policyVersion: string; limits: Limits; products: Record<string, Product>;
} {
  if (!/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/.test(appId)) throw new Error(`"${appId}" is not an Android application id.`);
  return { appId, policyVersion: POLICY_VERSION, limits: { ...DEFAULT_LIMITS }, products: { ...DEFAULT_PRODUCTS } };
}

// ─── Admin website ───────────────────────────────────────────────────────────

/** Staff roles. An admin can also review. */
export type StaffRole = 'admin' | 'reviewer' | 'none';
export const STAFF_ROLES: StaffRole[] = ['admin', 'reviewer', 'none'];

/** The claims a role carries. Every other claim, such as `approved`, is kept. */
export function claimsForRole(existing: Record<string, unknown> | undefined, role: StaffRole): Record<string, unknown> {
  const { admin, reviewer, ...rest } = existing ?? {};
  if (role === 'admin') return { ...rest, admin: true, reviewer: true };
  if (role === 'reviewer') return { ...rest, reviewer: true };
  return rest;
}

export function roleOf(claims: Record<string, unknown> | undefined): StaffRole {
  if (claims?.admin === true) return 'admin';
  if (claims?.reviewer === true) return 'reviewer';
  return 'none';
}

/**
 * The owners named at deploy time in `ADMIN_EMAILS`, comma separated. They
 * become admins when they first sign in to the admin website, so no service
 * account key is ever needed to start.
 */
export function parseAdminEmails(raw: string | undefined): string[] {
  return (raw ?? '').split(',').map((e) => e.trim().toLowerCase()).filter((e) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e));
}

/**
 * The email shared when a member accepts a contact request: the one they gave
 * at quick start, else their sign-in email. Null when neither looks valid.
 */
export function contactEmail(given: unknown, signIn: unknown): string | null {
  for (const e of [given, signIn]) {
    if (typeof e === 'string' && /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(e.trim())) return e.trim().toLowerCase();
  }
  return null;
}

/**
 * The ways a typed email may have been saved: as signed in, all small, and
 * with a capital first letter. Firestore matches exactly, so all are tried.
 */
export function emailVariants(email: string): string[] {
  const e = email.trim();
  const lower = e.toLowerCase();
  return [...new Set([e, lower, lower.charAt(0).toUpperCase() + lower.slice(1)])];
}

/** "+91•••••••542": enough for the owner to recognise, not enough to call. */
export function maskPhone(e164: string): string {
  const digits = e164.replace(/[^0-9+]/g, '');
  if (digits.length < 6) return '•••';
  const code = digits.startsWith('+91') ? '+91' : digits.slice(0, 3);
  return `${code}${'•'.repeat(Math.max(3, digits.length - code.length - 3))}${digits.slice(-3)}`;
}

/** "s•••@gmail.com". */
export function maskEmail(email: string): string {
  const [name, domain] = email.trim().split('@');
  if (!name || !domain) return '•••';
  return `${name.charAt(0)}•••@${domain}`;
}

/** Only a verified address counts, so nobody can claim an owner's email. */
export function isOwner(email: unknown, verified: unknown, owners: string[]): boolean {
  return typeof email === 'string' && verified === true && owners.includes(email.toLowerCase());
}

/**
 * Signed in with a password for an email nobody has proved. Anyone can make
 * such an account with any address, so it may do nothing until the link we
 * email is opened. The Firestore and Storage rules say the same.
 */
export function isUnprovedPassword(token: Record<string, unknown> | undefined): boolean {
  const how = (token?.firebase as { sign_in_provider?: unknown } | undefined)?.sign_in_provider;
  return how === 'password' && token?.email_verified !== true;
}

/** The same number is in admin/src/authText.ts, lib/data/backend.dart and Firebase's password policy. */
export const PASSWORD_MIN = 10;
export const PASSWORD_MAX = 128;

/** Why a password cannot be used, or null when it can. */
export function passwordProblem(password: unknown): string | null {
  if (typeof password !== 'string' || password.length < PASSWORD_MIN) return `Use at least ${PASSWORD_MIN} characters.`;
  return password.length > PASSWORD_MAX ? 'That password is too long.' : null;
}

/** An email in small letters, or null when it is not one. */
export function cleanEmail(v: unknown): string | null {
  const email = typeof v === 'string' ? v.trim().toLowerCase() : '';
  return email.length <= 120 && /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email) ? email : null;
}

/** How long an invitation to the team waits for its person. */
export const STAFF_INVITE_DAYS = 14;

/** The role an invitation gives now, or null when it is missing, odd or too old. */
export function invitedRole(invite: { role?: unknown; expiresAt?: unknown } | undefined, now: number): 'admin' | 'reviewer' | null {
  if (!invite || typeof invite.expiresAt !== 'number' || invite.expiresAt <= now) return null;
  return invite.role === 'admin' || invite.role === 'reviewer' ? invite.role : null;
}

/** What an admin may change in config/app limits, and the sane range of each. */
export const LIMIT_RULES: Record<keyof Limits, { kind: 'int'; min: number; max: number } | { kind: 'bool' } | { kind: 'enum'; values: string[] }> = {
  proposalsPerDay: { kind: 'int', min: 1, max: 100 },
  decisionsPerDay: { kind: 'int', min: 1, max: 500 },
  pendingLimit: { kind: 'int', min: 1, max: 200 },
  monthlyContactCredits: { kind: 'int', min: 0, max: 500 },
  premiumMonthlyContactCredits: { kind: 'int', min: 0, max: 1000 },
  hideDays: { kind: 'int', min: 1, max: 365 },
  proposalExpiryDays: { kind: 'int', min: 1, max: 365 },
  minPhotos: { kind: 'int', min: 0, max: 6 },
  requireIdProof: { kind: 'bool' },
  requireLivePhoto: { kind: 'bool' },
  requirePhone: { kind: 'bool' },
  requirePassword: { kind: 'bool' },
  graduatesOnly: { kind: 'bool' },
  staleDays: { kind: 'int', min: 7, max: 3650 },
  reportHoldThreshold: { kind: 'int', min: 1, max: 50 },
  contactExpiryDays: { kind: 'int', min: 1, max: 365 },
  freeProfileLimit: { kind: 'int', min: 0, max: 1000 },
  freeProfileWindow: { kind: 'enum', values: ['day', 'month', 'total'] },
  inviteRewardCredits: { kind: 'int', min: 0, max: 50 },
  inviteRewardCap: { kind: 'int', min: 0, max: 1000 },
  inviteFriendCredits: { kind: 'int', min: 0, max: 50 },
  minAge: { kind: 'int', min: 18, max: 40 },
  firstMarriageOnly: { kind: 'bool' },
  suspiciousMessagesPerDay: { kind: 'int', min: 10, max: 10000 },
  reviewBeforeLive: { kind: 'bool' },
  relaxedMatching: { kind: 'bool' },
  activeChatLimit: { kind: 'int', min: 1, max: 20 },
  chatIdleDays: { kind: 'int', min: 7, max: 365 },
  chatWaitDays: { kind: 'int', min: 1, max: 30 },
  requireWali: { kind: 'bool' },
  featureNearby: { kind: 'bool' },
  featureInvites: { kind: 'bool' },
  featureProfileOfDay: { kind: 'bool' },
  featureWeeklyDigest: { kind: 'bool' },
  agentPoints: { kind: 'int', min: 0, max: 1000 },
  agentWaitingMax: { kind: 'int', min: 1, max: 200 },
  minAppBuild: { kind: 'int', min: 0, max: 1000000 },
  maintenance: { kind: 'bool' },
};

/**
 * What the app needs before anyone signs in, kept in `config/status`, which
 * anyone may read: the oldest build allowed and whether the app is paused.
 */
export function appStatus(l: Pick<Limits, 'minAppBuild' | 'maintenance'>): { minAppBuild: number; maintenance: boolean } {
  return { minAppBuild: l.minAppBuild, maintenance: l.maintenance };
}

// ─── Bulk actions and bans ─────────────────────────────────────────────────

export const BULK_ACTIONS = ['hold', 'suspend', 'unsuspend', 'delete', 'grant'] as const;
export type BulkAction = (typeof BULK_ACTIONS)[number];
export const BULK_MAX = 100;

/** What a member must type to delete [n] accounts at once. */
export const bulkDeleteWord = (n: number): string => `DELETE ${n}`;

/** The account ids and action of a bulk request, or why it is refused. */
export function parseBulk(raw: unknown): { uids: string[]; action: BulkAction } | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  if (!BULK_ACTIONS.includes(d.action as BulkAction)) return 'Choose an action.';
  if (!Array.isArray(d.uids) || d.uids.length === 0) return 'Choose at least one member.';
  if (d.uids.length > BULK_MAX) return `At most ${BULK_MAX} members at once.`;
  if (!d.uids.every((u) => typeof u === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(u))) return 'An account id is invalid.';
  return { uids: [...new Set(d.uids as string[])], action: d.action as BulkAction };
}

/** A phone or email as it is compared for a ban: no spaces, lower case. */
export function banKey(kind: 'phone' | 'email', value: string): string {
  const v = kind === 'phone' ? value.replace(/[\s()-]/g, '') : value.trim().toLowerCase();
  return hashOf(`${kind}:${v}`);
}

/** Enough to recognise a banned number or email, not enough to use it. */
export function banHint(kind: 'phone' | 'email', value: string): string {
  if (kind === 'phone') {
    const v = value.replace(/[\s()-]/g, '');
    return v.length <= 4 ? '••••' : `${v.slice(0, 3)}•••••${v.slice(-3)}`;
  }
  const [name, domain = ''] = value.trim().toLowerCase().split('@');
  return `${name.slice(0, 2)}•••@${domain}`;
}

/** The valid limit changes in [raw], and a message for each bad one. Unknown keys are refused. */
export function parseLimitChanges(raw: unknown): { changes: Partial<Limits>; problems: string[] } {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const changes: Record<string, unknown> = {};
  const problems: string[] = [];
  for (const [key, value] of Object.entries(d)) {
    const rule = LIMIT_RULES[key as keyof Limits];
    if (!rule) {
      problems.push(`${key} is not a setting`);
    } else if (rule.kind === 'int') {
      if (typeof value === 'number' && Number.isInteger(value) && value >= rule.min && value <= rule.max) changes[key] = value;
      else problems.push(`${key} must be a whole number from ${rule.min} to ${rule.max}`);
    } else if (rule.kind === 'bool') {
      if (typeof value === 'boolean') changes[key] = value;
      else problems.push(`${key} must be on or off`);
    } else if (typeof value === 'string' && rule.values.includes(value)) {
      changes[key] = value;
    } else {
      problems.push(`${key} must be one of ${rule.values.join(', ')}`);
    }
  }
  return { changes: changes as Partial<Limits>, problems };
}

/** What the fraud view knows about one member. */
export interface RiskSignals {
  openReports: number; upheldReports: number; systemFlags: number; blockedBy: number;
  rejectedDocuments: number; accountAgeDays: number | null; held: boolean;
  messagesToday: number; proposalsToday: number;
}

export type RiskLevel = 'high' | 'medium' | 'low';

/**
 * A score from 0 to 100 with the reasons behind it. It points a reviewer at a
 * member to look at. It is never a decision, and nothing happens because of it.
 */
export function riskScore(s: RiskSignals, limits: Limits): { score: number; level: RiskLevel; reasons: string[] } {
  let score = 0;
  const reasons: string[] = [];
  const add = (points: number, reason: string) => {
    score += points;
    reasons.push(reason);
  };
  if (s.upheldReports > 0) add(Math.min(40, 25 * s.upheldReports), `${s.upheldReports} upheld report${s.upheldReports > 1 ? 's' : ''}`);
  if (s.openReports > 0) add(Math.min(30, 12 * s.openReports), `${s.openReports} open report${s.openReports > 1 ? 's' : ''}`);
  if (s.systemFlags > 0) add(15, 'Unusual message volume flagged');
  if (s.blockedBy >= 3) add(Math.min(20, 4 * s.blockedBy), `Blocked by ${s.blockedBy} members`);
  if (s.rejectedDocuments > 0) add(10, `${s.rejectedDocuments} document${s.rejectedDocuments > 1 ? 's' : ''} rejected`);
  if (s.held) add(10, 'Profile on hold');
  if (s.messagesToday > limits.suspiciousMessagesPerDay / 2) add(10, `${s.messagesToday} messages today`);
  if (s.proposalsToday >= limits.proposalsPerDay) add(5, 'Used every proposal today');
  if (s.accountAgeDays !== null && s.accountAgeDays < 3 && score > 0) add(10, 'Account is less than 3 days old');
  score = Math.min(100, score);
  return { score, level: score >= 60 ? 'high' : score >= 30 ? 'medium' : 'low', reasons };
}

/** Accepts an email, a phone number, an account id or a name, and says which. */
export type MemberQuery =
  | { kind: 'email'; value: string } | { kind: 'phone'; value: string }
  | { kind: 'uid'; value: string } | { kind: 'name'; value: string };

export function classifyMemberQuery(raw: unknown): MemberQuery | null {
  if (typeof raw !== 'string') return null;
  const q = raw.trim();
  if (q.length < 2 || q.length > 128) return null;
  if (q.includes('@')) return { kind: 'email', value: q.toLowerCase() };
  const digits = q.replace(/[\s()-]/g, '');
  if (/^\+\d{8,15}$/.test(digits)) return { kind: 'phone', value: digits };
  // A ten-digit number is taken as Indian, the first market.
  if (/^\d{10}$/.test(digits)) return { kind: 'phone', value: `+91${digits}` };
  if (/^[A-Za-z0-9]{20,40}$/.test(q) && /\d/.test(q)) return { kind: 'uid', value: q };
  return { kind: 'name', value: q };
}

// ─── Profile visitors ───────────────────────────────────────────────────────

/** A visit again within this time is the same visit, so refreshing counts once. */
export const VISIT_GAP_MS = 6 * 60 * 60 * 1000;
/** At most one "someone visited" notification in this time. */
export const VISIT_NOTICE_GAP_MS = 12 * 60 * 60 * 1000;
/** How many visitors the list returns. */
export const VISITOR_PAGE = 50;

/** Whether a visit at [now] counts, given when this visitor last counted. */
export function shouldCountVisit(lastAt: number | undefined, now: number): boolean {
  return lastAt === undefined || now - lastAt >= VISIT_GAP_MS;
}

/** Whether to tell the member about a visit, given when they were last told. */
export function shouldNoticeVisit(lastNoticeAt: number | undefined, now: number): boolean {
  return lastNoticeAt === undefined || now - lastNoticeAt >= VISIT_NOTICE_GAP_MS;
}

/** Visitors in the last week, in all, and since the member last looked. */
export function visitorSummary(visits: { at: number }[], since: number, now: number): { week: number; total: number; fresh: number } {
  const weekAgo = now - 7 * 24 * 60 * 60 * 1000;
  return {
    week: visits.filter((v) => v.at >= weekAgo).length,
    total: visits.length,
    fresh: visits.filter((v) => v.at > since).length,
  };
}

// ─── Scheduled suggestions ─────────────────────────────────────────────────

const DAY_MS = 24 * 60 * 60 * 1000;

/** Only members active this recently get suggestions, so nobody is chased. */
export const SUGGEST_ACTIVE_DAYS = 30;
/** A profile of the day must fit at least this well, or none is sent. */
export const PROFILE_OF_DAY_MIN_SCORE = 60;

export function recentlyActive(lastActiveAt: number | undefined, now: number): boolean {
  return lastActiveAt !== undefined && now - lastActiveAt <= SUGGEST_ACTIVE_DAYS * DAY_MS;
}

/** The app checks in every two minutes while open, so this covers a missed one. */
export const LIVE_MINUTES = 5;

/**
 * Whether a card shows the member as live: using the app in the last few
 * minutes, unless they turned that off in their privacy settings.
 */
export function isLive(lastActiveAt: number | undefined, now: number, showOnline: unknown): boolean {
  if (showOnline === false || lastActiveAt === undefined) return false;
  return now - lastActiveAt >= -60_000 && now - lastActiveAt <= LIVE_MINUTES * 60_000;
}

/**
 * The best candidate not picked before, when one fits well enough. Ties go to
 * the higher rank, then the id, so a rerun picks the same profile.
 */
export function pickProfileOfDay(
  candidates: { id: string; score: number; rank: number }[], picked: Set<string>, minScore = PROFILE_OF_DAY_MIN_SCORE,
): string | null {
  const ok = candidates.filter((c) => !picked.has(c.id) && c.score >= minScore);
  ok.sort((a, b) => b.rank - a.rank || (a.id < b.id ? -1 : 1));
  return ok[0]?.id ?? null;
}

/** A pending proposal gets one reminder when it closes within two days. */
export function dueForProposalReminder(expiresAt: number, now: number, reminded: boolean): boolean {
  return !reminded && expiresAt > now && expiresAt - now <= 2 * DAY_MS;
}

/** Sign-ups from two to three days ago: a daily run nudges each member once. */
export function inNudgeWindow(createdAt: number, now: number): boolean {
  return createdAt <= now - 2 * DAY_MS && createdAt > now - 3 * DAY_MS;
}

/** The week of [now], for sending one digest a week. */
export function weekKey(now: Date): string {
  return dayKey(new Date(now.getTime() - now.getUTCDay() * DAY_MS));
}

// ─── Admin dashboard ───────────────────────────────────────────────────────

const IST_OFFSET_MS = 5.5 * 60 * 60 * 1000;

/** How many of [times] fall on each of the last [days] days in India, oldest first. */
export function dailyCounts(times: number[], now: number, days = 14): number[] {
  const day = 24 * 60 * 60 * 1000;
  const today = Math.floor((now + IST_OFFSET_MS) / day);
  const out = new Array<number>(days).fill(0);
  for (const t of times) {
    const i = days - 1 - (today - Math.floor((t + IST_OFFSET_MS) / day));
    if (i >= 0 && i < days) out[i]++;
  }
  return out;
}

// ─── Explore before a profile ──────────────────────────────────────────────

/** Profiles someone who has not made a profile may scroll, photos hidden. */
export const PREVIEW_LIMIT = 15;

/** The gender a member is looking for, from their own. */
export function lookingFor(gender: unknown): 'male' | 'female' | null {
  return gender === 'male' ? 'female' : gender === 'female' ? 'male' : null;
}

// ─── Holding risky profiles back ───────────────────────────────────────────
// The same signals the admin site shows reviewers (admin/src/checks.ts). A
// profile with any of them waits for a person instead of going live at once.

const HOLD_PHONE = /(\+?\d[\d\s-]{8,}\d)/;
const HOLD_CONTACT = /(https?:\/\/|www\.|\b[a-z0-9.-]+\.(com|in|net|org|me|io)\b|@[a-z0-9_.]{3,}|\b(insta(gram)?|telegram|whats\s?app|wa\.me|t\.me|snap(chat)?|facebook|fb\.com)\b)/i;
const HOLD_MONEY = /\b(invest(ment|ing)?|crypto|bitcoin|btc|usdt|forex|trading|loan|profit|returns?|gift\s?card|western\s?union|paytm|upi|bank\s?transfer|send\s?money)\b/i;

/** Where people write in their own words. */
const HOLD_LONG_TEXT = ['aboutMe', 'careerDescription', 'familyBackground', 'familyValues', 'company', 'familyLocation'];
/** Everything else members can read. The app offers lists for most of these, but a script could write anything. */
const HOLD_SHORT_TEXT = [
  'fullName', 'profession', 'homeCity', 'homeState', 'homeCountry', 'workCity', 'currentState', 'currentCountry', 'caste', 'sect', 'height', 'siblings', 'children',
  'qualification', 'maritalStatus', 'marriageReadiness', 'preferredLanguage', 'familyType', 'educationStatus',
  'employmentStatus', 'graduationYear', 'prayer', 'madhab',
];

/** Nine digits or more in a row, spaces and dashes aside. "2018 - 2022" is two years, not a number to call. */
const hasPhone = (text: string): boolean =>
  (text.match(new RegExp(HOLD_PHONE, 'g')) ?? []).some((m) => m.replace(/\D/g, '').length >= 9);
/** B.Com and M.Com are degrees, not websites. */
const hasContact = (text: string): boolean => HOLD_CONTACT.test(text.replace(/\b[bm]\.\s?com\b/gi, ''));

/** Why [draft] should wait for a reviewer before anyone sees it. Empty when it may go live. */
export function holdReasons(draft: Record<string, unknown>): string[] {
  const texts = (keys: string[]) => keys.flatMap((k) => (Array.isArray(draft[k]) ? draft[k] as unknown[] : [draft[k]]))
    .filter((v): v is string => typeof v === 'string');
  const long = texts(HOLD_LONG_TEXT);
  const all = [...long, ...texts(HOLD_SHORT_TEXT), ...texts(['almaMaters', 'practices'])];
  const name = typeof draft.fullName === 'string' ? draft.fullName.trim() : '';
  const reasons: string[] = [];
  if (all.some(hasPhone)) reasons.push('A phone number in their text');
  if (all.some(hasContact)) reasons.push('Links, emails or social handles in their text');
  // A profession may honestly be "Trading" or "Loan officer", so only their own words count here.
  if (long.some((t) => HOLD_MONEY.test(t))) reasons.push('Money, loans or investing in their text');
  if (!name) reasons.push('No name');
  return reasons;
}

/** What the team should look at twice in [draft]. Prompts, never verdicts: a person decides. */
export function thingsToCheck(draft: Record<string, any>, docTypes: string[], isEdit: boolean, now: Date): string[] {
  const age = typeof draft.dateOfBirth === 'number' ? ageOn(draft.dateOfBirth, now) : null;
  const least = draft.gender === 'male' ? GROOM_MIN_AGE : BRIDE_MIN_AGE;
  return [
    ...holdReasons(draft),
    ...(age !== null && age < 18 ? ['Under 18. This profile must be rejected.'] : []),
    ...(age !== null && age >= 18 && age < least ? ['A groom under 21. This profile must be rejected.'] : []),
    // Just old enough is where a false date of birth is most likely.
    ...(age !== null && age >= least && age < least + 3 ? ['Very young. Look at the date of birth on the ID.'] : []),
    ...(docTypes.includes('name-proof') ? [] : ['No government ID yet']),
    ...(isEdit || docTypes.includes(LIVE_PHOTO) ? [] : ['No live photo yet']),
  ];
}

/** What the team sees of a profile on the phone. Their email and numbers stay on the server. */
export const TEAM_PROFILE_FIELDS = [
  'managedBy', 'gender', 'maritalStatus', 'marriageReadiness', 'height', 'homeCity', 'homeState', 'homeCountry',
  'workSameAsHome', 'workCity', 'currentState', 'currentCountry', 'qualification', 'almaMaters', 'profession', 'company',
  'careerDescription', 'sect', 'madhab', 'caste', 'familyLocation', 'familyValues', 'familyBackground', 'aboutMe',
];
export const teamFacts = (draft: Record<string, any>): Record<string, unknown> =>
  Object.fromEntries(TEAM_PROFILE_FIELDS.filter((k) => draft[k] !== undefined && draft[k] !== '').map((k) => [k, draft[k]]));

// ─── Paging through members ────────────────────────────────────────────────
export const MEMBER_PAGE_SIZES = [25, 50, 100];

/** One page of [items]. Pages start at 1; a page past the end shows the last one. */
export function pageOf<T>(items: readonly T[], page: unknown, size: unknown) {
  const pageSize = MEMBER_PAGE_SIZES.includes(size as number) ? (size as number) : MEMBER_PAGE_SIZES[0];
  const total = items.length;
  const pages = Math.max(1, Math.ceil(total / pageSize));
  const current = Math.min(pages, Math.max(1, Number.isInteger(page) ? (page as number) : 1));
  return { items: items.slice((current - 1) * pageSize, current * pageSize), page: current, pages, total, pageSize };
}

// ─── Keeping the busy functions awake ──────────────────────────────────────
// Each function shuts down when idle, and the next call then waits seconds for
// it to start. These are the ones a member or reviewer waits on, so keepWarm
// pings them every few minutes. Every one checks sign-in before anything else,
// so a ping without sign-in is refused at once and reads nothing.
export const WARM_FUNCTIONS = [
  // The app
  'fetchIntroductions', 'getProfiles', 'touchActive', 'registerDevice', 'listVisitors', 'recordVisit',
  'sendProposal', 'respondProposal', 'hideProfile', 'setBookmark', 'updatePrivacy', 'previewIntroductions',
  'requestContact',
  // The admin site
  'adminSession', 'adminStats', 'listReviewQueue', 'reviewProfile', 'adminSearchMembers', 'adminListMembers', 'adminGetMember',
  'adminListDocuments', 'getDocumentUrl', 'reviewDocument', 'listReports', 'adminPhotoUrls',
] as const;

// ─── Announcements ─────────────────────────────────────────────────────────

/** Who an announcement goes to. Empty fields mean everyone. */
export interface Audience { gender?: 'male' | 'female'; city?: string; premium?: boolean }

export const ANNOUNCE_TITLE_MAX = 60;
export const ANNOUNCE_BODY_MAX = 300;
/** At most this many announcements a day, so members are never flooded. */
export const ANNOUNCE_PER_DAY = 2;
/** Where an announcement may open in the app. */
export const ANNOUNCE_LINKS = ['/home/discovery', '/home/proposals', '/home/matches', '/home/premium', '/invite', '/profile/edit', '/notifications'];

/** The audience as asked, or why it is refused. */
export function parseAudience(raw: unknown): Audience | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const out: Audience = {};
  if (d.gender !== undefined && d.gender !== null && d.gender !== '') {
    if (d.gender !== 'male' && d.gender !== 'female') return 'Gender must be men or women.';
    out.gender = d.gender;
  }
  if (typeof d.city === 'string' && d.city.trim() !== '') {
    if (d.city.trim().length > 60) return 'The city is too long.';
    out.city = d.city.trim();
  }
  if (d.premium === true) out.premium = true;
  return out;
}

/** Whether a live member fits [a]. [premium] is whether they have Premium now. */
export function inAudience(a: Audience, p: { gender?: string; location?: string }, premium: boolean): boolean {
  if (a.gender && p.gender !== a.gender) return false;
  if (a.city && cityOf(p.location) !== a.city.toLowerCase()) return false;
  if (a.premium && !premium) return false;
  return true;
}

// ─── Content the team removes ──────────────────────────────────────────────

/**
 * Profile text staff may clear, as [profile field path, draft field]. For
 * a phone number in About me and the like; the member writes it again.
 */
export const REMOVABLE_FIELDS: Record<string, [string, string]> = {
  aboutMe: ['aboutMe', 'aboutMe'],
  careerDescription: ['careerDescription', 'careerDescription'],
  employer: ['employer', 'company'],
  familyBackground: ['family.background', 'familyBackground'],
  familyLocation: ['family.location', 'familyLocation'],
};

// ─── Products ──────────────────────────────────────────────────────────────

const PRODUCT_KINDS: ProductKind[] = ['subscription', 'credits', 'daily_proposal_boost', 'pending_limit_boost', 'profile_views_boost'];

/**
 * A product table from the admin website, or why it is refused. Ids must be
 * the same as in Play Console. Prices are never here: they live in the store.
 */
export function parseProducts(raw: unknown): Record<string, Product> | string {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return 'Send a product table.';
  const out: Record<string, Product> = {};
  const entries = Object.entries(raw as Record<string, unknown>);
  if (entries.length === 0 || entries.length > 30) return 'Between 1 and 30 products.';
  for (const [id, value] of entries) {
    if (!/^[a-z0-9_.]{3,100}$/.test(id)) return `${id}: a store id has lower-case letters, digits, _ and . only.`;
    const v = (value ?? {}) as Record<string, unknown>;
    if (!PRODUCT_KINDS.includes(v.kind as ProductKind)) return `${id}: unknown kind.`;
    const kind = v.kind as ProductKind;
    const whole = (x: unknown, min: number, max: number) => typeof x === 'number' && Number.isInteger(x) && x >= min && x <= max;
    const p: Product = { kind, active: v.active !== false };
    if (kind === 'credits') {
      if (!whole(v.credits, 1, 500)) return `${id}: credits must be from 1 to 500.`;
      p.credits = v.credits as number;
    } else if (kind !== 'subscription') {
      if (!whole(v.amount, 1, 500)) return `${id}: the amount must be from 1 to 500.`;
      p.amount = v.amount as number;
      if (v.days !== undefined && v.days !== null) {
        if (!whole(v.days, 1, 366)) return `${id}: days must be from 1 to 366.`;
        p.days = v.days as number;
      }
    }
    out[id] = p;
  }
  return out;
}

// ─── Universities ──────────────────────────────────────────────────────────

/** Universities added or hidden from the admin website, on top of the app's list. */
export interface UniversityChanges { added: { name: string; code: string; group: string }[]; hidden: string[] }

/** The university changes as sent, or why they are refused. */
export function parseUniversities(raw: unknown): UniversityChanges | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const added = Array.isArray(d.added) ? d.added : [];
  const hidden = Array.isArray(d.hidden) ? d.hidden : [];
  if (added.length > 300 || hidden.length > 300) return 'At most 300 each.';
  const out: UniversityChanges = { added: [], hidden: [] };
  const names = new Set<string>();
  for (const u of added) {
    const x = (u ?? {}) as Record<string, unknown>;
    const name = typeof x.name === 'string' ? x.name.trim() : '';
    const code = typeof x.code === 'string' ? x.code.trim() : '';
    const group = typeof x.group === 'string' && x.group.trim() !== '' ? x.group.trim() : 'More universities';
    if (name.length < 3 || name.length > 100) return 'Each university needs a name of 3 to 100 characters.';
    if (!/^[A-Za-z0-9 .&'-]{1,10}$/.test(code)) return `${name}: the short form is 1 to 10 letters or digits.`;
    if (group.length > 60) return `${name}: the group name is too long.`;
    if (names.has(name.toLowerCase())) return `${name} is listed twice.`;
    names.add(name.toLowerCase());
    out.added.push({ name, code, group });
  }
  for (const h of hidden) {
    if (typeof h !== 'string' || h.trim().length < 2 || h.length > 100) return 'A hidden university name is invalid.';
    out.hidden.push(h.trim());
  }
  return out;
}

// ─── Agents ────────────────────────────────────────────────────────────────

/** An agent's person has this long to say yes. Then what the agent wrote is deleted. */
export const AGENT_WAIT_DAYS = 14;
/** Someone who said no is not asked again for this long. */
export const AGENT_REFUSED_DAYS = 90;
/** Points are final only after a profile has been live this long and the team has checked it. */
export const AGENT_LIVE_DAYS = 7;
export const AGENT_ADDS_PER_DAY = 30;

/** An Indian mobile number in any way of writing it, as `+91XXXXXXXXXX`, or null. */
export function indianMobile(raw: unknown): string | null {
  const m = typeof raw === 'string' ? /^(?:\+?91|0)?([6-9]\d{9})$/.exec(raw.replace(/[\s()-]/g, '')) : null;
  return m ? `+91${m[1]}` : null;
}

const plainText = (v: unknown, max: number): string => (typeof v === 'string' ? v.trim().replace(/\s+/g, ' ').slice(0, max) : '');
/** A name has letters, and nothing that could carry a number, a link or a handle. */
const isPersonName = (v: string): boolean => v.length >= 2 && /\p{L}/u.test(v) && !/[\p{Nd}@/\\<>]/u.test(v);

export interface AgentInput { phone: string; name: string; city: string; gender: 'male' | 'female'; note: string; active: boolean }

/** An agent as the team wrote them, or why they are refused. */
export function parseAgent(raw: unknown): AgentInput | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const phone = indianMobile(d.phone);
  if (!phone) return 'Write a mobile number of 10 digits.';
  const name = plainText(d.name, 80);
  if (!isPersonName(name)) return 'Write their name.';
  const city = plainText(d.city, 60);
  if (city.length < 2) return 'Write their city.';
  if (d.gender !== 'male' && d.gender !== 'female') return 'Choose a woman or a man.';
  return { phone, name, city, gender: d.gender, note: typeof d.note === 'string' ? d.note.trim().slice(0, 500) : '', active: d.active !== false };
}

export interface AgentPersonInput { phone: string; name: string; gender: 'male' | 'female'; age: number; city: string; state: string }

/** The few details an agent gives about someone, or why they are refused. The person writes the rest. */
export function parseAgentPerson(raw: unknown, limits: Limits): AgentPersonInput | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const name = plainText(d.name, 80);
  if (!isPersonName(name)) return 'Write their name.';
  if (d.gender !== 'male' && d.gender !== 'female') return 'Choose a bride or a groom.';
  if (typeof d.age !== 'number' || !Number.isInteger(d.age) || d.age > MAX_AGE) return 'Write their age in years.';
  const min = minAgeFor(d.gender, limits);
  if (d.age < min) return d.gender === 'male' ? `A groom must be at least ${min}` : `A bride must be at least ${min}`;
  const city = plainText(d.city, 60);
  if (city.length < 2) return 'Choose their city.';
  const phone = indianMobile(d.phone);
  if (!phone) return 'Write a mobile number of 10 digits.';
  if (limits.graduatesOnly && d.graduate !== true) return 'MyQalb is for people with a degree, or studying for one.';
  if (d.agreed !== true) return 'Ask them first. Add them only when they agree.';
  return { phone, name, gender: d.gender, age: d.age, city, state: plainText(d.state, 60) };
}

/** How much an agent sees of someone they brought: also how many proposals and matches, only the step, or nothing. */
export const AGENT_SHARES = ['counts', 'status', 'none'] as const;
export type AgentShare = typeof AGENT_SHARES[number];
export const isAgentShare = (v: unknown): v is AgentShare => AGENT_SHARES.includes(v as AgentShare);

/** The step someone is at, in words that never say they were refused or reported. */
export type AgentStep = 'filling' | 'checking' | 'live' | 'notLive';
export function agentStep(a: Standing | undefined): AgentStep {
  if (a?.suspended === true || a?.held === true) return 'notLive';
  if (a?.stage === 'approved') return 'live';
  if (a?.stage === 'submitted') return 'checking';
  return a?.stage === 'rejected' || a?.stage === 'deleting' ? 'notLive' : 'filling';
}

/** Whether a profile an agent brought has earned its points: live for a week, and checked by the team. */
export const agentEarned = (a: (Standing & { reviewPending?: boolean }) | undefined, approvedAt: number | undefined, now: number): boolean =>
  a?.stage === 'approved' && inGoodStanding(a) && a.reviewPending !== true && approvedAt !== undefined && now - approvedAt >= AGENT_LIVE_DAYS * 86400000;

/** The Google Form for people who want to be agents, and the sheet its answers go to. */
export interface AgentForm { formUrl: string; answersUrl: string }

/** The two links as sent, or why they are refused. Both may be empty. */
export function parseAgentForm(raw: unknown): AgentForm | string {
  const d = (raw && typeof raw === 'object' ? raw : {}) as Record<string, unknown>;
  const link = (v: unknown) => (typeof v === 'string' ? v.trim() : '');
  const formUrl = link(d.formUrl);
  const answersUrl = link(d.answersUrl);
  if (formUrl.length > 500 || answersUrl.length > 500) return 'The link is too long.';
  // The editing link, sent to people by mistake, would ask them for access and never open.
  if (/^https:\/\/docs\.google\.com\/forms\/\S*\/edit/.test(formUrl)) {
    return 'That link is for changing the form. In Google Forms, copy the link for people who fill it in.';
  }
  if (formUrl !== '' && !/^https:\/\/(forms\.gle\/[\w-]+|docs\.google\.com\/forms\/d\/(e\/)?[\w-]+\/viewform)([?#]\S*)?$/.test(formUrl)) {
    return 'The form link must be from Google Forms.';
  }
  if (answersUrl !== '' && !/^https:\/\/docs\.google\.com\/(spreadsheets|forms)\/d\/\S+$/.test(answersUrl)) {
    return 'The answers link must be from Google Sheets or Google Forms.';
  }
  if (answersUrl !== '' && answersUrl === formUrl) return 'The two links are the same.';
  return { formUrl, answersUrl };
}

// ─── Funnel ────────────────────────────────────────────────────────────────

/** The steps from joining to sharing numbers, each counted from the history. */
export const FUNNEL_STEPS: { key: string; label: string; events: string[] }[] = [
  { key: 'submitted', label: 'Sent their profile', events: ['profile_submitted'] },
  { key: 'live', label: 'Went live', events: ['profile_live', 'review_approve'] },
  { key: 'browsed', label: 'Looked at profiles', events: ['deck_shown'] },
  { key: 'proposed', label: 'Sent a proposal', events: ['proposal_sent'] },
  { key: 'matched', label: 'Got a match', events: ['chat_opened'] },
  { key: 'shared', label: 'Shared numbers', events: ['contact_shared'] },
];

/** The days a funnel may cover. */
export const FUNNEL_DAYS = [7, 30, 90];

// ─── Ask a scholar ───────────────────────────────────────────────────────────
// Members ask, verified scholars answer with references. Questions are always
// shown without a name. See functions/src/qa.ts.

/** The four schools of fiqh. Hanafi comes first: most members in India follow it. */
export const QA_MADHABS = ['hanafi', 'shafii', 'maliki', 'hanbali'] as const;
export type QaMadhab = (typeof QA_MADHABS)[number];
export const isQaMadhab = (v: unknown): v is QaMadhab => QA_MADHABS.includes(v as QaMadhab);

/**
 * Where a question goes: the scholars of one madhab, the legal experts, or the
 * relationship advisors. Kept in the question's `madhab` field, so one queue
 * serves them all.
 */
export const QA_LEGAL = 'legal';
export const QA_ADVISOR = 'advisor';
export const QA_DESKS = [...QA_MADHABS, QA_LEGAL, QA_ADVISOR] as const;
export type QaDesk = (typeof QA_DESKS)[number];
export const isQaDesk = (v: unknown): v is QaDesk => QA_DESKS.includes(v as QaDesk);

/** What a question to a legal expert can be about. */
export const LEGAL_CATEGORIES = ['marriage_law', 'nikahnama', 'maintenance', 'divorce_law'] as const;
/** What a question to a relationship advisor can be about. */
export const ADVISOR_CATEGORIES = ['choosing', 'talking', 'new_marriage', 'conflict'] as const;

export const QA_CATEGORIES = ['before_nikah', 'nikah', 'married_life', 'family', 'divorce', 'basics'] as const;
export type QaCategory = (typeof QA_CATEGORIES)[number];
export const isQaCategory = (v: unknown): v is QaCategory => QA_CATEGORIES.includes(v as QaCategory);
/** Whether [v] is a topic [desk] answers: fiqh topics go to scholars, law to legal experts, the rest to advisors. */
export const isDeskCategory = (desk: QaDesk, v: unknown): v is string => {
  const topics: readonly unknown[] = desk === QA_LEGAL ? LEGAL_CATEGORIES : desk === QA_ADVISOR ? ADVISOR_CATEGORIES : QA_CATEGORIES;
  return topics.includes(v);
};

export const QA_TITLES = ['Mufti', 'Maulana', 'Alim', 'Alimah', 'Shaikh'] as const;
export const LEGAL_TITLE = 'Advocate';
export const ADVISOR_TITLES = ['Counsellor', 'Psychologist', 'Dr'] as const;
/** Whether [v] is a title somebody at [desk] may have. */
export const isDeskTitle = (desk: QaDesk, v: unknown): v is string => {
  const titles: readonly unknown[] = desk === QA_LEGAL ? [LEGAL_TITLE] : desk === QA_ADVISOR ? ADVISOR_TITLES : QA_TITLES;
  return titles.includes(v);
};

/** What an expert's page may hold. */
export const EXPERT_ABOUT_MAX = 600;
export const EXPERT_LANGUAGES_MAX = 6;
export const EXPERT_STUDIES_MAX = 6;
export const EXPERT_WORK_MAX = 6;

/** One thing a scholar studied: what, where, and the year they finished, if known. */
export interface ExpertStudy { course: string; place: string; year: number | null }

/** A scholar's studies as sent by the admin website, checked. Empty rows are dropped. A string says what is wrong. */
export function expertStudies(v: unknown, now: Date): ExpertStudy[] | string {
  if (!Array.isArray(v)) return 'Send the studies as a list.';
  const out: ExpertStudy[] = [];
  for (const row of v) {
    const r = (row ?? {}) as Record<string, unknown>;
    const text = (x: unknown) => (typeof x === 'string' ? x.trim().slice(0, 120) : '');
    const course = text(r.course);
    const place = text(r.place);
    const blank = r.year === null || r.year === undefined || r.year === '';
    if (!course && !place && blank) continue;
    if (!course || !place) return 'For each study, write both what they studied and where.';
    const year = blank ? null : Number(r.year);
    if (year !== null && (!Number.isInteger(year) || year < 1940 || year > now.getFullYear())) {
      return 'Write the year they finished in full, such as 2015, or leave it empty.';
    }
    out.push({ course, place, year });
  }
  return out.length > EXPERT_STUDIES_MAX ? `Write up to ${EXPERT_STUDIES_MAX} studies.` : out;
}

/** One place an expert works or worked. No [to] means they are still there; no [from], that the years are not known. */
export interface ExpertWork { role: string; place: string; from: number | null; to: number | null }

/** An expert's work as sent by the admin website, checked like [expertStudies]. */
export function expertWork(v: unknown, now: Date): ExpertWork[] | string {
  if (!Array.isArray(v)) return 'Send the work as a list.';
  const out: ExpertWork[] = [];
  for (const row of v) {
    const r = (row ?? {}) as Record<string, unknown>;
    const text = (x: unknown) => (typeof x === 'string' ? x.trim().slice(0, 120) : '');
    const year = (x: unknown) => (x === null || x === undefined || x === '' ? null : Number(x));
    const role = text(r.role);
    const place = text(r.place);
    const from = year(r.from);
    const to = year(r.to);
    if (!role && !place && from === null && to === null) continue;
    if (!role || !place) return 'For each work, write both what they do and where.';
    if ([from, to].some((y) => y !== null && (!Number.isInteger(y) || y < 1940 || y > now.getFullYear()))) {
      return 'Write the years of work in full, such as 2015, or leave them empty.';
    }
    if (to !== null && (from === null || to < from)) return 'The year a work ended needs an earlier year it started.';
    out.push({ role, place, from, to });
  }
  return out.length > EXPERT_WORK_MAX ? `Write up to ${EXPERT_WORK_MAX} places of work.` : out;
}

/**
 * The id members see for a scholar or legal expert. Their account id stays
 * with the server, as members never need it.
 */
export const expertId = (uid: string): string => hashOf(`expert:${uid}`).slice(0, 24);

export const QA_REFERENCE_TYPES = ['quran', 'hadith', 'book', 'fatwa', 'law'] as const;
export type QaReferenceType = (typeof QA_REFERENCE_TYPES)[number];
export interface QaReference { type: QaReferenceType; source: string; detail: string }

export const QA_TEXT_MIN = 20;
export const QA_TEXT_MAX = 1000;
export const QA_ANSWER_MIN = 40;
export const QA_ANSWER_MAX = 6000;
export const QA_REFERENCES_MAX = 10;
/** Questions a member may send in [QA_WINDOW_DAYS]. */
export const QA_PER_WEEK = 2;
export const QA_WINDOW_DAYS = 7;
/** The longest note the team or a scholar writes when declining or returning one. */
export const QA_REASON_MAX = 300;

/**
 * Where a question is. `review`: the team checks it is in scope. `open`: with
 * the scholars of its madhab. `answered`: waiting for the team to check a new
 * scholar's answer. `published`: answered. `declined` and `removed` end it.
 */
export type QaStatus = 'review' | 'open' | 'answered' | 'published' | 'declined' | 'removed';

const QA_PHONE = /(\+?\d[\d\s-]{8,}\d)/;
const QA_LINK = /(https?:\/\/|www\.|\b[a-z0-9-]+\.(com|in|net|org|me|io|co)\b|[^\s@]+@[^\s@]+\.[a-z]{2,})/i;

/** Why a question cannot be sent, or null. Names and numbers stay out, so nobody can be found from one. */
export function qaQuestionProblem(text: unknown): string | null {
  if (typeof text !== 'string') return 'Write your question.';
  const t = text.trim();
  if (t.length < QA_TEXT_MIN) return `Write at least ${QA_TEXT_MIN} characters.`;
  if (t.length > QA_TEXT_MAX) return `Keep it under ${QA_TEXT_MAX} characters.`;
  if (QA_PHONE.test(t)) return 'Remove the phone number. Questions are shown without names or numbers.';
  if (QA_LINK.test(t)) return 'Remove the link or email. Questions are shown without names or numbers.';
  return null;
}

/**
 * The references of an answer, cleaned, or why they cannot be used. At least
 * one is needed, except from a relationship advisor, who speaks from their work.
 */
export function parseQaReferences(raw: unknown, desk?: unknown): { refs: QaReference[]; problem: string | null } {
  const refs: QaReference[] = [];
  const needed = desk !== QA_ADVISOR;
  if (!needed && (raw === undefined || raw === null)) return { refs, problem: null };
  if (!Array.isArray(raw)) return { refs, problem: 'Add at least one reference.' };
  if (raw.length > QA_REFERENCES_MAX) return { refs, problem: `Use at most ${QA_REFERENCES_MAX} references.` };
  for (const r of raw) {
    const type = (r as Record<string, unknown>)?.type;
    const source = (r as Record<string, unknown>)?.source;
    const detail = (r as Record<string, unknown>)?.detail;
    if (!QA_REFERENCE_TYPES.includes(type as QaReferenceType)) return { refs: [], problem: 'A reference has no type.' };
    if (typeof source !== 'string' || source.trim().length < 2 || source.length > 120) {
      return { refs: [], problem: 'Each reference needs its source, such as the surah or the book.' };
    }
    if (typeof detail !== 'string' || detail.trim().length < 1 || detail.length > 200) {
      return { refs: [], problem: 'Each reference needs its place, such as the ayah, number or page.' };
    }
    refs.push({ type: type as QaReferenceType, source: source.trim(), detail: detail.trim() });
  }
  if (needed && refs.length === 0) return { refs, problem: 'Add at least one reference.' };
  return { refs, problem: null };
}

/** Whether [text] matches a search: every word appears, in any order. */
export function qaMatches(text: string, query: string): boolean {
  const hay = text.toLowerCase();
  return query.toLowerCase().split(/\s+/).filter((w) => w.length > 0).every((w) => hay.includes(w));
}

// ─── Chat with the team ──────────────────────────────────────────────────────
// One conversation per member with the MyQalb team. See functions/src/support.ts.

export const SUPPORT_TEXT_MAX = 2000;
/** Messages a member may send the team in a day. */
export const SUPPORT_PER_DAY = 50;

// ─── What a chat message may hold ────────────────────────────────────────────
// Only text: no phone numbers, no links, emails or handles. Members share a
// number with a contact request instead, where both have a say. The same two
// patterns are in firebase/firestore.rules and lib/services/chat_text.dart, and
// test/fixtures/chat_text_cases.json is checked against all three.

const DIGIT_WORD = '(zero|one|two|three|four|five|six|seven|eight|nine|ek|do|teen|char|paanch|panch|chhe|che|saat|aath|nau)';
/** Nine digits or more in a row, however they are spaced, or eight said in words. */
const CHAT_NUMBER = new RegExp(`(\\p{Nd}[\\s.()+_*-]{0,3}){8,}\\p{Nd}|(\\b${DIGIT_WORD}\\b[\\s,.-]+){7,}${DIGIT_WORD}\\b`, 'iu');
/** Endings people also type after a missing space ("fine.in sha Allah") count only with a path after them. */
const CHAT_LINK = /(https?:\/\/|www\.|@[a-z0-9_.]{3,}|\b[a-z0-9-]{2,}\.(com|net|org|io|app|link|ly|gg|xyz|info|online|site|shop|co\.in)\b|\b(wa|t|fb|ig)\.me\b|\b[a-z0-9-]{2,}\.(in|me|co|be|us)\/\S)/i;

/**
 * The same for everything else two members write to each other: meeting notes
 * (see `meetingNoteProblem`) and the answers of the journey. Otherwise a number kept out of the chat, or
 * held back until her wali joins, would simply go there.
 */
export function noteTextProblem(text: string): string | null {
  return chatTextProblem(text) === null ? null : 'Phone numbers, links and handles cannot be written here. Use a contact request instead.';
}

/**
 * A Google Meet link and nothing behind it, because that could carry a number.
 * The same pattern is in lib/services/chat_text.dart, and
 * test/fixtures/meeting_note_cases.json is checked against both.
 */
const MEET_LINK = /(?<![\w.@/-])(?:https?:\/\/)?meet\.google\.com\/[a-z]{3}-[a-z]{4}-[a-z]{3}(?:\?authuser=\d)?(?![\w/?#&=%@-]|\.\w)/i;
export const hasMeetLink = (text: string): boolean => MEET_LINK.test(text);

/**
 * Why a meeting cannot have this note, or null. The app hosts no call, so a
 * video call may bring one Google Meet link. It shows no number.
 */
export function meetingNoteProblem(mode: MeetingMode, text: string): string | null {
  if (mode !== 'video') return noteTextProblem(text);
  return noteTextProblem(text.replace(MEET_LINK, ' ')) === null
    ? null : 'Only one Google Meet link can be written here. No other links, phone numbers or handles.';
}

/** Why [text] cannot be sent in a chat, or null. */
export function chatTextProblem(text: string): string | null {
  if (CHAT_NUMBER.test(text)) return 'Phone numbers cannot be sent in the chat. Use a contact request instead.';
  if (CHAT_LINK.test(text)) return 'Links, emails and social handles cannot be sent in the chat.';
  return null;
}

// ─── Too many calls ──────────────────────────────────────────────────────────

/** Calls one account may make to one function in [BURST_MINUTES]. Nobody using the app comes near it. */
export const BURST_MAX = 300;
export const BURST_MINUTES = 10;

/**
 * Counts calls in memory, so stopping a script costs no database read or
 * write. Every server counts on its own, so the true limit can be a few times
 * higher. Limits that must be exact are kept in the database (`rateLimit`).
 */
export class BurstLimit {
  private readonly seen = new Map<string, { start: number; count: number }>();

  constructor(private readonly max = BURST_MAX, private readonly windowMs = BURST_MINUTES * 60_000) {}

  /** Whether [key] may make one more call now. */
  allow(key: string, now: number): boolean {
    const s = this.seen.get(key);
    if (!s || now - s.start >= this.windowMs) {
      // Forgets everyone whose window is over, before the list grows long.
      if (this.seen.size >= 5000) for (const [k, v] of this.seen) if (now - v.start >= this.windowMs) this.seen.delete(k);
      this.seen.set(key, { start: now, count: 1 });
      return true;
    }
    return ++s.count <= this.max;
  }
}

/** Phones one account gets pushes on. An older one is forgotten when another signs in. */
export const DEVICES_MAX = 10;
