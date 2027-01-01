import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router';
import { api, type MemberFile, type PhotoItem } from '../api';
import { describeEvent, eventGroup, type HistoryEvent } from '../history';
import { useStats } from '../App';
import { CaptureFacts, EarlierUploads, openUpload } from '../components/EarlierUploads';
import { ProfileFacts } from '../components/Fields';
import { Icon } from '../components/icons';
import {
  Badge, Button, DOC_LABEL, DOC_STATUS_TONE, ErrorBox, PageHead, StageBadge, ago, fmtDate, fmtTime, useAction, useAskChoice, useAskReason, useLoad, Sk,
  SkPage, SkPanel,
} from '../components/ui';
import { initial } from '../people';
import { useStaff } from '../session';
import { LegalCard } from './Legal';
import { LEVEL_TONE, RiskMeter } from './Risk';

const PROVIDER: Record<string, string> = { 'google.com': 'Google', phone: 'Phone', password: 'Email' };

export function MemberDetail() {
  const { uid = '' } = useParams();
  const file = useLoad(() => api.member(uid), [uid]);
  const stats = useStats();
  const staff = useStaff();

  if (file.error && !file.data) return <ErrorBox error={file.error} onRetry={() => void file.reload()} />;
  if (!file.data) {
    return (
      <SkPage>
        <div className="with-rail"><div className="stack"><SkPanel rows={9} /><SkPanel rows={3} /></div><div className="stack rail"><SkPanel rows={5} /><SkPanel rows={4} /></div></div>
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
      <Link to="/members" className="back"><Icon name="back" />All members</Link>
      <PageHead
        title={name}
        lead={<span className="avatar big" aria-hidden="true">{initial(name)}</span>}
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
      <div className="with-rail">
        <div className="stack">
          <div className="card card-pad">
            <h2 style={{ marginBottom: 18 }}>{m.profile ? 'Published profile' : 'Draft (not published)'}</h2>
            {m.profile || m.draft ? <ProfileFacts data={(m.profile ?? m.draft)!} /> : <p className="muted">No profile yet.</p>}
            {m.profile && m.draft && m.account.editsPending && <p className="faint">An edit is waiting in the review queue.</p>}
            {(m.profile || m.draft) && staff.user.uid !== m.uid && <ClearText m={m} onDone={refresh} />}
          </div>
          <Photos uid={m.uid} self={staff.user.uid === m.uid} />
          <ChatsCard m={m} self={staff.user.uid === m.uid} onDone={refresh} />
          <Purchases m={m} />
          <AuditCard m={m} />
          <HistoryCard uid={m.uid} />
          {staff.owner && <LegalCard uid={m.uid} />}
        </div>
        <div className="stack rail">
          <RiskCard m={m} />
          <Actions m={m} onDone={refresh} />
          <ReportsCard m={m} />
          <Documents m={m} onDone={file.reload} />
          <SignInCard m={m} />
          <AccountCard m={m} />
        </div>
      </div>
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

const PHOTO_REASONS = ['Not a clear photo of the member', 'Shows contact details', 'Not modest', 'Someone else in the photo'];

function Photos({ uid, self }: { uid: string; self: boolean }) {
  const [urls, setUrls] = useState<{ published: PhotoItem[]; draft: PhotoItem[] } | null>(null);
  const { busy, run } = useAction();
  const ask = useAskReason();
  const load = async () => {
    const r = await api.photos(uid);
    setUrls(r.items ?? { published: r.published.map((url) => ({ path: '', url })), draft: r.draft.map((url) => ({ path: '', url })) });
  };
  const remove = async (p: PhotoItem) => {
    const reason = await ask({
      title: 'Remove this photo', body: 'It comes off their profile and draft at once. The member is told why and can add another.',
      confirm: 'Remove photo', tone: 'danger', templates: PHOTO_REASONS,
    });
    if (reason !== null && await run(p.path, () => api.removePhoto(uid, p.path, reason), 'Photo removed.')) await load();
  };
  const grid = (items: PhotoItem[]) => (
    <div className="photos">
      {items.map((p) => (
        <div key={p.url} style={{ position: 'relative' }}>
          <a className="photo" href={p.url} target="_blank" rel="noreferrer"><img src={p.url} alt="" /></a>
          {p.path && !self && (
            <Button small variant="danger" busy={busy === p.path} onClick={() => void remove(p)}
              style={{ position: 'absolute', bottom: 6, left: 6 }}>Remove</Button>
          )}
        </div>
      ))}
    </div>
  );
  return (
    <div className="card card-pad">
      <div className="actions" style={{ justifyContent: 'space-between', marginBottom: urls ? 12 : 0 }}>
        <h2>Photos</h2>
        {!urls && <Button small busy={busy === 'p'} onClick={() => void run('p', load)}>Show photos</Button>}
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
          {grid(urls.published)}
          {urls.draft.length > 0 && <h3 className="section-title">In their draft</h3>}
          {grid(urls.draft)}
          {urls.published.length + urls.draft.length === 0 && <p className="muted">No photos.</p>}
        </>
      )}
    </div>
  );
}

/** Their open conversations, by name and date only. Staff can close one for safety; nobody reads it. */
function ChatsCard({ m, self, onDone }: { m: MemberFile; self: boolean; onDone: () => Promise<void> }) {
  const ask = useAskReason();
  const { busy, run } = useAction();
  const chats = m.chats ?? [];
  const close = async (other: string, name: string) => {
    const reason = await ask({
      title: `Close the chat with ${name}`,
      body: 'It ends for both at once. Both are told the team closed it to keep MyQalb safe, never who asked. Nobody reads it.',
      confirm: 'Close chat', tone: 'danger', templates: ['Asked for money', 'Harassment', 'Shared someone else\'s details', 'Reported by the other member'],
    });
    if (reason !== null && await run(other, () => api.closeChat(m.uid, other, reason), 'Chat closed.')) await onDone();
  };
  return (
    <div className="card">
      <div className="card-head"><h2>Open conversations</h2></div>
      {chats.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>None.</p> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>With</th><th>Since</th><th>Last message</th><th /></tr></thead>
            <tbody>
              {chats.map((c) => (
                <tr key={c.other}>
                  <td><Link to={`/members/${c.other}`}>{c.otherName ?? c.other.slice(0, 8)}</Link>{c.status === 'waiting' && <div className="faint">Waiting for room</div>}</td>
                  <td className="nowrap">{c.openedAt ? fmtDate(c.openedAt) : ''}</td>
                  <td className="nowrap">{c.lastMessageAt ? ago(c.lastMessageAt) : 'None yet'}</td>
                  <td>{!self && <Button small variant="danger" busy={busy === c.other} onClick={() => void close(c.other, c.otherName ?? 'this member')}>Close</Button>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <p className="faint card-pad" style={{ margin: 0 }}>Message words are never shown here.</p>
    </div>
  );
}

const CLEARABLE: [string, string][] = [
  ['aboutMe', 'About me'], ['careerDescription', 'About their work'], ['employer', 'Employer'],
  ['familyBackground', 'Family background'], ['familyLocation', 'Family location'],
];

/** Clears one piece of text, such as a phone number in About me, without rejecting the profile. */
function ClearText({ m, onDone }: { m: MemberFile; onDone: () => Promise<void> }) {
  const ask = useAskReason();
  const { busy, run } = useAction();
  const [field, setField] = useState(CLEARABLE[0][0]);
  const label = CLEARABLE.find(([k]) => k === field)?.[1] ?? field;
  const clear = async () => {
    const reason = await ask({
      title: `Clear "${label}"`, body: 'It is emptied on their profile and draft at once. The member is told why and can write it again.',
      confirm: 'Clear it', tone: 'warn', templates: ['Has a phone number or email', 'Has a link or social media handle', 'Not appropriate'],
    });
    if (reason !== null && await run('clear', () => api.clearField(m.uid, field, reason), 'Cleared.')) await onDone();
  };
  return (
    <div className="actions" style={{ marginTop: 18 }}>
      <select className="input" aria-label="Text to clear" value={field} onChange={(e) => setField(e.target.value)} style={{ width: 'auto' }}>
        {CLEARABLE.map(([k, l]) => <option key={k} value={k}>{l}</option>)}
      </select>
      <Button small variant="warn" busy={busy === 'clear'} onClick={() => void clear()}>Clear this text</Button>
    </div>
  );
}

function Documents({ m, onDone }: { m: MemberFile; onDone: () => Promise<unknown> }) {
  const { busy, run } = useAction();
  const isAdmin = useStaff().role === 'admin';
  return (
    <div className="card card-pad">
      <h2 style={{ marginBottom: 12 }}>Documents</h2>
      {m.documents.length === 0 ? <p className="muted">None uploaded.</p> : (
        <div className="stack" style={{ gap: 10 }}>
          {m.documents.map((d) => (
            <div key={d.type} className="stack" style={{ gap: 10 }}>
            <div className="actions" style={{ justifyContent: 'space-between' }}>
              <span>{DOC_LABEL[d.type] ?? d.type} <Badge tone={DOC_STATUS_TONE[d.status] ?? 'plain'}>{d.status.replace('_', ' ')}</Badge>
                {d.rejectionReason && <div className="faint">{d.rejectionReason}</div>}
                <CaptureFacts capture={d.capture} /></span>
              {d.count > 0 && (
                <span className="actions">
                  <Button small busy={busy === d.type} onClick={() => void run(d.type, () => openUpload(m.uid, d.type, d.upload))}>View</Button>
                  {/* Turned down before, and the member has sent nothing new: an admin can still accept it. */}
                  {isAdmin && d.upload && ['rejected', 'resubmission_required'].includes(d.status) && (
                    <Button small variant="primary" busy={busy === `approve-${d.type}`} disabled={!!busy}
                      onClick={() => void run(`approve-${d.type}`, () => api.reviewDocument(m.uid, d.type, 'approve', undefined, d.upload),
                        'Document approved.').then((ok) => (ok ? onDone() : undefined))}>Approve anyway</Button>
                  )}
                </span>
              )}
            </div>
            <EarlierUploads uid={m.uid} type={d.type} previous={d.previous} approved={d.status === 'approved'} onDone={onDone} />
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
              {r.details && <p className="quote" style={{ marginTop: 8 }}>{r.details}</p>}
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
