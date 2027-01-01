import {
  createContext, useCallback, useContext, useEffect, useRef, useState,
  type ButtonHTMLAttributes, type CSSProperties, type ReactNode,
} from 'react';
import { Link, useLocation } from 'react-router';
import { messageOf } from '../firebase';
import { pageAt } from '../nav';
import { initial } from '../people';
import { Icon } from './icons';

// ─── Small pieces ─────────────────────────────────────────────────────────────

type Variant = 'primary' | 'danger' | 'warn' | 'ghost' | 'default';

export function Button({ variant = 'default', small, busy, children, className, ...rest }:
  ButtonHTMLAttributes<HTMLButtonElement> & { variant?: Variant; small?: boolean; busy?: boolean }) {
  const classes = ['btn', variant !== 'default' ? variant : '', small ? 'small' : '', className ?? ''].filter(Boolean).join(' ');
  return (
    <button type="button" {...rest} className={classes} disabled={busy || rest.disabled} aria-busy={busy || undefined}>
      {busy && <span className="spin" aria-hidden="true" />}
      {children}
    </button>
  );
}

export type Tone = 'ok' | 'gold' | 'danger' | 'warn' | 'info' | 'plain';
export function Badge({ tone = 'plain', children }: { tone?: Tone; children: ReactNode }) {
  return <span className={`badge ${tone === 'plain' ? '' : tone}`}>{children}</span>;
}

/** The page's icon, in the colour of its area of work, then its title. [lead] takes the icon's place. */
export function PageHead({ title, intro, actions, lead }: { title: string; intro?: ReactNode; actions?: ReactNode; lead?: ReactNode }) {
  const page = pageAt(useLocation().pathname);
  return (
    <header className="page-head">
      <div className="page-title">
        {lead ?? <span className="page-icon"><Icon name={page.icon} /></span>}
        <div>
          <h1>{title}</h1>
          {intro && <p>{intro}</p>}
        </div>
      </div>
      {actions && <div className="actions">{actions}</div>}
    </header>
  );
}

/** A name beside its letter, with a quieter line under it. */
export function Person({ name, to, children }: { name: string; to?: string; children?: ReactNode }) {
  return (
    <span className="person">
      <span className="avatar" aria-hidden="true">{initial(name)}</span>
      <span>{to ? <Link to={to}><b>{name}</b></Link> : <b>{name}</b>}{children}</span>
    </span>
  );
}

// ─── Shimmer placeholders ─────────────────────────────────────────────────────
// The shape of a page while its data loads, instead of a spinner and text.
// Screen readers still hear "Loading".

type Len = number | string;

/** One shimmering block. */
export function Sk({ w = '100%', h = 12, r, style }: { w?: Len; h?: Len; r?: Len; style?: CSSProperties }) {
  return <span className="sk" style={{ width: w, height: h, borderRadius: r, ...style }} />;
}

function Placeholder({ children }: { children: ReactNode }) {
  return (
    <div className="placeholder" role="status">
      <span className="sr-only">Loading</span>
      <div className="placeholder" aria-hidden="true">{children}</div>
    </div>
  );
}

// Widths that vary row to row, so placeholders read like real text.
const W = ['72%', '48%', '86%', '60%', '38%', '66%', '54%', '80%'];

/** A page title, its intro line and a button. */
export function SkHead({ button = true }: { button?: boolean }) {
  return (
    <div className="page-head">
      <div className="page-title"><Sk w={48} h={48} r={14} /><div className="sk-stack"><Sk w={220} h={26} r={8} /><Sk w={300} h={12} /></div></div>
      {button && <Sk w={84} h={32} r={9} />}
    </div>
  );
}

/** A table in a card: a header and [rows] rows of [cols] columns. */
export function SkTable({ cols = 4, rows = 6 }: { cols?: number; rows?: number }) {
  const grid = { gridTemplateColumns: `1.6fr repeat(${cols - 1}, 1fr)` };
  return (
    <div className="card sk-table">
      <div className="sk-tr head" style={grid}>{Array.from({ length: cols }, (_, c) => <Sk key={c} w={c === 0 ? 70 : 54} h={9} />)}</div>
      {Array.from({ length: rows }, (_, r) => (
        <div key={r} className="sk-tr" style={grid}>
          <div className="sk-stack"><Sk w={W[r % W.length]} h={13} /><Sk w={120} h={9} /></div>
          {Array.from({ length: cols - 1 }, (_, c) => <Sk key={c} w={W[(r + c + 3) % W.length]} h={11} />)}
        </div>
      ))}
    </div>
  );
}

