import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { accountRef, approvedUid, db, limits, newCode } from './shared';

/** The page a shared link opens: it shows the code and how to get the app. */
export function referralLink(code: string): string {
  return `https://${process.env.GCLOUD_PROJECT ?? 'nikah-prod'}.web.app/ref/${code}`;
}

/**
 * The member's invite code and link, what each approved invite pays them and
 * their friend, and how it has gone so far. "Waiting" counts friends who
 * entered the code but are not approved yet.
 */
export const getInviteCode = onCall(async (req) => {
  const uid = approvedUid(req);
  if (!(await limits()).featureInvites) throw new HttpsError('failed-precondition', 'Invites are switched off for now.');
  const acc = (await accountRef(uid).get()).data() ?? {};
  let code = acc.inviteCode as string | undefined;
  if (!code) {
    code = await newCode('inviteCodes', { uid });
    await accountRef(uid).set({ inviteCode: code }, { merge: true });
  }
  const [lim, joined] = await Promise.all([
    limits(),
    db.collection('drafts').where('inviteCode', '==', code).count().get(),
  ]);
  const invited = (acc.invitedCount as number | undefined) ?? 0;
  return {
    code, link: referralLink(code), invited, earned: (acc.inviteCredits as number | undefined) ?? 0,
    waiting: Math.max(0, joined.data().count - invited),
    perInvite: lim.inviteRewardCredits, friendGets: lim.inviteFriendCredits, cap: lim.inviteRewardCap,
  };
});
