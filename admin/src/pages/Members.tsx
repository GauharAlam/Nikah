import { useEffect, useRef, useState, type FormEvent } from 'react';
import { useNavigate, useSearchParams } from 'react-router';
import { api, type BulkAction, type MemberSummary } from '../api';
import { BULK_LABEL, BULK_MAX, bulkSummary, deleteWord, toggleAll } from '../bulk';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, Person, SkTable, StageBadge, fmtDate, useAction, useAskChoice, useLoad } from '../components/ui';
import { messageOf } from '../firebase';
import { useStaff } from '../session';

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
  const isAdmin = useStaff().role === 'admin';
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [tests, setTests] = useState<MemberSummary[] | null>(null);
  const [report, setReport] = useState<ReturnType<typeof bulkSummary> | null>(null);
  const { busy: loadingTests, run } = useAction();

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

  // What was last looked up, so a search from the top bar runs once.
  const asked = useRef('');
  const search = async (e?: FormEvent, jump = true, text = query.trim()) => {
    e?.preventDefault();
    if (!text) return;
    asked.current = text;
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
    asked.current = '';
    setQuery('');
    setResults(null);
    setError(null);
    setParam({ q: null });
  };

  // A search from the top bar, or coming back from a member file to the same results.
  useEffect(() => {
    if (!q.trim() || q.trim() === asked.current) return;
    setQuery(q);
    setResults(null);
    void search(undefined, false, q.trim());
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q]);

  const searching = q !== '';
  const data = list.data;
  const select = isAdmin ? { selected, onChange: setSelected } : undefined;
  const reloadAll = async () => {
    setSelected(new Set());
    if (tests) setTests((await api.testMembers()).members);
    if (searching) await search(undefined, false);
    fresh.current = true;
    await list.reload();
  };
  return (
    <div className="stack">
      <PageHead
        title="Members"
        intro="Everyone who has signed up, newest first. Search by email, phone number, account id, or the start of their name."
        actions={(
          <>
            {isAdmin && !tests && (
              <Button small busy={loadingTests === 't'} onClick={() => void run('t', async () => setTests((await api.testMembers()).members))}>
                Test profiles
              </Button>
            )}
            {!searching && (
              <Button small busy={list.loading && !!data} onClick={() => { fresh.current = true; void list.reload(); }}>Refresh</Button>
            )}
          </>
        )}
      />
      {isAdmin && selected.size > 0 && (
        <BulkBar selected={selected} onClear={() => setSelected(new Set())} onDone={async (r) => { setReport(r); await reloadAll(); }} />
      )}
      {report && (
        <div className="card card-pad actions" role="status" style={{ justifyContent: 'space-between' }}>
          <div>
            <b>{report.line}</b>
            {report.failures.map((f) => <div key={f.error} className="faint">{f.count} × {f.error}</div>)}
          </div>
          <Button small variant="ghost" onClick={() => setReport(null)}>Close</Button>
        </div>
      )}
      {tests && (
        <div className="card">
          <div className="card-head actions" style={{ justifyContent: 'space-between' }}>
            <h2>Test profiles ({tests.length})</h2>
            <div className="actions">
              <Button small onClick={() => setSelected(toggleAll(selected, tests.map((m) => m.uid), true))}>Select all{tests.length > BULK_MAX ? ` (first ${BULK_MAX})` : ''}</Button>
              <Button small onClick={() => setTests(null)}>Hide</Button>
            </div>
          </div>
          {tests.length === 0 ? <Empty title="No test profiles">None are marked as test data.</Empty> : <MemberTable members={tests} select={select} />}
        </div>
      )}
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
                : <MemberTable members={results} select={select} />}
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
                    <MemberTable members={data.members} select={select} />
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

interface Selection { selected: Set<string>; onChange: (s: Set<string>) => void }

