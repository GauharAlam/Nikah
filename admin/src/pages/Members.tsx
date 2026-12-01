import { useEffect, useRef, useState, type FormEvent } from 'react';
import { useNavigate, useSearchParams } from 'react-router';
import { api, type MemberSummary } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkTable, StageBadge, fmtDate, useLoad } from '../components/ui';
import { messageOf } from '../firebase';

const SIZES = [25, 50, 100];

/** Every member a page at a time, newest first, with search on top. */
export function Members() {
  const [params, setParams] = useSearchParams();
  const q = params.get('q') ?? '';
  const page = Math.max(1, Number(params.get('page')) || 1);
  const size = SIZES.includes(Number(params.get('size'))) ? Number(params.get('size')) : SIZES[0];
  const [query, setQuery] = useState(q);
  const [results, setResults] = useState<MemberSummary[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const navigate = useNavigate();

  // Refresh asks the server for a new list instead of its copy from the last minute.
  const fresh = useRef(false);
  const list = useLoad(() => {
    const ask = api.listMembers(page, size, fresh.current);
    fresh.current = false;
    return ask;
  }, [page, size]);

  const setParam = (changes: Record<string, string | null>) => {
    const next = new URLSearchParams(params);
    for (const [k, v] of Object.entries(changes)) {
      if (v === null) next.delete(k); else next.set(k, v);
    }
    setParams(next);
  };

  const search = async (e?: FormEvent, jump = true) => {
    e?.preventDefault();
    const text = query.trim();
    if (!text) return;
    setParam({ q: text });
    setBusy(true);
    setError(null);
    try {
      const { members } = await api.search(text);
      if (members.length === 1 && jump) navigate(`/members/${members[0].uid}`);
      setResults(members);
    } catch (err) {
      setError(messageOf(err));
    } finally {
      setBusy(false);
    }
  };

  const clear = () => {
    setQuery('');
    setResults(null);
    setError(null);
    setParam({ q: null });
  };

  // Coming back from a member file shows the same results again.
  useEffect(() => {
    if (q.trim()) void search(undefined, false);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const searching = q !== '';
  const data = list.data;
  return (
    <div className="stack">
      <PageHead
        title="Members"
        intro="Everyone who has signed up, newest first. Search by email, phone number, account id, or the start of their name."
        actions={!searching && (
          <Button small busy={list.loading && !!data} onClick={() => { fresh.current = true; void list.reload(); }}>Refresh</Button>
        )}
      />
      <form className="search" onSubmit={(e) => void search(e)} role="search">
        <input
          className="input" value={query} onChange={(e) => setQuery(e.target.value)}
          placeholder="sara@gmail.com, 98765 43210, or Sara" aria-label="Search members"
        />
        <Button variant="primary" busy={busy} onClick={() => void search()}>Search</Button>
        {searching && <Button onClick={clear}>Clear search</Button>}
      </form>
      <p className="faint" style={{ margin: 0 }}>Names match from the start and are case sensitive after the first letter. A ten-digit number is read as Indian (+91).</p>

      {searching ? (
        <>
          {error && <ErrorBox error={error} />}
          {busy && !results && <Loading><SkTable cols={4} rows={4} /></Loading>}
          {results && (
            <div className="card">
              {results.length === 0
                ? <Empty title="No one found">Check the spelling, or try their email or phone.</Empty>
                : <MemberTable members={results} />}
            </div>
          )}
        </>
      ) : (
        <>
          {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
          {!data && !list.error && <Loading><SkTable cols={4} rows={10} /></Loading>}
          {data && (
            <div className="card">
              {data.total === 0 ? <Empty title="No members yet" /> : (
                <>
                  <div className={list.loading ? 'is-loading' : undefined} aria-busy={list.loading || undefined}>
                    <MemberTable members={data.members} />
                  </div>
                  <Pager
                    page={data.page} pages={data.pages} total={data.total} size={data.pageSize} count={data.members.length}
                    busy={list.loading}
                    onPage={(p) => { setParam({ page: String(p) }); window.scrollTo({ top: 0, behavior: 'smooth' }); }}
                    onSize={(s) => setParam({ size: String(s), page: '1' })}
                  />
                </>
              )}
            </div>
          )}
        </>
      )}
    </div>
  );
}

function MemberTable({ members }: { members: MemberSummary[] }) {
  const navigate = useNavigate();
  return (
    <div className="table-wrap">
      <table>
        <thead><tr><th>Member</th><th>Contact</th><th>Status</th><th>Joined</th></tr></thead>
        <tbody>
          {members.map((m) => (
            <tr key={m.uid} className="clickable" onClick={() => navigate(`/members/${m.uid}`)}>
              <td>
                <b>{m.name ?? '—'}</b>
                <div className="faint mono">{m.uid}</div>
              </td>
              <td>{m.email ?? '—'}<div className="faint">{m.phone ?? ''}</div></td>
              <td>
                <div className="chips">
                  <StageBadge stage={m.stage} />
                  {m.gender && <Badge>{m.gender === 'female' ? 'Woman' : 'Man'}</Badge>}
                  {m.live && <Badge tone="ok">Live</Badge>}
                  {m.held && <Badge tone="danger">On hold</Badge>}
                  {m.suspended && <Badge tone="danger">Suspended</Badge>}
                  {m.disabled && <Badge tone="danger">Sign-in disabled</Badge>}
                </div>
              </td>
              <td className="nowrap">{fmtDate(m.createdAt)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function Pager({ page, pages, total, size, count, busy, onPage, onSize }: {
  page: number; pages: number; total: number; size: number; count: number; busy: boolean;
  onPage: (page: number) => void; onSize: (size: number) => void;
}) {
  const from = (page - 1) * size + 1;
  return (
    <nav className="pager" aria-label="Pages">
      <span className="faint">
        {from}–{from + count - 1} of {total.toLocaleString('en-IN')} member{total === 1 ? '' : 's'}
      </span>
      <div className="actions">
        <label className="faint pager-size">
          Show
          <select className="input" value={size} onChange={(e) => onSize(Number(e.target.value))} aria-label="Members per page">
            {SIZES.map((s) => <option key={s} value={s}>{s}</option>)}
          </select>
        </label>
        <Button small disabled={busy || page <= 1} onClick={() => onPage(1)} aria-label="First page">«</Button>
        <Button small disabled={busy || page <= 1} onClick={() => onPage(page - 1)}>Previous</Button>
        <span className="pager-at">Page {page} of {pages}</span>
        <Button small disabled={busy || page >= pages} onClick={() => onPage(page + 1)}>Next</Button>
        <Button small disabled={busy || page >= pages} onClick={() => onPage(pages)} aria-label="Last page">»</Button>
      </div>
    </nav>
  );
}
