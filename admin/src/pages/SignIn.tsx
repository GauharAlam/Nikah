import { useState } from 'react';
import { Button } from '../components/ui';
import { useSession } from '../session';

export function SignIn() {
  const { session, signIn, signInForTesting, signOut } = useSession();
  const [email, setEmail] = useState('owner@nikah.test');
  const [password, setPassword] = useState('');
  return (
    <div className="gate">
      <div className="card">
        <img src="/logo.png" alt="Nikah" />
        <h1>Nikah Admin</h1>
        {session.status === 'noAccess' ? (
          <>
            <p className="muted">
              <b>{session.email}</b> is not on the team. Ask an admin to add this email on the Team page,
              then sign in again. Scholars: ask the owner to add you on the Scholars page, then sign in again.
            </p>
            <Button onClick={() => void signOut()}>Use another account</Button>
          </>
        ) : (
          <>
            <p className="muted">For reviewers and admins only. Every action is recorded.</p>
            {session.status === 'signedOut' && session.error && <div className="error">{session.error}</div>}
            <Button variant="primary" className="google" onClick={() => void signIn()}>
              <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true">
                <path fill="#fff" d="M44.5 20H24v8.5h11.8C34.7 33.9 30.1 37 24 37c-7.2 0-13-5.8-13-13s5.8-13 13-13c3.1 0 5.9 1.1 8.1 2.9l6.4-6.4C34.6 4.1 29.6 2 24 2 11.8 2 2 11.8 2 24s9.8 22 22 22c11 0 21-8 21-22 0-1.3-.2-2.7-.5-4z" />
              </svg>
              Sign in with Google
            </Button>
            {/* Written out in full so a production build removes this form entirely. */}
            {import.meta.env.VITE_USE_EMULATORS === 'true' && (
              <form className="stack" style={{ gap: 8, textAlign: 'left' }} onSubmit={(e) => { e.preventDefault(); void signInForTesting(email, password); }}>
                <p className="faint" style={{ margin: 0 }}>Local emulators: sign in with a test account.</p>
                <input className="input" aria-label="Test email" value={email} onChange={(e) => setEmail(e.target.value)} />
                <input className="input" aria-label="Test password" type="password" value={password} onChange={(e) => setPassword(e.target.value)} />
                <button type="submit" className="btn">Sign in to emulators</button>
              </form>
            )}
          </>
        )}
      </div>
    </div>
  );
}
