import { useEffect, useRef, useState, type CSSProperties } from 'react';
import { api } from '../api';
import { acceptRate, funnelRows } from '../funnel';
import { narrowest, riverPart } from '../trend';
import { Count } from './Count';
import { ErrorBox, fmtDate, Sk, useLoad } from './ui';

/** True once the thing has been on the screen, so a drawing plays when it is seen and not before. */
function useSeen<T extends Element>() {
  const ref = useRef<T>(null);
  const [seen, setSeen] = useState(false);
  useEffect(() => {
    if (!ref.current || seen) return;
    const watch = new IntersectionObserver((e) => { if (e.some((x) => x.isIntersecting)) setSeen(true); }, { threshold: 0.35 });
    watch.observe(ref.current);
    return () => watch.disconnect();
  }, [seen]);
  return { ref, seen };
}

/** How far members get, as a river that narrows from signing up to sharing numbers. Counts only. On a phone it is a list. */
export function FunnelRiver() {
  const [days, setDays] = useState(30);
  const { ref, seen } = useSeen<HTMLElement>();
  const funnel = useLoad(() => api.funnel(days), [days]);
  const f = funnel.data;
  const rows = f ? funnelRows(f) : [];
  // Before the history starts, and in the first days, nobody is past signing up. That is not a drop.
  const moved = rows.some((r, i) => i > 0 && r.members > 0);
  const least = moved ? narrowest(rows) : null;
  const end = rows[rows.length - 1];
  // A step with anyone in it is never too thin to see.
  const shares = rows.map((r) => (r.members > 0 ? Math.max(3, Math.min(100, r.ofFirst)) : 0.6));
  return (
    <section ref={ref} className={`card river-card ${seen ? 'seen' : ''}`} aria-labelledby="funnel">
      <div className="card-title">
        <div>
          <h2 id="funnel">How far members get</h2>
          {f && end && <p className="muted">{rows[0].members === 0 ? 'Nobody signed up in this time.' : !moved ? `${rows[0].members.toLocaleString('en-IN')} signed up. Nobody is counted at a later step yet.` : <>Of {rows[0].members.toLocaleString('en-IN')} who signed up, {end.members.toLocaleString('en-IN')} shared numbers.{least !== null && <> The biggest drop is before <b>{rows[least].label}</b>: {rows[least].ofPrevious}% go on.</>}</>}</p>}
        </div>
        <div className="segments" role="group" aria-label="Period">
          {[7, 30, 90].map((d) => <button key={d} type="button" aria-pressed={d === days} onClick={() => setDays(d)}>{d} days</button>)}
        </div>
      </div>
      {funnel.error && <ErrorBox error={funnel.error} onRetry={() => void funnel.reload()} />}
      {!f && !funnel.error && <Sk h={250} r={14} />}
      {f && (
        <div className={funnel.loading ? 'is-loading' : undefined}>
          <div className="river" style={{ '--steps': rows.length } as CSSProperties} aria-hidden="true">
            <div className="river-row">{rows.map((r) => <div key={r.key}><span>{r.label}</span><b><Count value={r.members} /></b></div>)}</div>
            <svg viewBox={`0 0 ${rows.length * 100} 100`} preserveAspectRatio="none">
              {rows.map((r, i) => <path key={r.key} d={riverPart(shares, i)} style={{ fill: `var(--river-${i + 1})`, '--i': i } as CSSProperties} />)}
            </svg>
            <div className="river-row under">{rows.map((r, i) => (
              <div key={r.key}>
                {i > 0 && moved && <em className={i === least ? 'least' : undefined}>{r.ofPrevious}% go on</em>}
                <small>{i === 0 ? 'everyone' : `${r.ofFirst}% of sign-ups`}</small>
              </div>
            ))}</div>
          </div>
          <div className="river-list"><table>
            <caption className="sr-only">How far members get</caption>
            <thead className="sr-only"><tr><th>Step</th><th>Members</th><th>Of those who signed up</th><th>Of the step before</th></tr></thead>
            <tbody>
              {rows.map((r, i) => (
                <tr key={r.key} style={{ '--w': `${Math.min(100, r.ofFirst)}%`, '--c': `var(--river-${i + 1})` } as CSSProperties}>
                  <th scope="row">{r.label}</th><td><b>{r.members.toLocaleString('en-IN')}</b></td><td>{r.ofFirst}%</td><td className="sr-only">{r.ofPrevious === null ? '' : `${r.ofPrevious}%`}</td>
                </tr>
              ))}
            </tbody>
          </table></div>
          <p className="faint river-foot">
            {f.proposals.sent.toLocaleString('en-IN')} proposals sent, {acceptRate(f)}% got a yes.
            {f.historySince ? ` History is kept from ${fmtDate(f.historySince)}, so earlier steps are not counted.` : ' History starts with the next deploy.'}
          </p>
        </div>
      )}
    </section>
  );
}
