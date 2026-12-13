import {
  GoogleAuthProvider, onAuthStateChanged, signInWithEmailAndPassword, signInWithPopup, signOut, type User,
} from 'firebase/auth';
import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';
import { api, type Role } from './api';
import { auth, messageOf } from './firebase';

export type Session =
  | { status: 'loading' }
  | { status: 'signedOut'; error?: string }
  | { status: 'noAccess'; email: string | null }
  | {
    status: 'ready'; user: User; email: string | null; role: Exclude<Role, 'none'>;
    /** Named in ADMIN_EMAILS. Only the owner makes legal records. */
    owner: boolean;
    /** Also answers members' questions, so sees the scholar desk too. */
    scholar: boolean;
  }
  /** A scholar who is not on the team: they see their questions and nothing else. */
  | { status: 'scholar'; user: User; email: string | null };

interface SessionApi {
  session: Session;
  signIn: () => Promise<void>;
  /** Local emulators only. The real site signs in with Google. */
  signInForTesting: (email: string, password: string) => Promise<void>;
  signOut: () => Promise<void>;
}

const SessionContext = createContext<SessionApi | null>(null);

export function SessionProvider({ children }: { children: ReactNode }) {
  const [session, setSession] = useState<Session>({ status: 'loading' });

  useEffect(() => onAuthStateChanged(auth(), async (user) => {
    if (!user) {
      setSession((s) => (s.status === 'signedOut' ? s : { status: 'signedOut' }));
      return;
    }
    setSession({ status: 'loading' });
    try {
      // Owners are promoted on their first visit, so read the claims afresh after.
      const info = await api.session();
      const token = await user.getIdTokenResult(info.promoted);
      const role: Role = token.claims.admin === true ? 'admin' : token.claims.reviewer === true ? 'reviewer' : 'none';
      const scholar = token.claims.scholar === true;
      setSession(role !== 'none'
        ? { status: 'ready', user, email: user.email, role, owner: info.owner === true, scholar }
        : scholar ? { status: 'scholar', user, email: user.email } : { status: 'noAccess', email: user.email });
    } catch (e) {
      await signOut(auth());
      setSession({ status: 'signedOut', error: messageOf(e) });
    }
  }), []);

  const signIn = useCallback(async () => {
    try {
      const provider = new GoogleAuthProvider();
      provider.setCustomParameters({ prompt: 'select_account' });
      await signInWithPopup(auth(), provider);
    } catch (e) {
      const code = (e as { code?: string }).code;
      if (code === 'auth/popup-closed-by-user' || code === 'auth/cancelled-popup-request') return;
      setSession({ status: 'signedOut', error: messageOf(e) });
    }
  }, []);

  const signInForTesting = useCallback(async (email: string, password: string) => {
    if (import.meta.env.VITE_USE_EMULATORS !== 'true') return;
    try {
      await signInWithEmailAndPassword(auth(), email, password);
    } catch (e) {
      setSession({ status: 'signedOut', error: messageOf(e) });
    }
  }, []);

  const doSignOut = useCallback(async () => {
    await signOut(auth());
  }, []);

  return <SessionContext.Provider value={{ session, signIn, signInForTesting, signOut: doSignOut }}>{children}</SessionContext.Provider>;
}

export function useSession(): SessionApi {
  const ctx = useContext(SessionContext);
  if (!ctx) throw new Error('useSession outside SessionProvider');
  return ctx;
}

/** The signed-in staff member. Only used inside the signed-in part of the site. */
export function useStaff(): Extract<Session, { status: 'ready' }> {
  const { session } = useSession();
  if (session.status !== 'ready') throw new Error('useStaff before sign-in');
  return session;
}
