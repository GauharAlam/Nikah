import { useNavigate } from 'react-router';
import { api, type RiskLevel } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, Person, StageBadge, useLoad, SkTable } from '../components/ui';

export function RiskMeter({ score, level, number = true }: { score: number; level: RiskLevel; number?: boolean }) {
  return (
    <span className="actions" style={{ gap: 10, flexWrap: 'nowrap' }} role="img" aria-label={`Risk ${score} out of 100, ${level}`}>
      <span className={`meter ${level}`}><i style={{ width: `${score}%` }} /></span>
      {number && <b style={{ fontVariantNumeric: 'tabular-nums' }}>{score}</b>}
    </span>
  );
}

export const LEVEL_TONE = { high: 'danger', medium: 'warn', low: 'ok' } as const;

export function Risk() {
  const list = useLoad(api.risk, []);
  const navigate = useNavigate();
  const rows = list.data?.members ?? [];
  return (
    <div className="stack">
      <PageHead
        title="Fraud & risk"
        intro="Members with reports, system flags or holds, highest risk first. The score only points you at someone to look at. Read their file before acting."
        actions={<Button small busy={list.loading} onClick={() => void list.reload()}>Refresh</Button>}
      />
      <div className="card card-pad">
        <h2 style={{ marginBottom: 8 }}>How the score is made</h2>
        <p className="muted" style={{ margin: 0 }}>
          Upheld reports weigh most, then open reports, the high-message-volume flag, being blocked by several members,
          rejected documents and a hold. A new account adds weight only when something else is already wrong.
          60 and above is high, 30 to 59 is medium.
        </p>
      </div>
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={4} rows={8} /></Loading>}
      {list.data && (
        <div className="card">
          {rows.length === 0 ? <Empty title="Nobody stands out">No member has reports, flags or a hold.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Risk</th><th>Member</th><th>Why</th><th>Status</th></tr></thead>
                <tbody>
                  {rows.map((m) => (
                    <tr key={m.uid} className="clickable" onClick={() => navigate(`/members/${m.uid}`)}>
                      <td><span className="actions" style={{ flexWrap: 'nowrap' }}><RiskMeter score={m.score} level={m.level} /><Badge tone={LEVEL_TONE[m.level]}>{m.level}</Badge></span></td>
                      <td>
                        <span onClick={(e) => e.stopPropagation()}>
                          <Person name={m.name ?? m.email ?? m.uid} to={`/members/${m.uid}`}><span className="faint">{m.email ?? m.phone ?? ''}</span></Person>
                        </span>
                      </td>
                      <td><div className="chips">{m.reasons.map((r) => <Badge key={r}>{r}</Badge>)}</div></td>
                      <td>
                        <div className="chips">
                          <StageBadge stage={m.stage} />
                          {m.held && <Badge tone="danger">On hold</Badge>}
                          {m.suspended && <Badge tone="danger">Suspended</Badge>}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
