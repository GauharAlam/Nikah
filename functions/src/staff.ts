// Who is on the team. A role is a claim on the sign-in. It is given only once
// the person has proved the email an owner or admin wrote down.
import { getAuth } from 'firebase-admin/auth';
import { FieldValue } from 'firebase-admin/firestore';
import * as R from './rules';
import { accountRef, audit, db } from './shared';

export const owners = (): string[] => R.parseAdminEmails(process.env.ADMIN_EMAILS);

/** An invitation to the team, kept under the email until its person proves it. An email may hold a slash. */
export const staffInviteRef = (email: string) => db.doc(`staffInvites/${encodeURIComponent(email)}`);

/**
 * Gives [uid] a role, or takes it away with `none`. The app watches `staff` on
 * the account, so its Team page opens or closes at once. The claim is what counts.
 */
export async function giveRole(
  uid: string, role: R.StaffRole, staff: Record<string, unknown>, write: (batch: FirebaseFirestore.WriteBatch) => void,
): Promise<void> {
  const user = await getAuth().getUser(uid);
  // The claim first: the app fetches it again as soon as it sees the account change.
  await getAuth().setCustomUserClaims(uid, R.claimsForRole(user.customClaims, role));
  const batch = db.batch();
  batch.set(db.doc(`staff/${uid}`), { ...staff, role, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  batch.set(accountRef(uid), { staff: role }, { merge: true });
  write(batch);
  await batch.commit();
}

/**
 * The role of whoever is signed in with [token]. An owner named in
 * `ADMIN_EMAILS`, or someone invited, gets theirs here, on the website or in
 * the app. `promoted` says it was given just now.
 */
export async function takeUpStaffRole(
  uid: string, token: { email?: string; email_verified?: boolean } & Record<string, unknown>,
): Promise<{ role: R.StaffRole; promoted: boolean }> {
  const role = R.roleOf(token);
  if (role !== 'admin' && R.isOwner(token.email, token.email_verified, owners())) {
    await giveRole(uid, 'admin', { email: token.email, owner: true, addedBy: 'ADMIN_EMAILS' }, (batch) => audit(batch, uid, 'owner_promoted', uid));
    return { role: 'admin', promoted: true };
  }
  // An invitation is taken up by whoever proves the address: Google, or the link in our email.
  if (role === 'none' && token.email && token.email_verified === true) {
    const email = token.email.toLowerCase();
    const invite = (await staffInviteRef(email).get()).data();
    const given = R.invitedRole(invite, Date.now());
    if (given) {
      await giveRole(uid, given, { email, addedBy: invite!.by }, (batch) => {
        batch.delete(staffInviteRef(email));
        audit(batch, uid, 'invite_accepted', uid, `${email}, ${given}`);
      });
      return { role: given, promoted: true };
    }
  }
  return { role, promoted: false };
}
