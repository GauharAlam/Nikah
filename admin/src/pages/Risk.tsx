import { useNavigate } from 'react-router';
import { api, type RiskLevel } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, Person, StageBadge, useLoad, SkTable } from '../components/ui';

/** Everyone in the list on one line from 0 to 100, a star each. The table under it says the same in words. */
function RiskScale({ rows }: { rows: { uid: string; name: string; score: number; level: RiskLevel }[] }) {
  const piled: Record<number, number> = {};
  const zones = [['low', 'Low', '0 to 29'], ['medium', 'Medium', '30 to 59'], ['high', 'High', '60 and above']] as const;
  return (
    <div className="scale" aria-hidden="true">
      <div className="scale-stars">
        {rows.map((r) => {
          const at = Math.round(r.score / 2.5) * 2.5;
          const up = piled[at] = (piled[at] ?? -1) + 1;
          return up < 6 && <i key={r.uid} className={r.level} title={`${r.name}: ${r.score}`} style={{ left: `${at}%`, bottom: up * 17 }} />;
        })}
      </div>
      <div className="scale-zones">
        {zones.map(([level, label, range]) => (
          <div key={level} className={level}><b>{label}</b> <span>{range}</span><small>{rows.filter((r) => r.level === level).length}</small></div>
        ))}
      </div>
    </div>
  );
}

/** The score of one member in a ring. */
export function RiskDial({ score, level }: { score: number; level: RiskLevel }) {
  return (
    <div className={`dial ${level}`} role="img" aria-label={`Risk ${score} out of 100, ${level}`}>
      <svg viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="43" />{score > 0 && <circle cx="50" cy="50" r="43" pathLength="100" className="part" style={{ strokeDasharray: `${score} 100` }} />}</svg>
      <b>{score}</b>
    </div>
  );
}

export function RiskMeter({ score, level }: { score: number; level: RiskLevel }) {
  return (
    <span className="actions" style={{ gap: 10, flexWrap: 'nowrap' }} role="img" aria-label={`Risk ${score} out of 100, ${level}`}>
      <span className={`meter ${level}`}><i style={{ width: `${score}%` }} /></span>
      <b style={{ fontVariantNumeric: 'tabular-nums' }}>{score}</b>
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
      <div className="card card-pad risk-card">
        <div>
        <h2>How the score is made</h2>
        <p className="muted">
          Upheld reports weigh most, then open reports, the high-message-volume flag, being blocked by several members,
          rejected documents and a hold. A new account adds weight only when something else is already wrong.
          60 and above is high, 30 to 59 is medium.
        </p>
        </div>
        {rows.length > 0 && <RiskScale rows={rows.map((m) => ({ uid: m.uid, name: m.name ?? m.email ?? m.uid, score: m.score, level: m.level }))} />}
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
