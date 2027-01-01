import { Link } from 'react-router';
import { api, type ReportItem } from '../api';
import { useStats } from '../App';
import { Icon } from '../components/icons';
import {
  Badge, Button, Empty, ErrorBox, Loading, PageHead, Person, useAction, useAskReason, useLoad, type Tone, SkCards,
} from '../components/ui';

/** From docs/SAFETY_ESCALATION.md. */
const LEVEL: Record<string, { label: string; tone: Tone }> = {
  'Asked for money': { label: 'High', tone: 'danger' },
  'Pushed investment or crypto': { label: 'High', tone: 'danger' },
  'Already married': { label: 'High', tone: 'danger' },
  'Fake profile': { label: 'Normal', tone: 'warn' },
  'Inappropriate photos or messages': { label: 'Normal', tone: 'warn' },
  Harassment: { label: 'Normal', tone: 'warn' },
  'Asked to leave the app quickly': { label: 'Normal', tone: 'warn' },
  'High message volume': { label: 'Check', tone: 'info' },
};

export function Reports() {
  const list = useLoad(api.reports, []);
  const stats = useStats();
  const ask = useAskReason();
  const { busy, run } = useAction();

  const refresh = async () => {
    await list.reload();
    void stats.reload();
  };

  const resolve = async (r: ReportItem, decision: 'dismiss' | 'uphold') => {
    const note = await ask({
      title: decision === 'uphold' ? 'Uphold this report' : 'Dismiss this report',
      body: decision === 'uphold'
        ? 'The report is confirmed. If the member should leave, also hold or suspend them.'
        : 'Nothing broke the rules. The member is not told about the report.',
      label: 'Note for the team',
      optional: true,
      confirm: decision === 'uphold' ? 'Uphold' : 'Dismiss',
      tone: decision === 'uphold' ? 'danger' : 'primary',
    });
    if (note === null) return;
    if (await run(`${decision}-${r.id}`, () => api.resolveReport(r.id, decision, note), decision === 'uphold' ? 'Report upheld.' : 'Report dismissed.')) await refresh();
  };

  const hold = async (r: ReportItem) => {
    const reason = await ask({
      title: `Hold ${r.name || 'this profile'}`,
      body: 'The profile leaves discovery at once. The member is told their profile is being reviewed, never why.',
      confirm: 'Hold profile', tone: 'warn',
    });
    if (reason === null) return;
    if (await run(`hold-${r.id}`, () => api.hold(r.target, reason), 'Profile held.')) await refresh();
  };

  const release = async (r: ReportItem) => {
    if (await run(`release-${r.id}`, () => api.releaseHold(r.target), 'Hold released.')) await refresh();
  };

  const reports = list.data?.reports ?? [];
  return (
    <div className="stack">
      <PageHead
        title="Reports"
        intro={<>Who reported is never shown, so judge the content. {stats.data?.held ? `${stats.data.held} profile(s) on hold.` : ''} Three open reports hold a profile automatically.</>}
        actions={<Button small busy={list.loading} onClick={() => void list.reload()}>Refresh</Button>}
      />
      <div className="flag ok"><Icon name="info" /><span>Reviewers cannot read private messages or see who reported. Judge from the details below and the member file. If it is serious and you are not sure, hold the profile while you check.</span></div>
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkCards count={3} /></Loading>}
      {list.data && reports.length === 0 && <div className="card"><Empty title="No open reports" /></div>}
      {reports.map((r) => {
        const level = LEVEL[r.reason] ?? { label: 'Normal', tone: 'warn' as Tone };
        return (
          <article key={r.id} className="card card-pad stack" style={{ gap: 14 }}>
            <div className="actions" style={{ justifyContent: 'space-between' }}>
              <Person name={r.name || r.target} to={`/members/${r.target}`}>
                <span className="muted">{r.reason}, {r.context === 'conversation' ? 'from a chat' : 'from the profile'}</span>
              </Person>
              <div className="chips">
                {r.held && <Badge tone="danger">On hold</Badge>}
                {r.count > 1 && <Badge>{r.count} open reports</Badge>}
                <Badge tone={level.tone}>{level.label}{level.label === 'Check' ? '' : ' priority'}</Badge>
              </div>
            </div>
            {r.details ? <p className="quote said">{r.details}</p> : <p className="muted" style={{ margin: 0 }}>No details given.</p>}
            <div className="actions">
              <Button small variant="danger" busy={busy === `uphold-${r.id}`} disabled={!!busy} onClick={() => void resolve(r, 'uphold')}>Uphold</Button>
              <Button small busy={busy === `dismiss-${r.id}`} disabled={!!busy} onClick={() => void resolve(r, 'dismiss')}>Dismiss</Button>
              {r.held
                ? <Button small busy={busy === `release-${r.id}`} disabled={!!busy} onClick={() => void release(r)}>Release hold</Button>
                : <Button small variant="warn" busy={busy === `hold-${r.id}`} disabled={!!busy} onClick={() => void hold(r)}>Hold profile</Button>}
              <Link className="btn small ghost" to={`/members/${r.target}`}>Open member file</Link>
            </div>
          </article>
        );
      })}
    </div>
  );
}
