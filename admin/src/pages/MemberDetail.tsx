import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router';
import { api, type MemberFile } from '../api';
import { describeEvent, eventGroup, type HistoryEvent } from '../history';
import { useStats } from '../App';
import { ProfileFacts } from '../components/Fields';
import {
  Badge, Button, DOC_LABEL, DOC_STATUS_TONE, ErrorBox, PageHead, StageBadge, ago, fmtDate, fmtTime, useAction, useAskChoice, useAskReason, useLoad, Sk,
  SkPage, SkPanel,
} from '../components/ui';
import { useStaff } from '../session';
import { LEVEL_TONE, RiskMeter } from './Risk';

const PROVIDER: Record<string, string> = { 'google.com': 'Google', phone: 'Phone', password: 'Email' };

export function MemberDetail() {
  const { uid = '' } = useParams();
  const file = useLoad(() => api.member(uid), [uid]);
  const stats = useStats();

  if (file.error && !file.data) return <ErrorBox error={file.error} onRetry={() => void file.reload()} />;
  if (!file.data) {
    return (
      <SkPage>
        <div className="grid-2" style={{ alignItems: 'start' }}><SkPanel rows={7} /><SkPanel rows={7} /></div>
        <div className="grid-2" style={{ alignItems: 'start' }}><SkPanel rows={4} /><SkPanel rows={4} /></div>
      </SkPage>
    );
  }
  const m = file.data;
  const name = String(m.profile?.name ?? m.draft?.fullName ?? m.auth?.email ?? 'Unnamed member');
  const refresh = async () => {
    await file.reload();
    void stats.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title={name}
        intro={<span className="mono">{m.uid}</span>}
        actions={(
          <>
            <StageBadge stage={m.account.stage} />
            {m.profile?.live === true && <Badge tone="ok">Live</Badge>}
            {m.account.held && <Badge tone="danger">On hold</Badge>}
            {m.account.suspended && <Badge tone="danger">Suspended</Badge>}
            {m.account.paused && <Badge>Paused by member</Badge>}
            {m.profile?.verified === true && <Badge tone="ok">Verified</Badge>}
            {m.auth && m.auth.role !== 'none' && <Badge tone="gold">{m.auth.role === 'admin' ? 'Admin' : 'Reviewer'}</Badge>}
            <Button small busy={file.loading} onClick={() => void file.reload()}>Refresh</Button>
          </>
        )}
      />
      <div className="grid-2" style={{ alignItems: 'start' }}>
        <div className="stack">
          <RiskCard m={m} />
          <Actions m={m} onDone={refresh} />
          <SignInCard m={m} />
          <AccountCard m={m} />
        </div>
        <div className="stack">
          <Photos uid={m.uid} />
          <Documents m={m} />
          <ReportsCard m={m} />
        </div>
      </div>
      <div className="card card-pad">
        <h2 style={{ marginBottom: 12 }}>{m.profile ? 'Published profile' : 'Draft (not published)'}</h2>
        {m.profile || m.draft ? <ProfileFacts data={(m.profile ?? m.draft)!} /> : <p className="muted">No profile yet.</p>}
        {m.profile && m.draft && m.account.editsPending && <p className="faint">An edit is waiting in the review queue.</p>}
      </div>
      <div className="grid-2" style={{ alignItems: 'start' }}>
        <Purchases m={m} />
        <AuditCard m={m} />
      </div>
      <HistoryCard uid={m.uid} />
    </div>
  );
}

const GROUPS = [
  ['all', 'Everything'], ['browsing', 'Browsing'], ['proposals', 'Proposals'], ['chats', 'Chats and numbers'], ['account', 'Account'],
] as const;