/** Number tiles, as on the dashboard. */
export function SkTiles({ count = 4, icon = false, min = 168 }: { count?: number; icon?: boolean; min?: number }) {
  return (
    <div className="tiles" style={{ gridTemplateColumns: `repeat(auto-fill, minmax(${min}px, 1fr))` }}>
      {Array.from({ length: count }, (_, i) => (
        <div key={i} className="card card-pad sk-stack">
          {icon && <Sk w={36} h={36} r={10} />}
          <Sk w={W[i % W.length]} h={11} />
          <Sk w={64} h={26} r={7} />
          <Sk w={W[(i + 4) % W.length]} h={9} />
        </div>
      ))}
    </div>
  );
}

/** The dashboard's charts: one wide, two beside it. */
export function SkCharts() {
  const heights = [35, 60, 45, 80, 30, 55, 70, 40, 90, 50, 65, 38, 75, 58];
  return (
    <div className="charts">
      {[0, 1, 2].map((i) => (
        <div key={i} className="card chart-card" style={{ minHeight: i === 0 ? 330 : 170 }}>
          <div className="sk-row" style={{ justifyContent: 'space-between' }}><Sk w={110} h={12} /><Sk w={44} h={22} /></div>
          <div className="sk-bars">{heights.map((_, j) => <Sk key={j} h={`${heights[(j + i * 3) % heights.length]}%`} />)}</div>
        </div>
      ))}
    </div>
  );
}

/** Cards of text, as on the reports page. */
export function SkCards({ count = 3, lines = 3 }: { count?: number; lines?: number }) {
  return (
    <>
      {Array.from({ length: count }, (_, i) => (
        <div key={i} className="card card-pad sk-stack" style={{ gap: 10 }}>
          <div className="sk-row"><Sk w={160} h={15} /><Sk w={70} h={18} r={99} /></div>
          {Array.from({ length: lines }, (_, l) => <Sk key={l} w={W[(i + l) % W.length]} h={11} />)}
          <div className="sk-row"><Sk w={84} h={30} r={9} /><Sk w={84} h={30} r={9} /></div>
        </div>
      ))}
    </>
  );
}

/** Label and value pairs in a card, as in forms and member files. */
export function SkPanel({ rows = 5, title = true }: { rows?: number; title?: boolean }) {
  return (
    <div className="card card-pad sk-stack" style={{ gap: 14 }}>
      {title && <Sk w={150} h={20} r={7} />}
      {Array.from({ length: rows }, (_, i) => (
        <div key={i} className="sk-stack" style={{ gap: 6 }}><Sk w={110} h={9} /><Sk w={W[i % W.length]} h={14} /></div>
      ))}
    </div>
  );
}

/** A list on the left and the open item on the right, as in the review queue. */
export function SkSplit() {
  return (
    <div className="split">
      <div className="card" style={{ padding: 8 }}>
        {Array.from({ length: 7 }, (_, i) => (
          <div key={i} className="sk-row" style={{ padding: '10px 8px' }}>
            <Sk w={34} h={34} r="50%" />
            <div className="sk-stack" style={{ flex: 1, gap: 6 }}><Sk w={W[i % W.length]} h={12} /><Sk w="55%" h={9} /><Sk w={46} h={16} r={99} /></div>
          </div>
        ))}
      </div>
      <div className="card card-pad sk-stack" style={{ gap: 16 }}>
        <div className="sk-row" style={{ justifyContent: 'space-between' }}><div className="sk-stack"><Sk w={200} h={22} r={7} /><Sk w={160} h={10} /></div><Sk w={100} h={30} r={9} /></div>
        <div className="photos">{Array.from({ length: 3 }, (_, i) => <Sk key={i} h="auto" r={10} style={{ aspectRatio: '3 / 4' }} />)}</div>
        <div className="grid-2">{Array.from({ length: 8 }, (_, i) => <div key={i} className="sk-stack" style={{ gap: 6 }}><Sk w={90} h={9} /><Sk w={W[i % W.length]} h={13} /></div>)}</div>
      </div>
    </div>
  );
}

