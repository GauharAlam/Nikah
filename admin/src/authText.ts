// Firebase's sign-in errors, in words staff can act on. A wrong email and a wrong
// password read the same, so nobody can find out which addresses are on the team.
const TEXT: Record<string, string> = {
  'auth/invalid-credential': 'That email and password do not match. Try again, or reset the password.',
  'auth/user-disabled': 'This account has been switched off. Ask an admin.',
  'auth/too-many-requests': 'Too many tries. Wait a few minutes, or reset the password.',
  'auth/operation-not-allowed': 'Password sign-in is not switched on yet. Use Google for now.',
  'auth/invalid-email': 'That is not an email address.',
  'auth/network-request-failed': 'No connection. Check the internet and try again.',
  'auth/popup-blocked': 'The browser blocked the Google window. Allow pop-ups for this site and try again.',
  'auth/unauthorized-domain': 'Google sign-in is not allowed on this address yet. The owner can add it in Firebase.',
  'auth/requires-recent-login': 'For safety, sign out and in again, then set the password straight away.',
  'auth/weak-password': 'Choose a longer password.',
  'auth/password-does-not-meet-requirements': 'That password is too simple. Make it longer and mix letters and numbers.',
};
const SAME = new Set(['auth/user-not-found', 'auth/wrong-password', 'auth/invalid-login-credentials', 'auth/missing-password']);
/** The person closed the Google window themselves. Nothing to say. */
const QUIET = new Set(['auth/popup-closed-by-user', 'auth/cancelled-popup-request']);

/** What to show for a sign-in error, '' for nothing, or null when it is not one of these. */
export function authText(e: unknown): string | null {
  const code = (e as { code?: unknown } | null)?.code;
  if (typeof code !== 'string') return null;
  if (QUIET.has(code)) return '';
  return TEXT[SAME.has(code) ? 'auth/invalid-credential' : code] ?? null;
}

export const PASSWORD_MIN = 10;
/** Why a new password cannot be used, or null when it can. */
export function passwordProblem(password: string, again: string): string | null {
  if (password.length < PASSWORD_MIN) return `Use at least ${PASSWORD_MIN} characters.`;
  if (password !== again) return 'The two passwords are not the same.';
  return null;
}