function MemberTable({ members, select }: { members: MemberSummary[]; select?: Selection }) {
  const navigate = useNavigate();
  const ids = members.map((m) => m.uid);
  const all = select && ids.length > 0 && ids.every((id) => select.selected.has(id));
  return (
    <div className="table-wrap">
      <table className={select ? 'ticks' : undefined}>
        <thead>
          <tr>
            {select && (
              <th style={{ width: 46 }}>
                <input type="checkbox" aria-label="Select all on this page" checked={!!all}
                  onChange={(e) => select.onChange(toggleAll(select.selected, ids, e.target.checked))} />
              </th>
            )}
            <th>Member</th><th>Contact</th><th>Status</th><th>Joined</th>
          </tr>
        </thead>
        <tbody>
          {members.map((m) => (
            <tr key={m.uid} className="clickable" onClick={() => navigate(`/members/${m.uid}`)}>
              {select && (
                <td onClick={(e) => e.stopPropagation()}>
                  <input type="checkbox" aria-label={`Select ${m.name ?? m.uid}`} checked={select.selected.has(m.uid)}
                    onChange={(e) => select.onChange(toggleAll(select.selected, [m.uid], e.target.checked))} />
                </td>
              )}
              <td>
                <Person name={m.name ?? 'No name yet'}><span className="faint mono">{m.uid}</span></Person>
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
              <td className="nowrap" data-label="Joined">{fmtDate(m.createdAt)}</td>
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

/** One action for every selected member. Each is done as on their own page. */
function BulkBar({ selected, onClear, onDone }: {
  selected: Set<string>; onClear: () => void; onDone: (report: ReturnType<typeof bulkSummary>) => Promise<void>;
}) {
  const ask = useAskChoice();
  const { busy, run } = useAction();
  const [action, setAction] = useState<BulkAction>('hold');
  const [credits, setCredits] = useState(0);
  const [days, setDays] = useState(0);
  const n = selected.size;
  const go = async () => {
    const answer = await ask({
      title: `${BULK_LABEL[action]}: ${n} member${n === 1 ? '' : 's'}`,
      body: action === 'delete'
        ? 'Each account is deleted completely, with its proposals, chats and photos. This cannot be undone.'
        : action === 'grant' ? `${credits} contact credits and ${days} premium days each.` : 'Staff accounts and your own are skipped.',
      confirm: BULK_LABEL[action], tone: action === 'delete' || action === 'suspend' ? 'danger' : 'primary',
      typeToConfirm: action === 'delete' ? deleteWord(n) : undefined,
      checkbox: action === 'delete' || action === 'suspend' ? 'Also stop their phone numbers and emails from being used to join again' : undefined,
      templates: action === 'delete' ? ['Test data before launch'] : undefined,
    });
    if (answer === null) return;
    await run('bulk', async () => {
      const { results } = await api.bulk({
        uids: [...selected], action, reason: answer.reason, ban: answer.checked,
        confirm: action === 'delete' ? deleteWord(n) : undefined,
        ...(action === 'grant' ? { credits, premiumDays: days } : {}),
      });
      await onDone(bulkSummary(results));
    });
  };
  return (
    <div className="savebar" style={{ bottom: 'auto', top: 76 }}>
      <b>{n} selected</b>
      <select className="input" aria-label="Action" value={action} onChange={(e) => setAction(e.target.value as BulkAction)} style={{ width: 'auto' }}>
        {(Object.keys(BULK_LABEL) as BulkAction[]).map((a) => <option key={a} value={a}>{BULK_LABEL[a]}</option>)}
      </select>
      {action === 'grant' && (
        <>
          <label className="faint">Credits <input className="input" type="number" min={-100} max={100} value={credits} onChange={(e) => setCredits(Number(e.target.value))} style={{ width: 80 }} /></label>
          <label className="faint">Premium days <input className="input" type="number" min={0} max={366} value={days} onChange={(e) => setDays(Number(e.target.value))} style={{ width: 80 }} /></label>
        </>
      )}
      <Button variant={action === 'delete' || action === 'suspend' ? 'danger' : 'primary'} busy={busy === 'bulk'} onClick={() => void go()}>Go</Button>
      <Button variant="ghost" onClick={onClear}>Clear selection</Button>
    </div>
  );
}
