import { useState, type CSSProperties } from 'react';
import { Link } from 'react-router';
import type { Stats } from '../api';
import { stars } from '../trend';
import { Count } from './Count';

/** Everyone who signed up, as eight-pointed stars in the colour of where their profile is. The list gives the numbers. */
export function MemberStars({ s }: { s: Stats }) {
  const [only, setOnly] = useState<number | null>(null);
  const known = s.stages.approved + s.stages.submitted + s.stages.changesRequested + s.stages.rejected;
  const parts = [
    { label: 'Approved', value: s.stages.approved, color: 'var(--part-1)' },
    { label: 'Waiting for review', value: s.stages.submitted, color: 'var(--part-2)' },
    { label: 'Asked to change', value: s.stages.changesRequested, color: 'var(--part-3)' },
    { label: 'Rejected', value: s.stages.rejected, color: 'var(--part-4)' },
    { label: 'Not submitted yet', value: Math.max(0, s.users - known), color: 'var(--part-5)' },
  ];
  const each = stars(parts.map((p) => p.value)).flatMap((n, i) => Array.from({ length: n }, () => i));
  const columns = each.length > 60 ? 14 : each.length > 24 ? 10 : 8;
  return (
    <div className="card members-card">
      <div className="card-title"><h2>Members</h2><Link to="/members">See everyone</Link></div>
      <p className="members-total"><b><Count value={s.users} /></b> signed up, {s.newThisWeek} this week</p>
      <div className={`star-field ${only !== null ? 'picking' : ''}`} style={{ '--columns': columns } as CSSProperties} aria-hidden="true">
        {each.map((p, i) => <i key={i} className={p === only ? 'on' : undefined} style={{ '--c': parts[p].color, '--i': i } as CSSProperties} onPointerEnter={() => setOnly(p)} onPointerLeave={() => setOnly(null)} />)}
      </div>
      <p className="faint">{s.users > 100 ? 'One star is 1% of members.' : 'One star is one member.'}</p>
      <ul className="star-key">
        {parts.map((p, i) => (
          <li key={p.label} className={only === i ? 'on' : undefined} style={{ '--c': p.color } as CSSProperties} onPointerEnter={() => setOnly(i)} onPointerLeave={() => setOnly(null)}>
            <span>{p.label}</span><b>{p.value.toLocaleString('en-IN')}</b>
          </li>
        ))}
      </ul>
    </div>
  );
}