/** What this member did and what happened to them, newest first. Never message words or numbers. */
function HistoryCard({ uid }: { uid: string }) {
  const [events, setEvents] = useState<HistoryEvent[] | null>(null);
  const [before, setBefore] = useState<number | null>(null);
  const [group, setGroup] = useState<(typeof GROUPS)[number][0]>('all');
  const { busy, run } = useAction();
  const load = (more: boolean) => run('h', async () => {
    const page = await api.history(uid, more ? before : null);
    setEvents((old) => (more && old ? [...old, ...page.events] : page.events));
    setBefore(page.before);
  });
  const shown = (events ?? []).filter((e) => group === 'all' || eventGroup(e.type) === group);
  return (
    <div className="card">
      <div className="card-head actions" style={{ justifyContent: 'space-between' }}>
        <h2>History</h2>
        {events
          ? (
            <select aria-label="Show" value={group} onChange={(e) => setGroup(e.target.value as typeof group)}>
              {GROUPS.map(([k, label]) => <option key={k} value={k}>{label}</option>)}
            </select>
          )
          : <Button small busy={busy === 'h'} onClick={() => void load(false)}>Show history</Button>}
      </div>
      {events && (shown.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>Nothing here yet.</p> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>When</th><th>What</th></tr></thead>
            <tbody>
              {shown.map((e) => (
                <tr key={e.id}>
                  <td className="nowrap">{e.at ? fmtTime(e.at) : ''}</td>
                  <td>
                    {describeEvent(e)}
                    {e.other && <div className="faint"><Link to={`/members/${e.other}`}>Open this member</Link></div>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ))}
      {events && (
        <p className="faint card-pad" style={{ margin: 0 }}>
          Message words and phone numbers are never kept here.
          {before !== null && <> <Button small busy={busy === 'h'} onClick={() => void load(true)}>Load older</Button></>}
        </p>
      )}
    </div>
  );
}

function RiskCard({ m }: { m: MemberFile }) {
  const s = m.risk.signals;
  return (
    <div className="card card-pad">
      <div className="actions" style={{ justifyContent: 'space-between' }}>
        <h2>Risk</h2>
        <Badge tone={LEVEL_TONE[m.risk.level]}>{m.risk.level}</Badge>
      </div>
      <div className="actions" style={{ margin: '8px 0 12px' }}>
        <span className="score">{m.risk.score}</span><RiskMeter score={m.risk.score} level={m.risk.level} number={false} />
      </div>
      {m.risk.reasons.length > 0
        ? <div className="chips">{m.risk.reasons.map((r) => <Badge key={r}>{r}</Badge>)}</div>
        : <p className="muted" style={{ margin: 0 }}>Nothing stands out.</p>}
      <dl className="facts" style={{ marginTop: 14 }}>
        <dt>Reports</dt><dd>{s.openReports} open, {s.upheldReports} upheld</dd>
        <dt>Blocked by</dt><dd>{s.blockedBy} member{s.blockedBy === 1 ? '' : 's'}</dd>
        <dt>Today</dt><dd>{s.messagesToday} messages, {s.proposalsToday} proposals</dd>
        <dt>Activity</dt><dd>{m.activity.proposalsSent} proposals sent, {m.activity.proposalsReceived} received, {m.activity.activeMatches} active matches, {m.activity.reportsMade} reports made</dd>
        <dt>Answering</dt><dd>{m.activity.proposalsWaitingForThem ?? 0} waiting for them, {m.activity.proposalsAnswered ?? 0} answered, {m.activity.proposalsLeftToExpire ?? 0} left to expire</dd>
      </dl>
    </div>
  );
}

function Actions({ m, onDone }: { m: MemberFile; onDone: () => Promise<void> }) {
  const staff = useStaff();
  const ask = useAskReason();
  const askChoice = useAskChoice();
  const { busy, run } = useAction();
  const navigate = useNavigate();
  const [credits, setCredits] = useState(0);
  const [days, setDays] = useState(0);
  const isAdmin = staff.role === 'admin';
  const self = staff.user.uid === m.uid;
  const isStaff = m.auth?.role !== undefined && m.auth.role !== 'none';

  if (self) return <div className="card card-pad"><h2>Actions</h2><p className="muted">This is your own account. Another staff member must act on it.</p></div>;

  const hold = async () => {
    const reason = await ask({ title: 'Hold this profile', body: 'It leaves discovery at once. The member is told it is being reviewed, never why.', confirm: 'Hold', tone: 'warn' });
    if (reason !== null && await run('hold', () => api.hold(m.uid, reason), 'Profile held.')) await onDone();
  };
  const suspend = async (on: boolean) => {
    const answer = await askChoice(on
      ? { title: 'Suspend this member', body: 'They are signed out everywhere and cannot sign in. Their profile is hidden. Nothing is deleted, and you can undo this.', confirm: 'Suspend', tone: 'danger', templates: ['Asked members for money', 'Fake identity', 'Harassment after warnings', 'Already married'], checkbox: 'Also stop their phone number and email from being used to join again' }
      : { title: 'Lift the suspension', body: 'They can sign in again. If they were approved, their profile goes back into discovery. A ban on their number or email stays until you lift it on the Bans page.', confirm: 'Lift suspension', tone: 'primary' });
    if (answer !== null && await run('suspend', () => api.setSuspended(m.uid, on, answer.reason, on && answer.checked), on ? 'Member suspended.' : 'Suspension lifted.')) await onDone();
  };
  const grant = async () => {
    const reason = await ask({ title: 'Give credits or premium', body: `${credits ? `${credits > 0 ? '+' : ''}${credits} contact credits. ` : ''}${days ? `${days} premium days.` : ''}`, confirm: 'Give', templates: ['Refund for a failed purchase', 'Goodwill after a problem', 'Correction'] });
    if (reason !== null && await run('grant', () => api.grant(m.uid, credits, days, reason), 'Done.')) {
      setCredits(0);
      setDays(0);
      await onDone();
    }
  };
  const remove = async () => {
    const answer = await askChoice({
      title: 'Delete this account for good',
      body: 'Profile, photos, documents, proposals, matches and conversations are deleted. Purchase records stay, without their name. This cannot be undone.',
      confirm: 'Delete forever', tone: 'danger', typeToConfirm: m.uid, checkbox: 'Also stop their phone number and email from being used to join again',
    });
    if (answer !== null && await run('delete', () => api.deleteMember(m.uid, m.uid, answer.reason, answer.checked), 'Account deleted.')) navigate('/members');
  };

  return (
    <div className="card card-pad stack" style={{ gap: 12 }}>
      <h2>Actions</h2>
      <div className="actions">
        {m.account.held
          ? <Button busy={busy === 'release'} onClick={async () => { if (await run('release', () => api.releaseHold(m.uid), 'Hold released.')) await onDone(); }}>Release hold</Button>
          : m.profile && <Button variant="warn" busy={busy === 'hold'} onClick={() => void hold()}>Hold profile</Button>}
        {isAdmin && !isStaff && m.auth && (m.account.suspended
          ? <Button busy={busy === 'suspend'} onClick={() => void suspend(false)}>Lift suspension</Button>
          : <Button variant="danger" busy={busy === 'suspend'} onClick={() => void suspend(true)}>Suspend</Button>)}
        <Link className="btn" to={`/review`}>Review queue</Link>
      </div>
      {isStaff && <p className="faint" style={{ margin: 0 }}>This person is on the team. Remove their role on the Team page before suspending or deleting them.</p>}
      {isAdmin && (
        <>
          <div className="section-title" style={{ margin: '6px 0 0' }}>Support</div>
          <div className="actions" style={{ alignItems: 'flex-end' }}>
            <label className="field" style={{ width: 120 }}><span>Credits (±)</span>
              <input className="input" type="number" min={-100} max={100} value={credits} onChange={(e) => setCredits(Math.trunc(Number(e.target.value) || 0))} />
            </label>
            <label className="field" style={{ width: 120 }}><span>Premium days</span>
              <input className="input" type="number" min={0} max={366} value={days} onChange={(e) => setDays(Math.max(0, Math.trunc(Number(e.target.value) || 0)))} />
            </label>
            <Button busy={busy === 'grant'} disabled={!credits && !days} onClick={() => void grant()}>Give</Button>
          </div>
          {m.deletion?.status === 'pending' && (
            <Button busy={busy === 'resume'} onClick={async () => { if (await run('resume', () => api.resumeDeletion(m.uid), 'Deletion resumed.')) await onDone(); }}>Resume stuck deletion</Button>
          )}
          {!isStaff && m.deletion?.status !== 'done' && (
            <div><Button variant="danger" small busy={busy === 'delete'} onClick={() => void remove()}>Delete account…</Button></div>
          )}
        </>
      )}
    </div>
  );
}

function SignInCard({ m }: { m: MemberFile }) {
  const a = m.auth;
  return (
    <div className="card card-pad">
      <h2 style={{ marginBottom: 12 }}>Sign-in</h2>
      {!a ? <p className="muted">No sign-in record. The account may be mid-deletion.</p> : (
        <dl className="facts">
          <dt>Email</dt><dd>{a.email ?? '—'}</dd>
          <dt>Phone</dt><dd>{a.phone ?? '—'}</dd>
          <dt>Signs in with</dt><dd>{a.providers.map((p) => PROVIDER[p] ?? p).join(', ') || '—'}</dd>
          <dt>Joined</dt><dd>{fmtDate(a.createdAt)}</dd>
          <dt>Last sign-in</dt><dd>{ago(a.lastSignInAt)}</dd>
          <dt>Sign-in allowed</dt><dd>{a.disabled ? <Badge tone="danger">Disabled</Badge> : 'Yes'}</dd>
        </dl>
      )}
    </div>
  );
}

function AccountCard({ m }: { m: MemberFile }) {
  const a = m.account;
  const premium = a.premiumUntil && a.premiumUntil > Date.now();
  return (
    <div className="card card-pad">
      <h2 style={{ marginBottom: 12 }}>Account</h2>
      <dl className="facts">
        <dt>Submitted</dt><dd>{fmtDate(a.submittedAt)}</dd>
        <dt>Approved</dt><dd>{fmtDate(a.approvedAt)}</dd>
        {a.rejectionReason && (<><dt>Last message from review</dt><dd>{a.rejectionReason}</dd></>)}
        {a.suspendedReason && (<><dt>Suspended because</dt><dd>{a.suspendedReason}</dd></>)}
        <dt>Premium</dt><dd>{premium ? `Until ${fmtDate(a.premiumUntil)}${a.plan ? ` (${a.plan})` : ''}` : 'No'}</dd>
        <dt>Bought credits left</dt><dd>{a.purchasedCredits}</dd>
        <dt>Free credits used this month</dt><dd>{a.creditsSpentThisMonth}</dd>
        <dt>Invited</dt><dd>{a.invitedCount} member{a.invitedCount === 1 ? '' : 's'}</dd>
        {m.deletion && (<><dt>Deletion</dt><dd>{m.deletion.status} ({m.deletion.done.length} steps done)</dd></>)}
      </dl>
    </div>
  );
}

function Photos({ uid }: { uid: string }) {
  const [urls, setUrls] = useState<{ published: string[]; draft: string[] } | null>(null);
  const { busy, run } = useAction();
  return (
    <div className="card card-pad">
      <div className="actions" style={{ justifyContent: 'space-between', marginBottom: urls ? 12 : 0 }}>
        <h2>Photos</h2>
        {!urls && <Button small busy={busy === 'p'} onClick={() => void run('p', async () => setUrls(await api.photos(uid)))}>Show photos</Button>}
      </div>
      {!urls && busy === 'p' && (
        <div className="photos" style={{ marginTop: 12 }} role="status">
          <span className="sr-only">Loading</span>
          {[0, 1, 2].map((i) => <Sk key={i} h="auto" r={10} style={{ aspectRatio: '3 / 4' }} />)}
        </div>
      )}
      {urls && (
        <>
          {urls.published.length > 0 && <h3 className="section-title">Published</h3>}
          <div className="photos">{urls.published.map((u) => <a key={u} className="photo" href={u} target="_blank" rel="noreferrer"><img src={u} alt="" /></a>)}</div>
          {urls.draft.length > 0 && <h3 className="section-title">In their draft</h3>}
          <div className="photos">{urls.draft.map((u) => <a key={u} className="photo" href={u} target="_blank" rel="noreferrer"><img src={u} alt="" /></a>)}</div>
          {urls.published.length + urls.draft.length === 0 && <p className="muted">No photos.</p>}
        </>
      )}
    </div>
  );
}

function Documents({ m }: { m: MemberFile }) {
  const { busy, run } = useAction();
  return (
    <div className="card card-pad">
      <h2 style={{ marginBottom: 12 }}>Documents</h2>
      {m.documents.length === 0 ? <p className="muted">None uploaded.</p> : (
        <div className="stack" style={{ gap: 10 }}>
          {m.documents.map((d) => (
            <div key={d.type} className="actions" style={{ justifyContent: 'space-between' }}>
              <span>{DOC_LABEL[d.type] ?? d.type} <Badge tone={DOC_STATUS_TONE[d.status] ?? 'plain'}>{d.status.replace('_', ' ')}</Badge>
                {d.rejectionReason && <div className="faint">{d.rejectionReason}</div>}</span>
              {d.count > 0 && (
                <Button small busy={busy === d.type} onClick={() => void run(d.type, async () => {
                  const { urls } = await api.documentUrls(m.uid, d.type);
                  urls.forEach((u) => window.open(u, '_blank', 'noopener,noreferrer'));
                })}>View</Button>
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

function ReportsCard({ m }: { m: MemberFile }) {
  return (
    <div className="card card-pad">
      <h2 style={{ marginBottom: 12 }}>Reports about them</h2>
      {m.reports.length === 0 ? <p className="muted">None.</p> : (
        <div className="stack" style={{ gap: 10 }}>
          {m.reports.map((r) => (
            <div key={r.id}>
              <div className="chips">
                <Badge tone={r.status === 'open' ? 'warn' : r.status === 'upheld' ? 'danger' : 'plain'}>{r.status}</Badge>
                <b>{r.reason}</b>
                {r.system && <Badge tone="info">System</Badge>}
                <span className="faint">{fmtDate(r.createdAt)} · {r.context === 'conversation' ? 'from a chat' : 'from the profile'}</span>
              </div>
              {r.details && <p style={{ margin: '4px 0 0', whiteSpace: 'pre-wrap' }}>“{r.details}”</p>}
            </div>
          ))}
          <Link to="/reports" className="faint">Decide open reports on the Reports page</Link>
        </div>
      )}
    </div>
  );
}

function Purchases({ m }: { m: MemberFile }) {
  return (
    <div className="card">
      <div className="card-head"><h2>Purchases</h2></div>
      {m.purchases.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>None.</p> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Product</th><th>State</th><th>Date</th></tr></thead>
            <tbody>
              {m.purchases.map((p) => (
                <tr key={p.id}><td>{p.productId}<div className="faint">{p.kind} · {p.platform}</div></td><td><Badge tone={p.state === 'active' ? 'ok' : 'plain'}>{p.state}</Badge></td><td className="nowrap">{fmtDate(p.createdAt)}</td></tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function AuditCard({ m }: { m: MemberFile }) {
  return (
    <div className="card">
      <div className="card-head"><h2>Staff actions on this member</h2></div>
      {m.audit.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>None yet.</p> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>When</th><th>What</th></tr></thead>
            <tbody>
              {m.audit.map((e) => (
                <tr key={e.id}><td className="nowrap">{fmtTime(e.at)}</td><td>{e.action.replace(/_/g, ' ')}{e.detail && <div className="faint">{e.detail}</div>}</td></tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
