import type { User } from 'firebase/auth';
import { useEffect, useRef, useState, type FormEvent } from 'react';
import { passwordProblem, PASSWORD_MIN } from '../authText';
import { initial, type StaffTitle } from '../people';
import { hasPassword, savePassword, useSession } from '../session';
import { Icon } from './icons';
import { Badge, Button, useAction } from './ui';

/** Who is signed in and as what, with their password and the way out. */
export function AccountMenu({ user, title }: { user: User; title: StaffTitle }) {
  const { signOut } = useSession();
  const [open, setOpen] = useState(false);
  const [setting, setSetting] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const name = user.displayName || user.email || 'You';

  useEffect(() => {
    if (!open) return;
    const away = (e: MouseEvent) => { if (!box.current?.contains(e.target as Node)) setOpen(false); };
    const key = (e: KeyboardEvent) => { if (e.key === 'Escape') setOpen(false); };
    document.addEventListener('mousedown', away);
    document.addEventListener('keydown', key);
    return () => { document.removeEventListener('mousedown', away); document.removeEventListener('keydown', key); };
  }, [open]);

  return (
    <div className="me" data-area="review" ref={box}>
      <button type="button" className="me-button" aria-expanded={open} aria-label="Your account" onClick={() => setOpen(!open)}>
        <span className="avatar" aria-hidden="true">{initial(name)}</span>
        <span className="me-words">{user.displayName || user.email?.split('@')[0]}<small>{title}</small></span>
        <Icon name="down" />
      </button>
      {open && (
        <div className="me-menu">
          <div className="me-card">
            {user.displayName && <b>{user.displayName}</b>}
            <span className="muted">{user.email}</span>
            <Badge tone="ok">{title}</Badge>
          </div>
          <button type="button" className="menu-item" onClick={() => { setOpen(false); setSetting(true); }}>
            <Icon name="key" />{hasPassword(user) ? 'Change password' : 'Set a password'}
          </button>
          <button type="button" className="menu-item" onClick={() => void signOut()}><Icon name="signout" />Sign out</button>
        </div>
      )}
      {setting && <PasswordDialog user={user} onClose={() => setSetting(false)} />}
    </div>
  );
}

function PasswordDialog({ user, onClose }: { user: User; onClose: () => void }) {
  const ref = useRef<HTMLDialogElement>(null);
  const [password, setPassword] = useState('');
  const [again, setAgain] = useState('');
  const [tried, setTried] = useState(false);
  const { busy, run } = useAction();
  const first = !hasPassword(user);
  const problem = passwordProblem(password, again);
  useEffect(() => { if (!ref.current?.open) ref.current?.showModal(); }, []);
  const save = async (e: FormEvent) => {
    e.preventDefault();
    setTried(true);
    if (problem) return;
    if (await run('password', () => savePassword(user, password), first ? 'Password set. You can use it or Google.' : 'Password changed.')) onClose();
  };
  return (
    <dialog ref={ref} onCancel={(e) => { e.preventDefault(); onClose(); }} aria-labelledby="password-title">
      <form onSubmit={(e) => void save(e)}>
        <div className="dialog-body">
          <h3 id="password-title">{first ? 'Set a password' : 'Change your password'}</h3>
          <p className="muted" style={{ margin: 0 }}>For this website only. {first ? 'Google keeps working too.' : ''}</p>
          <input type="text" autoComplete="username" value={user.email ?? ''} readOnly hidden />
          <label className="field"><span>New password, at least {PASSWORD_MIN} characters</span>
            <input className="input" type="password" autoComplete="new-password" autoFocus value={password} onChange={(e) => setPassword(e.target.value)} />
          </label>
          <label className="field"><span>The same again</span>
            <input className="input" type="password" autoComplete="new-password" value={again} onChange={(e) => setAgain(e.target.value)} />
          </label>
          {tried && problem && <div className="error" role="alert">{problem}</div>}
        </div>
        <div className="dialog-foot">
          <Button variant="ghost" onClick={onClose}>Cancel</Button>
          <button type="submit" className="btn primary" disabled={busy !== null}>Save password</button>
        </div>
      </form>
    </dialog>
  );
}
