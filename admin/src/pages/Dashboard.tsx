import { useState } from 'react';
import { Link } from 'react-router';
import { api, type Stats } from '../api';
import { acceptRate, funnelRows } from '../funnel';
import { useStats } from '../App';
import { BarChart } from '../components/BarChart';
import { Arcade, Icon } from '../components/icons';
import { Button, ErrorBox, Loading, ago, fmtDate, useLoad, Sk, SkCharts, SkTiles } from '../components/ui';
import type { Area } from '../nav';
import { firstName } from '../people';
import { useStaff } from '../session';

/** One thing that needs a decision, with the way straight to it. */
function Todo({ icon, label, value, note, to, area, late }: {
  icon: string; label: string; value: number; note: string; to: string; area: Area; late?: boolean;
}) {
  const clear = value === 0;
  return (
    <Link to={to} data-area={area} className={`card todo-card ${clear ? 'clear' : ''}`}>
      <span className="todo-icon"><Icon name={clear ? 'check' : icon} /></span>
      <span className="todo-label">{label}</span>
      <span className="todo-value">{value}</span>
      <span className={`todo-note ${late ? 'late' : ''}`}>{clear ? 'All clear' : note}</span>
    </Link>
  );
}

function Tile({ label, value, note, to, alarm, icon, area }: {
  label: string; value: number | string; note?: string; to?: string; alarm?: boolean; icon: string; area: Area;
}) {
  const body = (
    <>
      <span className="label"><Icon name={icon} />{label}</span>
      <span className="value">{typeof value === 'number' ? value.toLocaleString('en-IN') : value}</span>
      {note && <span className="note">{note}</span>}
    </>
  );
  const cls = `card tile ${alarm ? 'alarm' : ''}`;
  return to ? <Link to={to} data-area={area} className={cls}>{body}</Link> : <div data-area={area} className={cls}>{body}</div>;
}

const today = new Intl.DateTimeFormat('en-IN', { weekday: 'long', day: 'numeric', month: 'long' });

export function Dashboard() {
  const staff = useStaff();
  const { data: s, error, loading, reload } = useStats();

  const waiting = s ? s.queue + s.documents + s.reports + s.held : 0;
  const oldest = s?.oldestWaitingAt ?? null;
  const late = oldest !== null && Date.now() - oldest > 24 * 3600000;
  // The first queue with something in it, safety before routine work.
  const next = !s ? null : s.reports + s.held > 0 ? ['/reports', 'Start with reports'] : s.queue > 0 ? ['/review', 'Start reviewing'] : s.documents > 0 ? ['/documents', 'Check documents'] : null;
  return (
    <div className="stack" style={{ gap: 26 }}>
      <header className="banner">
        <Arcade top />
        <div>
          <h1>Salaam, {firstName(staff.user.displayName, staff.email)}</h1>
          <p>{today.format(new Date())}{s && <>. {waiting === 0 ? 'Nothing is waiting for you.' : `${waiting} thing${waiting === 1 ? '' : 's'} waiting for a decision.`}</>}</p>
        </div>
        <div className="actions">
          {next && <Link className="btn leaf" to={next[0]}>{next[1]}</Link>}
          <Button busy={loading && !!s} onClick={() => void reload()}>Refresh</Button>
        </div>
      </header>

      {error && !s && <ErrorBox error={error} onRetry={() => void reload()} />}
      {!s && !error && (
        <Loading>
          <div className="todo">{[0, 1, 2, 3].map((i) => <div key={i} className="card card-pad sk-row"><Sk w={44} h={44} r={13} /><div className="sk-stack" style={{ flex: 1 }}><Sk w="70%" h={12} /><Sk w="45%" h={9} /></div></div>)}</div>
          <SkCharts />
          <SkTiles count={6} />
        </Loading>
      )}
      {s && (
        <>
          <section aria-labelledby="attention">
            <h2 id="attention" className="section-title">Needs a decision</h2>
            <div className="todo">
              <Todo icon="review" label="Profiles to review" value={s.queue} to="/review" area="review" late={late}
                note={oldest !== null ? `Oldest has waited ${ago(oldest).replace(' ago', '')}` : s.edits ? `${s.edits} of them are edits` : 'New and edited'} />
              <Todo icon="documents" label="Documents" value={s.documents} to="/documents" area="review" note="ID, degree, work" />
              <Todo icon="reports" label="Open reports" value={s.reports} to="/reports" area="safety" note="Members and system" />
              <Todo icon="hold" label="Profiles on hold" value={s.held} to="/reports" area="safety" note="Hidden until you decide" />
              {staff.role === 'admin' && s.support !== undefined && (
                <Todo icon="chat" label="Members waiting" value={s.support} to="/support" area="review" note="Wrote to the team" />
              )}
            </div>
          </section>

          {s.trend && (
            <section aria-labelledby="trend">
              <h2 id="trend" className="section-title">Last 14 days</h2>
              <div className="charts">
                <BarChart title="Sign-ups" values={s.trend.signups} area="people" tall />
                <BarChart title="Profiles approved" values={s.trend.approvals} area="review" />
                <BarChart title="Reports received" values={s.trend.reports} area="safety" />
              </div>
            </section>
          )}

          <StageCard s={s} />

          <section aria-labelledby="activity">
            <h2 id="activity" className="section-title">Right now</h2>
            <div className="tiles">
              <Tile icon="live" area="people" label="Live in discovery" value={s.live} note="Others can see them" />
              <Tile icon="matches" area="people" label="Active matches" value={s.activeMatches} />
              <Tile icon="proposals" area="people" label="Proposals waiting" value={s.pendingProposals} />
              <Tile icon="payments" area="business" label="Purchases" value={s.purchasesLast30Days} note="Last 30 days" to={staff.role === 'admin' ? '/payments' : undefined} />
              <Tile icon="bans" area="safety" label="Suspended" value={s.suspended} note={s.disabled ? `${s.disabled} sign-ins switched off` : undefined} alarm={s.suspended > 0} />
              <Tile icon="trash" area="system" label="Deletions running" value={s.deletionsPending} note="Retried every hour" />
            </div>
          </section>

          <FunnelCard />
        </>
      )}
    </div>
  );
}

