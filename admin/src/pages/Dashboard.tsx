import { Link } from 'react-router';
import { useStats } from '../App';
import { Count } from '../components/Count';
import { FunnelRiver } from '../components/FunnelRiver';
import { Icon, Lattice } from '../components/icons';
import { MemberStars } from '../components/MemberStars';
import { TrendCard } from '../components/TrendChart';
import { ago, Button, ErrorBox, Loading, Sk, starLight } from '../components/ui';
import type { Area } from '../nav';
import { firstName } from '../people';
import { useStaff } from '../session';

/** One thing that needs a decision, with the way straight to it. */
function Todo({ icon, label, value, note, to, area, late }: {
  icon: string; label: string; value: number; note: string; to: string; area: Area; late?: boolean;
}) {
  const clear = value === 0;
  return (
    <Link to={to} data-area={area} className={`todo-card ${clear ? 'clear' : ''} ${late ? 'late' : ''}`}>
      <span className="todo-icon"><Icon name={clear ? 'check' : icon} /></span>
      <span className="todo-value"><Count value={value} /></span>
      <span className="todo-label">{label}</span>
      <span className="todo-note">{clear ? 'All clear' : note}</span>
    </Link>
  );
}

/** One number of the app as it is this minute. */
function Now({ label, value, note, to, alarm, icon, area, pulse }: {
  label: string; value: number; note?: string; to?: string; alarm?: boolean; icon: string; area: Area; pulse?: boolean;
}) {
  const body = (
    <>
      <span className={`now-icon ${pulse && value > 0 ? 'pulse' : ''}`}><Icon name={icon} /></span>
      <span className="now-value"><Count value={value} /></span>
      <span className="now-label">{label}</span>
      {note && <span className="now-note">{note}</span>}
    </>
  );
  const cls = `now ${alarm ? 'alarm' : ''}`;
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
    <div className="dash">
      <header className="banner" onPointerMove={starLight}>
        <Lattice /><Lattice className="lit" />
        <div className="banner-words">
          <p>{today.format(new Date())}</p>
          <h1>Salaam, {firstName(staff.user.displayName, staff.email)}</h1>
          {s && <p className="banner-line">{waiting === 0 ? 'Nothing is waiting for you.' : `${waiting} thing${waiting === 1 ? '' : 's'} waiting for a decision.`}</p>}
          <div className="actions">
            {next && <Link className="btn gold" to={next[0]}>{next[1]}<Icon name="arrow" /></Link>}
            <Button busy={loading && !!s} onClick={() => void reload()}>Refresh</Button>
          </div>
        </div>
        <img className="banner-mark" src="/mark.svg" alt="" />
      </header>

      {error && !s && <ErrorBox error={error} onRetry={() => void reload()} />}
      {!s && !error && (
        <Loading>
          <div className="todo">{[0, 1, 2, 3, 4].map((i) => <div key={i} className="todo-card"><Sk w={38} h={38} r={12} /><Sk w={54} h={30} r={8} /><Sk w="70%" h={12} /><Sk w="50%" h={10} /></div>)}</div>
          <div className="dash-main"><Sk h={470} r={20} /><Sk h={470} r={20} /></div>
          <Sk h={120} r={20} />
        </Loading>
      )}
      {s && (
        <>
          <section aria-labelledby="attention">
            <h2 id="attention" className="sr-only">Needs a decision</h2>
            <div className="todo">
              <Todo icon="review" label="Profiles to review" value={s.queue} to="/review" area="review" late={late}
                note={oldest !== null ? `Oldest waits ${ago(oldest).replace(' ago', '')}` : s.edits ? `${s.edits} of them are edits` : 'New and edited'} />
              <Todo icon="documents" label="Documents" value={s.documents} to="/documents" area="review" note="ID, degree, work" />
              <Todo icon="reports" label="Open reports" value={s.reports} to="/reports" area="safety" note="Members and system" />
              <Todo icon="hold" label="Profiles on hold" value={s.held} to="/reports" area="safety" note="Hidden until you decide" />
              {staff.role === 'admin' && s.support !== undefined && (
                <Todo icon="chat" label="Members waiting" value={s.support} to="/support" area="review" note="Wrote to the team" />
              )}
            </div>
          </section>

          <div className={s.trend ? 'dash-main' : undefined}>
            {s.trend && (
              <section aria-labelledby="trend">
                <h2 id="trend" className="sr-only">Last 14 days</h2>
                <TrendCard measures={[
                  { key: 'signups', title: 'Sign-ups', values: s.trend.signups, area: 'people' },
                  { key: 'approvals', title: 'Profiles approved', values: s.trend.approvals, area: 'review' },
                  { key: 'reports', title: 'Reports received', values: s.trend.reports, area: 'safety' },
                ]} />
              </section>
            )}
            <MemberStars s={s} />
          </div>

          <section className="card now-row" aria-labelledby="activity">
            <h2 id="activity" className="sr-only">Right now</h2>
            <Now icon="live" area="review" label="Live in discovery" value={s.live} pulse />
            <Now icon="matches" area="review" label="Active matches" value={s.activeMatches} />
            <Now icon="proposals" area="review" label="Proposals waiting" value={s.pendingProposals} />
            <Now icon="payments" area="business" label="Purchases" value={s.purchasesLast30Days} note="Last 30 days" to={staff.role === 'admin' ? '/payments' : undefined} />
            <Now icon="bans" area="safety" label="Suspended" value={s.suspended} note={s.disabled ? `${s.disabled} sign-ins switched off` : undefined} alarm={s.suspended > 0} />
            <Now icon="trash" area="system" label="Deletions running" value={s.deletionsPending} note="Retried every hour" />
          </section>

          <FunnelRiver />
        </>
      )}
    </div>
  );
}
