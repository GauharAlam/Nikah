import { Link } from 'react-router';
import { useStats } from '../App';
import { Button, ErrorBox, Loading, PageHead } from '../components/ui';
import { useStaff } from '../session';

function Tile({ label, value, note, to, kind }: {
  label: string; value: number | string; note?: string; to?: string; kind?: 'attention' | 'alarm';
}) {
  const body = (
    <>
      <span className="label">{label}</span>
      <span className="value">{value}</span>
      {note && <span className="note">{note}</span>}
    </>
  );
  const cls = `card tile ${kind ?? ''}`;
  return to ? <Link to={to} className={cls}>{body}</Link> : <div className={cls}>{body}</div>;
}

export function Dashboard() {
  const staff = useStaff();
  const { data: s, error, loading, reload } = useStats();
  const first = staff.email?.split('@')[0] ?? '';

  if (error && !s) return <ErrorBox error={error} onRetry={() => void reload()} />;
  if (!s) return <Loading />;

  const waiting = s.queue + s.documents + s.reports + s.held;
  return (
    <div className="stack">
      <PageHead
        title={`Salaam, ${first}`}
        intro={waiting === 0 ? 'Nothing is waiting for a decision.' : `${waiting} item${waiting === 1 ? '' : 's'} waiting for a decision.`}
        actions={<Button small busy={loading} onClick={() => void reload()}>Refresh</Button>}
      />

      <section aria-labelledby="attention">
        <h2 id="attention" className="section-title">Needs a decision</h2>
        <div className="tiles">
          <Tile label="Profiles to review" value={s.queue} note={s.edits ? `${s.edits} of them are edits` : 'New and edited profiles'} to="/review" kind={s.queue ? 'attention' : undefined} />
          <Tile label="Documents to check" value={s.documents} note="ID, degree and employment" to="/documents" kind={s.documents ? 'attention' : undefined} />
          <Tile label="Open reports" value={s.reports} note="From members and the system" to="/reports" kind={s.reports ? 'alarm' : undefined} />
          <Tile label="Profiles on hold" value={s.held} note="Hidden until a reviewer decides" to="/reports" kind={s.held ? 'alarm' : undefined} />
        </div>
      </section>

      <section aria-labelledby="members">
        <h2 id="members" className="section-title">Members</h2>
        <div className="tiles">
          <Tile label="Signed up" value={s.users} note={`${s.newThisWeek} this week`} to="/members" />
          <Tile label="Live in discovery" value={s.live} />
          <Tile label="Approved" value={s.stages.approved} />
          <Tile label="Waiting for review" value={s.stages.submitted} />
          <Tile label="Asked to change" value={s.stages.changesRequested} />
          <Tile label="Rejected" value={s.stages.rejected} />
          <Tile label="Suspended" value={s.suspended} note={s.disabled ? `${s.disabled} sign-ins disabled` : undefined} kind={s.suspended ? 'alarm' : undefined} />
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
