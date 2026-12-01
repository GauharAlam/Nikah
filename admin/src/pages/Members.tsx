import { useEffect, useState, type FormEvent } from 'react';
import { useNavigate, useSearchParams } from 'react-router';
import { api, type MemberSummary } from '../api';
import { Badge, Button, Empty, ErrorBox, PageHead, StageBadge, fmtDate, Loading, SkTable } from '../components/ui';
import { messageOf } from '../firebase';

export function Members() {
  const [params, setParams] = useSearchParams();
  const [query, setQuery] = useState(params.get('q') ?? '');
  const [results, setResults] = useState<MemberSummary[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const navigate = useNavigate();

  const search = async (e?: FormEvent, jump = true) => {
    e?.preventDefault();
    const q = query.trim();
    if (!q) return;
    setParams({ q });
    setBusy(true);
    setError(null);
    try {
      const { members } = await api.search(q);
      if (members.length === 1 && jump) navigate(`/members/${members[0].uid}`);
      setResults(members);
    } catch (err) {
      setError(messageOf(err));
    } finally {
      setBusy(false);
    }
  };

  // Coming back from a member file shows the same results again.
  useEffect(() => {
    if (query.trim()) void search(undefined, false);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div className="stack">
      <PageHead title="Members" intro="Find anyone by email, phone number, account id, or the start of their name." />
      <form className="search" onSubmit={(e) => void search(e)} role="search">
        <input
          className="input" value={query} onChange={(e) => setQuery(e.target.value)} autoFocus
          placeholder="sara@gmail.com, 98765 43210, or Sara" aria-label="Search members"
        />
        <Button variant="primary" busy={busy} onClick={() => void search()}>Search</Button>
      </form>
      <p className="faint" style={{ margin: 0 }}>Names match from the start and are case sensitive after the first letter. A ten-digit number is read as Indian (+91).</p>
      {error && <ErrorBox error={error} />}
      {busy && !results && <Loading><SkTable cols={4} rows={4} /></Loading>}
      {results && (
        <div className="card">
          {results.length === 0 ? <Empty title="No one found">Check the spelling, or try their email or phone.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Member</th><th>Contact</th><th>Status</th><th>Joined</th></tr></thead>
                <tbody>
                  {results.map((m) => (
                    <tr key={m.uid} className="clickable" onClick={() => navigate(`/members/${m.uid}`)}>
                      <td><b>{m.name ?? '—'}</b><div className="faint mono">{m.uid}</div></td>
                      <td>{m.email ?? '—'}<div className="faint">{m.phone ?? ''}</div></td>
                      <td>
                        <div className="chips">
                          <StageBadge stage={m.stage} />
                          {m.live && <Badge tone="ok">Live</Badge>}
                          {m.held && <Badge tone="danger">On hold</Badge>}
                          {m.suspended && <Badge tone="danger">Suspended</Badge>}
                        </div>
                      </td>
                      <td className="nowrap">{fmtDate(m.createdAt)}</td>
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
