import { useId, useState, type CSSProperties, type KeyboardEvent } from 'react';
import type { Area } from '../nav';
import { dots, softLine, ticks, weeks, weekText } from '../trend';
import { Count } from './Count';

const dayFmt = new Intl.DateTimeFormat('en-IN', { day: 'numeric', month: 'short' });
const longFmt = new Intl.DateTimeFormat('en-IN', { weekday: 'long', day: 'numeric', month: 'short' });

/** The dates of the last [n] days in India, oldest first. */
function lastDays(n: number): Date[] {
  const today = new Date();
  return Array.from({ length: n }, (_, i) => new Date(today.getTime() - (n - 1 - i) * 86400000));
}

export interface Measure { key: string; title: string; values: number[]; area: Area }

/**
 * The last 14 days, one measure at a time. Each tab says its week in numbers and has a small line of its own, so
 * nothing is hidden behind it; the open one is drawn large. This week is in full colour and the week before is pale.
 */
export function TrendCard({ measures }: { measures: Measure[] }) {
  const [open, setOpen] = useState(0);
  const id = useId();
  const keys = (e: KeyboardEvent) => {
    const step = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0;
    if (!step) return;
    const next = (open + step + measures.length) % measures.length;
    setOpen(next);
    document.getElementById(`${id}${next}`)?.focus();
  };
  return (
    <div className="card trend">
      <div className="trend-tabs" role="tablist" aria-label="What to show" onKeyDown={keys}>
        {measures.map((m, i) => (
          <button key={m.key} id={`${id}${i}`} type="button" role="tab" aria-selected={i === open} aria-controls={`${id}chart`} tabIndex={i === open ? 0 : -1}
            data-area={m.area} className="trend-tab" onClick={() => setOpen(i)}>
            <span className="trend-name">{m.title}</span>
            <span className="trend-now"><Count value={weeks(m.values).now} /> <small>this week</small></span>
            <span className="trend-note">{weekText(m.values)}</span>
            <Spark values={m.values} />
          </button>
        ))}
      </div>
      <div id={`${id}chart`} role="tabpanel" aria-labelledby={`${id}${open}`}>
        <Chart key={measures[open].key} measure={measures[open]} />
      </div>
    </div>
  );
}

function Spark({ values }: { values: number[] }) {
  const top = Math.max(1, ...values);
  return <svg className="spark" viewBox="0 -6 100 112" preserveAspectRatio="none" aria-hidden="true"><path d={softLine(dots(values, top))} /></svg>;
}

function Chart({ measure: m }: { measure: Measure }) {
  const days = lastDays(m.values.length);
  const lines = ticks(Math.max(0, ...m.values));
  const points = dots(m.values, lines[lines.length - 1]);
  const line = softLine(points);
  const last = m.values.length - 1;
  // Today is not over, so the way to it is a dashed line and not a fall.
  const ended = last > 0 ? points[last - 1].x : 0;
  const split = points.length > 7 ? (points[last - 7].x + points[last - 6].x) / 2 : 0;
  const [at, setAt] = useState<number | null>(null);
  const id = useId();
  const day = (i: number) => (i === last ? 'Today' : dayFmt.format(days[i]));
  const keys = (e: KeyboardEvent) => {
    const step = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0;
    if (!step) return;
    e.preventDefault();
    setAt(Math.min(last, Math.max(0, (at ?? last) + step)));
  };
  return (
    <div className="trend-chart" data-area={m.area}>
      <div className="trend-weeks" aria-hidden="true"><span style={{ left: 0, width: `${split}%` }}>Last week</span><span style={{ left: `${split}%`, width: `${100 - split}%` }}>This week</span></div>
      <div className="trend-plot" tabIndex={0} role="group" aria-label={`${m.title}, day by day. Use the arrow keys.`}
        onKeyDown={keys} onFocus={() => setAt((a) => a ?? last)} onBlur={() => setAt(null)} onPointerLeave={() => setAt(null)}
        onPointerMove={(e) => { const box = e.currentTarget.getBoundingClientRect(); setAt(Math.min(last, Math.max(0, Math.round(((e.clientX - box.left) / box.width) * last)))); }}>
        {lines.map((n) => <div key={n} className={`plot-line ${n === 0 ? 'base' : ''}`} style={{ bottom: `${(n / lines[lines.length - 1]) * 100}%` }} aria-hidden="true"><span>{n}</span></div>)}
        <div className="trend-now-band" style={{ left: `${split}%` }} aria-hidden="true" />
        <svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true">
          <defs>
            <linearGradient id={`${id}fill`} x1="0" x2="0" y1="0" y2="1"><stop offset="0" stopColor="var(--mark)" stopOpacity="0.3" /><stop offset="1" stopColor="var(--mark)" stopOpacity="0.02" /></linearGradient>
            <clipPath id={`${id}before`}><rect x="-2" y="-10" width={split + 2} height="120" /></clipPath>
            <clipPath id={`${id}now`}><rect x={split} y="-10" width={ended - split} height="120" /></clipPath>
            <clipPath id={`${id}today`}><rect x={ended} y="-10" width={104 - ended} height="120" /></clipPath>
          </defs>
          {['before', 'now', 'today'].map((part) => (
            <g key={part} className={part} clipPath={`url(#${id}${part})`}>
              <path className="wash" d={`${line}L100 100L0 100Z`} fill={`url(#${id}fill)`} />
              <path className="line" d={line} />
            </g>
          ))}
        </svg>
        <span className="trend-dot end" style={{ left: `${points[last].x}%`, top: `${points[last].y}%` }} aria-hidden="true" />
        {at !== null && (
          <>
            <span className="trend-hair" style={{ left: `${points[at].x}%` }} aria-hidden="true" />
            <span className="trend-dot" style={{ left: `${points[at].x}%`, top: `${points[at].y}%` }} aria-hidden="true" />
            <div className="trend-tip" role="status" style={{ left: `${points[at].x}%`, '--side': at < 3 ? '0%' : at > last - 3 ? '-100%' : '-50%', top: `${points[at].y}%` } as CSSProperties}>
              <b>{m.values[at]}</b><span>{at === last ? 'Today, so far' : longFmt.format(days[at])}</span>
              {at >= 7 && <small>{m.values[at - 7]} on the same day last week</small>}
            </div>
          </>
        )}
      </div>
      <div className="trend-days" aria-hidden="true">{points.map((p, i) => (last - i) % 3 === 0 && <span key={i} style={{ left: `${p.x}%` }} className={i === last ? 'last' : undefined}>{day(i)}</span>)}</div>
      <table className="sr-only">
        <caption>{m.title}, by day</caption>
        <tbody>{m.values.map((v, i) => <tr key={i}><th>{dayFmt.format(days[i])}</th><td>{v}</td></tr>)}</tbody>
      </table>
    </div>
  );
}
