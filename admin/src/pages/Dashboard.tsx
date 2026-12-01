import { Link } from 'react-router';
import { useStats } from '../App';
import { BarChart } from '../components/BarChart';
import { Icon } from '../components/icons';
import { Button, ErrorBox, PageHead, ago, Sk, SkCharts, SkPage, SkTiles } from '../components/ui';
import { useStaff } from '../session';

/** One thing that needs a decision, with the way straight to it. */
function Todo({ icon, label, value, note, to, kind, late }: {
  icon: string; label: string; value: number; note: string; to: string; kind: 'attention' | 'alarm'; late?: boolean;
}) {
  const state = value === 0 ? 'clear' : kind;
  return (
    <Link to={to} className={`card todo-card ${state}`}>
      <div className="todo-top">
        <span className="todo-icon"><Icon name={value === 0 ? 'check' : icon} /></span>
        <span className="todo-go">{value === 0 ? 'All clear' : 'Open →'}</span>
      </div>
      <span className="todo-value">{value}</span>
      <span className="todo-label">{label}</span>
      <span className={`todo-note ${late ? 'late' : ''}`}>{note}</span>
    </Link>
  );
}

function Tile({ label, value, note, to, alarm }: { label: string; value: number | string; note?: string; to?: string; alarm?: boolean }) {
  const body = (
    <>
      <span className="label">{label}</span>
      <span className="value">{value}</span>
      {note && <span className="note">{note}</span>}
    </>
  );
  const cls = `card tile ${alarm ? 'alarm' : ''}`;
  return to ? <Link to={to} className={cls}>{body}</Link> : <div className={cls}>{body}</div>;
}

const today = new Intl.DateTimeFormat('en-IN', { weekday: 'long', day: 'numeric', month: 'long' });

export function Dashboard() {
  const staff = useStaff();
  const { data: s, error, loading, reload } = useStats();
  const first = staff.email?.split('@')[0] ?? '';

  if (error && !s) return <ErrorBox error={error} onRetry={() => void reload()} />;
  if (!s) {
    return (
      <SkPage>
        <div><Sk w={130} h={10} style={{ marginBottom: 10 }} /><SkTiles count={4} icon min={230} /></div>
        <div><Sk w={100} h={10} style={{ marginBottom: 10 }} /><SkCharts /></div>
        <div><Sk w={80} h={10} style={{ marginBottom: 10 }} /><SkTiles count={8} /></div>
      </SkPage>
    );
  }

  const waiting = s.queue + s.documents + s.reports + s.held;
  const oldest = s.oldestWaitingAt ?? null;
  const late = oldest !== null && Date.now() - oldest > 24 * 3600000;
  return (
    <div className="stack">
      <PageHead
        title={`Salaam, ${first}`}
        intro={<>{today.format(new Date())} · {waiting === 0 ? 'nothing is waiting for a decision.' : `${waiting} item${waiting === 1 ? '' : 's'} waiting for a decision.`}</>}
        actions={<Button small busy={loading} onClick={() => void reload()}>Refresh</Button>}
      />

      <section aria-labelledby="attention">
        <h2 id="attention" className="section-title">Needs a decision</h2>
        <div className="todo">
          <Todo icon="review" label="Profiles to review" value={s.queue} to="/review" kind="attention" late={late}
            note={oldest !== null && s.queue > 0 ? `Oldest waiting ${ago(oldest).replace(' ago', '')}` : s.edits ? `${s.edits} of them are edits` : 'New and edited profiles'} />
          <Todo icon="documents" label="Documents to check" value={s.documents} to="/documents" kind="attention" note="ID, degree and employment" />
          <Todo icon="reports" label="Open reports" value={s.reports} to="/reports" kind="alarm" note="From members and the system" />
          <Todo icon="hold" label="Profiles on hold" value={s.held} to="/reports" kind="alarm" note="Hidden until a reviewer decides" />
        </div>
      </section>

      {s.trend && (
        <section aria-labelledby="trend">
          <h2 id="trend" className="section-title">Last 14 days</h2>
          <div className="grid-3">
            <BarChart title="Sign-ups" values={s.trend.signups} unit="sign-ups" />
            <BarChart title="Profiles approved" values={s.trend.approvals} unit="approved" />
            <BarChart title="Reports received" values={s.trend.reports} unit="reports" />
          </div>
        </section>
      )}

      <section aria-labelledby="members">
        <h2 id="members" className="section-title">Members</h2>
        <div className="tiles">
          <Tile label="Signed up" value={s.users} note={`${s.newThisWeek} this week`} to="/members" />
          <Tile label="Live in discovery" value={s.live} />
          <Tile label="Approved" value={s.stages.approved} />
          <Tile label="Waiting for review" value={s.stages.submitted} />
          <Tile label="Asked to change" value={s.stages.changesRequested} />
          <Tile label="Rejected" value={s.stages.rejected} />
          <Tile label="Suspended" value={s.suspended} note={s.disabled ? `${s.disabled} sign-ins disabled` : undefined} alarm={s.suspended > 0} />
          <Tile label="Deletions pending" value={s.deletionsPending} note="Retried every hour" />
        </div>
      </section>

      <section aria-labelledby="activity">
        <h2 id="activity" className="section-title">Activity</h2>
        <div className="tiles">
          <Tile label="Active matches" value={s.activeMatches} />
          <Tile label="Proposals waiting" value={s.pendingProposals} />
          <Tile label="Purchases, last 30 days" value={s.purchasesLast30Days} to={staff.role === 'admin' ? '/payments' : undefined} />
        </div>
      </section>
    </div>
  );
}
