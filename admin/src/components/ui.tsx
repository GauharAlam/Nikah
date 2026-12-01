import {
  createContext, useCallback, useContext, useEffect, useRef, useState,
  type ButtonHTMLAttributes, type ReactNode,
} from 'react';
import { messageOf } from '../firebase';

// ─── Small pieces ─────────────────────────────────────────────────────────────

type Variant = 'primary' | 'danger' | 'warn' | 'ghost' | 'default';

export function Button({ variant = 'default', small, busy, children, className, ...rest }:
  ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; small?: boolean; busy?: boolean }) {
  const classes = ['btn', variant !== 'default' ? variant : '', small ? 'small' : '', className ?? ''].filter(Boolean).join(' ');
  return (
    <button type="button" className={classes} disabled={busy || rest.disabled} aria-busy={busy || undefined} {...rest}>
      {busy && <span className="spin" aria-hidden="true" />}
      {children}
    </button>
  );
}

export type Tone = 'ok' | 'gold' | 'danger' | 'warn' | 'info' | 'plain';
export function Badge({ tone = 'plain', children }: { tone?: Tone; children: ReactNode }) {
  return <span className={`badge ${tone === 'plain' ? '' : tone}`}>{children}</span>;
}

export function PageHead({ title, intro, actions }: { title: string; intro?: ReactNode; actions?: ReactNode }) {
  return (
    <header className="page-head">
      <div>
        <h1>{title}</h1>
        {intro && <p>{intro}</p>}
      </div>
      {actions && <div className="actions">{actions}</div>}
    </header>
  );
}

export function Loading({ label = 'Loading…' }: { label?: string }) {
  return <div className="loading" role="status"><span className="spin" aria-hidden="true" />{label}</div>;
}

export function ErrorBox({ error, onRetry }: { error: string; onRetry?: () => void }) {
  return (
    <div className="error" role="alert">
      {error}
      {onRetry && <> <Button small onClick={onRetry} style={{ marginLeft: 8 }}>Try again</Button></>}
    </div>
  );
}

export function Empty({ title, children }: { title: string; children?: ReactNode }) {
  return <div className="empty"><b>{title}</b>{children}</div>;
}

// ─── Loading data ─────────────────────────────────────────────────────────────

export interface Loaded<T> { data: T | null; error: string | null; loading: boolean; reload: () => Promise<void> }

