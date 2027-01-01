import { useState, type FormEvent, type ReactNode } from 'react';
import { GoogleMark, Lattice } from '../components/icons';
import { Button, starLight } from '../components/ui';
import { sendPasswordLink, useSession } from '../session';

/** The two halves of the page before someone is let in: what this is, and [children]. */
export function GateFrame({ children }: { children: ReactNode }) {
  return (
    <div className="gate">
      <section className="gate-art" onPointerMove={starLight}>
        <Lattice /><Lattice className="lit" />
        <div className="gate-brand"><img src="/logo.png" alt="" />MyQalb Admin</div>
        <img className="gate-mark" src="/mark.svg" alt="" />
        <div className="gate-words">
          <h2>Every match begins with trust.</h2>
          <p>You check the people and answer the reports. Your role decides what you can open, and everything you do here is recorded.</p>
        </div>
      </section>
      <main className="gate-form"><div className="gate-box">{children}</div></main>
    </div>
  );
}

/**
 * Google, or email and password. There is no way to register: an admin adds
 * people on the Team page, and the server decides the role.
 */
export function SignIn() {
  const { session, signOut } = useSession();
  const [forgot, setForgot] = useState(false);
  const [email, setEmail] = useState('');
  return (
    <GateFrame>
      {session.status === 'noAccess' ? (
        <>
          <h1>Not on the team yet</h1>
          <p className="muted"><b>{session.email}</b> has no role here.</p>
          <p style={{ margin: 0 }}>
            Ask an admin to add this email on the Team page, then sign in again. Scholars: ask the owner to add you on the Scholars page.
          </p>
          <Button className="wide" onClick={() => void signOut()}>Use another account</Button>
        </>
      ) : forgot
        ? <Forgot email={email} onEmail={setEmail} onBack={() => setForgot(false)} />
        : <Enter email={email} onEmail={setEmail} onForgot={() => setForgot(true)} error={session.status === 'signedOut' ? session.error : undefined} />}
    </GateFrame>
  );
}

function Enter({ email, onEmail, onForgot, error }: { email: string; onEmail: (v: string) => void; onForgot: () => void; error?: string }) {
  const { signIn, signInWithPassword } = useSession();
  const [password, setPassword] = useState('');
  const [shown, setShown] = useState(false);
  const [busy, setBusy] = useState<'google' | 'password' | null>(null);
  const go = async (how: 'google' | 'password', action: () => Promise<void>) => {
    setBusy(how);
    await action();
    setBusy(null);
  };
  const submit = (e: FormEvent) => {
    e.preventDefault();
    void go('password', () => signInWithPassword(email.trim(), password));
  };
  return (
    <>
      <h1>Sign in</h1>
      <p className="muted">For the MyQalb team and our scholars.</p>
      {error && <div className="error" role="alert">{error}</div>}
      <Button className="wide" busy={busy === 'google'} disabled={busy !== null} onClick={() => void go('google', signIn)}>
        {busy !== 'google' && <GoogleMark />}Continue with Google
      </Button>
      <div className="or">or with your email</div>
      <form onSubmit={submit}>
        <label className="field"><span>Email</span>
          <input className="input" type="email" autoComplete="username" required value={email} onChange={(e) => onEmail(e.target.value)} placeholder="name@gmail.com" />
        </label>
        <div className="field">
          <div className="field-top">
            <label htmlFor="password">Password</label>
            <button type="button" className="link" onClick={onForgot}>Forgot password?</button>
          </div>
          <div className="secret">
            <input id="password" className="input" type={shown ? 'text' : 'password'} autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
            <button type="button" className="link" aria-pressed={shown} onClick={() => setShown(!shown)}>{shown ? 'Hide' : 'Show'}</button>
          </div>
        </div>
        <button type="submit" className="btn primary wide" disabled={busy !== null}>
          {busy === 'password' && <span className="spin" aria-hidden="true" />}Sign in
        </button>
      </form>
      <p className="faint" style={{ margin: 0 }}>
        Just invited? Open the link in your email to choose a password, or continue with Google using the same address.
      </p>
      {/* Written out in full so a real build leaves this line out. */}
      {import.meta.env.VITE_USE_EMULATORS === 'true' && <p className="faint" style={{ margin: 0 }}>Local emulators: use a test account from e2e/seed.cjs.</p>}
    </>
  );
}

function Forgot({ email, onEmail, onBack }: { email: string; onEmail: (v: string) => void; onBack: () => void }) {
  const [state, setState] = useState<'idle' | 'busy' | 'sent'>('idle');
  const [error, setError] = useState<string | null>(null);
  const send = async (e: FormEvent) => {
    e.preventDefault();
    setState('busy');
    setError(null);
    try {
      await sendPasswordLink(email.trim());
      setState('sent');
    } catch (err) {
      setError((err as Error).message);
      setState('idle');
    }
  };
  return (
    <>
      <h1>Choose a new password</h1>
      <p className="muted">We email you a link. It also works if you have only used Google so far.</p>
      {error && <div className="error" role="alert">{error}</div>}
      {state === 'sent'
        ? <div className="good" role="status">If {email.trim()} is on the team, the link is on its way. Check spam too.</div>
        : (
          <form onSubmit={(e) => void send(e)}>
            <label className="field"><span>Email</span>
              <input className="input" type="email" autoComplete="username" required autoFocus value={email} onChange={(e) => onEmail(e.target.value)} placeholder="name@gmail.com" />
            </label>
            <button type="submit" className="btn primary wide" disabled={state === 'busy'}>
              {state === 'busy' && <span className="spin" aria-hidden="true" />}Email me a link
            </button>
          </form>
        )}
      <Button variant="ghost" onClick={onBack}>Back to sign in</Button>
    </>
  );
}