/** Everyone who signed up, by where their profile is. */
function StageCard({ s }: { s: Stats }) {
  const known = s.stages.approved + s.stages.submitted + s.stages.changesRequested + s.stages.rejected;
  const parts = [
    { label: 'Approved', value: s.stages.approved, color: 'var(--ok)' },
    { label: 'Waiting for review', value: s.stages.submitted, color: 'var(--people-mark)' },
    { label: 'Asked to change', value: s.stages.changesRequested, color: 'var(--business-mark)' },
    { label: 'Rejected', value: s.stages.rejected, color: 'var(--danger)' },
    { label: 'Not submitted yet', value: Math.max(0, s.users - known), color: 'var(--border-strong)' },
  ];
  return (
    <section aria-labelledby="members">
      <h2 id="members" className="section-title">Members</h2>
      <div className="card card-pad stack" style={{ gap: 16 }}>
        <div className="actions" style={{ justifyContent: 'space-between' }}>
          <div className="actions" style={{ alignItems: 'baseline', gap: 10 }}>
            <span className="score">{s.users.toLocaleString('en-IN')}</span>
            <span className="muted">signed up, {s.newThisWeek} this week</span>
          </div>
          <Link to="/members">See everyone</Link>
        </div>
        <div className="stages" aria-hidden="true">
          {parts.filter((p) => p.value > 0).map((p) => <i key={p.label} title={`${p.label}: ${p.value}`} style={{ flexGrow: p.value, ['--c' as string]: p.color }} />)}
        </div>
        <ul className="stage-key">
          {parts.map((p) => <li key={p.label} style={{ ['--c' as string]: p.color }}><b>{p.value.toLocaleString('en-IN')}</b><span>{p.label}</span></li>)}
        </ul>
      </div>
    </section>
  );
}

/** How far members get, from signing up to sharing numbers. Counts only. */
function FunnelCard() {
  const [days, setDays] = useState(30);
  const funnel = useLoad(() => api.funnel(days), [days]);
  const f = funnel.data;
  return (
    <section aria-labelledby="funnel">
      <div className="actions" style={{ justifyContent: 'space-between', marginBottom: 12 }}>
        <h2 id="funnel" className="section-title" style={{ margin: 0 }}>How far members get</h2>
        <select className="input" aria-label="Period" value={days} onChange={(e) => setDays(Number(e.target.value))} style={{ width: 'auto' }}>
          {[7, 30, 90].map((d) => <option key={d} value={d}>Last {d} days</option>)}
        </select>
      </div>
      {funnel.error && <ErrorBox error={funnel.error} onRetry={() => void funnel.reload()} />}
      {!f && !funnel.error && <Sk h={220} r={14} />}
      {f && (
        <div className="card">
          {/* Scrolls sideways on a phone instead of widening the page. */}
          <div className="table-wrap">
            <table className="funnel">
              <thead><tr><th>Step</th><th>Members</th><th style={{ width: '42%' }}>Of those who signed up</th><th>Of the step before</th></tr></thead>
              <tbody>
                {funnelRows(f).map((r) => (
                  <tr key={r.key}>
                    <td className="nowrap">{r.label}</td>
                    <td><b>{r.members.toLocaleString('en-IN')}</b></td>
                    <td>
                      <div className="actions" style={{ gap: 12 }}>
                        <div className="track spacer" aria-hidden="true">{r.members > 0 && <i style={{ width: `${Math.min(100, r.ofFirst)}%` }} />}</div>
                        <span style={{ width: 42 }}>{r.ofFirst}%</span>
                      </div>
                    </td>
                    <td className="muted">{r.ofPrevious === null ? '' : `${r.ofPrevious}%`}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="faint card-pad" style={{ margin: 0, borderTop: '1px solid var(--border)', paddingBlock: 14 }}>
            {f.proposals.sent} proposals sent, {acceptRate(f)}% got a yes.
            {f.historySince ? ` History is kept from ${fmtDate(f.historySince)}, so earlier steps are not counted.` : ' History starts with the next deploy.'}
          </p>
        </div>
      )}
    </section>
  );
}