/** Runs [load] now and whenever [deps] change. Keeps the old data while reloading. */
export function useLoad<T>(load: () => Promise<T>, deps: unknown[] = []): Loaded<T> {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const latest = useRef(0);
  const reload = useCallback(async () => {
    const run = ++latest.current;
    setLoading(true);
    setError(null);
    try {
      const value = await load();
      if (run === latest.current) setData(value);
    } catch (e) {
      if (run === latest.current) setError(messageOf(e));
    } finally {
      if (run === latest.current) setLoading(false);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps);
  useEffect(() => { void reload(); }, [reload]);
  return { data, error, loading, reload };
}

// ─── Formatting ───────────────────────────────────────────────────────────────

const dateFmt = new Intl.DateTimeFormat('en-IN', { day: 'numeric', month: 'short', year: 'numeric' });
const timeFmt = new Intl.DateTimeFormat('en-IN', { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });

export const fmtDate = (ms: number | null | undefined) => (ms ? dateFmt.format(new Date(ms)) : '—');
export const fmtTime = (ms: number | null | undefined) => (ms ? timeFmt.format(new Date(ms)) : '—');

export function ago(ms: number | null | undefined): string {
  if (!ms) return '—';
  const mins = Math.round((Date.now() - ms) / 60000);
  if (mins < 1) return 'just now';
  if (mins < 60) return `${mins} min ago`;
  const hours = Math.round(mins / 60);
  if (hours < 24) return `${hours} h ago`;
  const days = Math.round(hours / 24);
  return days < 30 ? `${days} d ago` : fmtDate(ms);
}

export function ageFrom(dob: unknown): number | null {
  if (typeof dob !== 'number') return null;
  const d = new Date(dob);
  const now = new Date();
  let age = now.getFullYear() - d.getFullYear();
  if (now.getMonth() < d.getMonth() || (now.getMonth() === d.getMonth() && now.getDate() < d.getDate())) age--;
  return age;
}

export const STAGE_TONE: Record<string, Tone> = {
  approved: 'ok', submitted: 'gold', changes_requested: 'warn', rejected: 'danger', deleting: 'danger', draft: 'plain',
};
export const STAGE_LABEL: Record<string, string> = {
  approved: 'Approved', submitted: 'Waiting for review', changes_requested: 'Changes requested',
  rejected: 'Rejected', deleting: 'Being deleted', draft: 'Not submitted',
};
export const DOC_LABEL: Record<string, string> = {
  'name-proof': 'Government ID', 'education-proof': 'Degree', 'employment-proof': 'Employment',
};
export const DOC_STATUS_TONE: Record<string, Tone> = {
  approved: 'ok', pending: 'gold', under_review: 'info', rejected: 'danger', resubmission_required: 'warn',
};

export function StageBadge({ stage }: { stage: string }) {
  return <Badge tone={STAGE_TONE[stage] ?? 'plain'}>{STAGE_LABEL[stage] ?? stage}</Badge>;
}

// ─── Toasts ───────────────────────────────────────────────────────────────────

interface Toast { id: number; text: string; error: boolean }
const ToastContext = createContext<(text: string, error?: boolean) => void>(() => undefined);

export function ToastProvider({ children }: { children: ReactNode }) {
  const [toasts, setToasts] = useState<Toast[]>([]);
  const push = useCallback((text: string, error = false) => {
    const id = Date.now() + Math.random();
    setToasts((t) => [...t, { id, text, error }]);
    setTimeout(() => setToasts((t) => t.filter((x) => x.id !== id)), error ? 7000 : 4000);
  }, []);
  return (
    <ToastContext.Provider value={push}>
      {children}
      <div className="toasts" aria-live="polite">
        {toasts.map((t) => <div key={t.id} className={`toast ${t.error ? 'error' : ''}`}>{t.text}</div>)}
      </div>
    </ToastContext.Provider>
  );
}

export const useToast = () => useContext(ToastContext);

/** Runs a server action, says what happened, and reports whether it worked. */
export function useAction() {
  const toast = useToast();
  const [busy, setBusy] = useState<string | null>(null);
  const run = useCallback(async (key: string, action: () => Promise<unknown>, done?: string): Promise<boolean> => {
    setBusy(key);
    try {
      await action();
      if (done) toast(done);
      return true;
    } catch (e) {
      toast(messageOf(e), true);
      return false;
    } finally {
      setBusy(null);
    }
  }, [toast]);
  return { busy, run };
}

// ─── Dialogs ──────────────────────────────────────────────────────────────────

export interface ReasonOptions {
  title: string;
  body?: ReactNode;
  label?: string;
  templates?: string[];
  confirm: string;
  tone?: 'primary' | 'danger' | 'warn';
  /** Empty text allowed. */
  optional?: boolean;
  /** The exact text that must be typed, for actions that cannot be undone. */
  typeToConfirm?: string;
}

interface DialogState extends ReasonOptions { resolve: (v: string | null) => void }
const DialogContext = createContext<(o: ReasonOptions) => Promise<string | null>>(async () => null);

export function DialogProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<DialogState | null>(null);
  const [text, setText] = useState('');
  const [typed, setTyped] = useState('');
  const ref = useRef<HTMLDialogElement>(null);

  const ask = useCallback((o: ReasonOptions) => new Promise<string | null>((resolve) => {
    setText('');
    setTyped('');
    setState({ ...o, resolve });
  }), []);

  useEffect(() => {
    const d = ref.current;
    if (!d) return;
    if (state && !d.open) d.showModal();
    if (!state && d.open) d.close();
  }, [state]);

  const finish = (value: string | null) => {
    state?.resolve(value);
    setState(null);
  };
  const ok = state && (state.optional || text.trim().length > 0) &&
    (!state.typeToConfirm || typed.trim() === state.typeToConfirm);

  return (
    <DialogContext.Provider value={ask}>
      {children}
      <dialog ref={ref} onCancel={(e) => { e.preventDefault(); finish(null); }} aria-labelledby="dialog-title">
        {state && (
          <form method="dialog" onSubmit={(e) => { e.preventDefault(); if (ok) finish(text.trim()); }}>
            <div className="dialog-body">
              <h3 id="dialog-title">{state.title}</h3>
              {state.body && <div className="muted">{state.body}</div>}
              {state.templates && state.templates.length > 0 && (
                <div className="templates" aria-label="Common reasons">
                  {state.templates.map((t) => <button key={t} type="button" onClick={() => setText(t)}>{t}</button>)}
                </div>
              )}
              <label className="field">
                <span>{state.label ?? 'Reason'}{state.optional ? ' (optional)' : ''}</span>
                <textarea className="input" value={text} maxLength={300} autoFocus onChange={(e) => setText(e.target.value)} />
              </label>
              {state.typeToConfirm && (
                <label className="field">
                  <span>Type <b className="mono">{state.typeToConfirm}</b> to confirm</span>
                  <input className="input mono" value={typed} onChange={(e) => setTyped(e.target.value)} />
                </label>
              )}
            </div>
            <div className="dialog-foot">
              <Button variant="ghost" onClick={() => finish(null)}>Cancel</Button>
              <button type="submit" className={`btn ${state.tone ?? 'primary'}`} disabled={!ok}>{state.confirm}</button>
            </div>
          </form>
        )}
      </dialog>
    </DialogContext.Provider>
  );
}

/** Asks for a reason. Resolves to null if the person cancels. */
export const useAskReason = () => useContext(DialogContext);