/** A whole page with a title, for pages that load before their header. */
export function SkPage({ children }: { children: ReactNode }) {
  return <Placeholder><SkHead />{children}</Placeholder>;
}

/** The body of a page under a header that is already shown. */
export function Loading({ children }: { children?: ReactNode }) {
  return <Placeholder>{children ?? <SkTable />}</Placeholder>;
}

export function ErrorBox({ error, onRetry }: { error: string; onRetry?: () => void }) {
  return (
    <div className="error" role="alert">
      {error}
      {onRetry && <> <Button small onClick={onRetry} style={{ marginLeft: 8 }}>Try again</Button></>}
    </div>
  );
}

/** The logo's arch, standing open. */
function EmptyArch() {
  return (
    <svg viewBox="0 0 64 60" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" aria-hidden="true">
      <path d="M8 58V30C8 17 15 9 24 3c9 6 16 14 16 27v28" /><path d="M24 58V30C24 17 31 9 40 3c9 6 16 14 16 27v28" /><path d="M2 58h60" />
    </svg>
  );
}

/** Nothing to show. [quiet] is one line, for a page with several such lists. */
export function Empty({ title, quiet, children }: { title: string; quiet?: boolean; children?: ReactNode }) {
  return <div className={`empty ${quiet ? 'quiet' : ''}`}>{!quiet && <EmptyArch />}<b>{title}</b>{children}</div>;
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
  'name-proof': 'Government ID', 'education-proof': 'Degree', 'employment-proof': 'Employment', 'live-photo': 'Live photo',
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
        {toasts.map((t) => <div key={t.id} className={`toast ${t.error ? 'error' : ''}`}><Icon name={t.error ? 'alert' : 'check'} />{t.text}</div>)}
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
  /** No reason is asked, only a yes. */
  noReason?: boolean;
  /** The exact text that must be typed, for actions that cannot be undone. */
  typeToConfirm?: string;
  /** A box to tick, off at first. Read it with useAskChoice. */
  checkbox?: string;
}

export interface ReasonAnswer { reason: string; checked: boolean }

interface DialogState extends ReasonOptions { resolve: (v: ReasonAnswer | null) => void }
const DialogContext = createContext<(o: ReasonOptions) => Promise<ReasonAnswer | null>>(async () => null);

export function DialogProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<DialogState | null>(null);
  const [text, setText] = useState('');
  const [typed, setTyped] = useState('');
  const [checked, setChecked] = useState(false);
  const ref = useRef<HTMLDialogElement>(null);

  const ask = useCallback((o: ReasonOptions) => new Promise<ReasonAnswer | null>((resolve) => {
    setText('');
    setTyped('');
    setChecked(false);
    setState({ ...o, resolve });
  }), []);

  useEffect(() => {
    const d = ref.current;
    if (!d) return;
    if (state && !d.open) d.showModal();
    if (!state && d.open) d.close();
  }, [state]);

  const finish = (value: string | null) => {
    state?.resolve(value === null ? null : { reason: value, checked });
    setState(null);
  };
  const ok = state && (state.optional || state.noReason || text.trim().length > 0) &&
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
              {!state.noReason && (
                <label className="field">
                  <span>{state.label ?? 'Reason'}{state.optional ? ' (optional)' : ''}</span>
                  <textarea className="input" value={text} maxLength={300} autoFocus onChange={(e) => setText(e.target.value)} />
                </label>
              )}
              {state.checkbox && (
                <label className="check">
                  <input type="checkbox" checked={checked} onChange={(e) => setChecked(e.target.checked)} />
                  <span>{state.checkbox}</span>
                </label>
              )}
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
export function useAskReason(): (o: ReasonOptions) => Promise<string | null> {
  const ask = useContext(DialogContext);
  return useCallback(async (o: ReasonOptions) => (await ask(o))?.reason ?? null, [ask]);
}

/** Asks for a reason and whether the box was ticked. Null if the person cancels. */
export const useAskChoice = () => useContext(DialogContext);
