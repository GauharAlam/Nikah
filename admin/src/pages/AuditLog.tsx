import { useState, type FormEvent } from 'react';
import { Link } from 'react-router';
import { api, type AuditEntry } from '../api';
import { actionTone } from '../history';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, fmtTime, useAction, useLoad, SkTable } from '../components/ui';

export function AuditLog() {
  const [target, setTarget] = useState('');
  const [applied, setApplied] = useState('');
  const first = useLoad(() => api.audit(applied), [applied]);
  const [more, setMore] = useState<AuditEntry[]>([]);
  const [done, setDone] = useState(false);
  const { busy, run } = useAction();

  const entries = [...(first.data?.entries ?? []), ...more];
  const filter = (e: FormEvent) => {
    e.preventDefault();
    setMore([]);
    setDone(false);
    setApplied(target.trim());
  };
  const loadMore = () => run('more', async () => {
    const last = entries[entries.length - 1];
    if (!last?.at) return;
    const page = await api.audit(applied, last.at);
    setMore((m) => [...m, ...page.entries]);
    if (page.entries.length < 100) setDone(true);
  });

  return (
    <div className="stack">
      <PageHead title="Audit log" intro="Every decision staff make, newest first. Entries hold ids and actions only." />
      <form className="search" onSubmit={filter}>
        <input className="input mono" value={target} onChange={(e) => setTarget(e.target.value)} placeholder="Filter by member id" aria-label="Member id" />
        <button type="submit" className="btn">Filter</button>
        {applied && <Button variant="ghost" onClick={() => { setTarget(''); setMore([]); setDone(false); setApplied(''); }}>Clear</Button>}
      </form>
      {first.error && <ErrorBox error={first.error} onRetry={() => void first.reload()} />}
      {!first.data && !first.error && <Loading><SkTable cols={5} rows={10} /></Loading>}
      {first.data && (
        <div className="card">
          {entries.length === 0 ? <Empty title="Nothing logged yet" /> : (
            <div className="table-wrap">
              <table className="log">
                <thead><tr><th>When</th><th>Who</th><th>Action</th><th>Member</th><th>Detail</th></tr></thead>
                <tbody>
                  {entries.map((e) => (
                    <tr key={e.id}>
                      <td className="nowrap faint">{fmtTime(e.at)}</td>
                      <td>{e.actorEmail ?? <span className="mono faint">{e.actor}</span>}</td>
                      <td><Badge tone={actionTone(e.action)}>{e.action.replace(/_/g, ' ')}</Badge></td>
                      <td>{/^[A-Za-z0-9]{20,40}$/.test(e.target) ? <Link className="mono" to={`/members/${e.target}`}>{e.target.slice(0, 10)}…</Link> : <span className="mono faint">{e.target.length > 24 ? `${e.target.slice(0, 10)}…` : e.target}</span>}</td>
                      <td className="faint" style={{ maxWidth: 360 }}>{e.detail}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          {entries.length >= 100 && !done && <div className="card-pad"><Button busy={busy === 'more'} onClick={() => void loadMore()}>Load older</Button></div>}
        </div>
      )}
    </div>
  );
}
