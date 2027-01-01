import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router';
import { api, type LegalRecord } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkPanel, SkTable, fmtDate, fmtTime, useAction, useAskReason, useLoad } from '../components/ui';

/**
 * Legal records: frozen copies of conversations, made by the owner for a legal
 * case or a police request. Each one is made from a member's page. Opening one
 * is written to the audit log, and its fingerprint is checked every time.
 */
export function LegalRecords() {
  const list = useLoad(api.legalRecords, []);
  return (
    <div className="stack">
      <PageHead
        title="Legal records"
        intro="Copies of conversations kept as proof for a legal case. Only you, the owner, can see this page. Make one from a member's page."
        actions={<Button small busy={list.loading && !!list.data} onClick={() => void list.reload()}>Refresh</Button>}
      />
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={4} /></Loading>}
      {list.data && (
        <div className="card">
          {list.data.records.length === 0 ? <Empty title="No legal records">Open a member, then use the Legal card at the bottom of their page.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Case</th><th>Between</th><th>Messages</th><th>Why</th><th>Made</th></tr></thead>
                <tbody>
                  {list.data.records.map((r) => (
                    <tr key={r.id}>
                      <td><Link to={`/legal/${r.id}`}><b>{r.caseRef}</b></Link></td>
                      <td>{r.names.map((n, i) => n ?? r.users[i]?.slice(0, 8)).join(' and ')}</td>
                      <td data-label="Messages">{r.messages}</td>
                      <td>{r.reason}</td>
                      <td className="nowrap" data-label="Made">{fmtTime(r.at)}{r.by === 'legal_hold' && <div className="faint">By the legal hold</div>}</td>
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

export function LegalRecordView() {
  const { id = '' } = useParams();
  const rec = useLoad(() => api.legalRecord(id), [id]);
  const ask = useAskReason();
  const { busy, run } = useAction();
  const navigate = useNavigate();
  const remove = async () => {
    const reason = await ask({
      title: 'Delete this legal record',
      body: 'Do this only when the case is over. The copy is gone for good; the audit log keeps a line saying you deleted it.',
      confirm: 'Delete record', tone: 'danger', templates: ['Case closed', 'Complaint withdrawn', 'Made by mistake'],
    });
    if (reason !== null && await run('delete', () => api.legalRecordDelete(id, reason), 'Record deleted.')) navigate('/legal');
  };
  if (rec.error) return <ErrorBox error={rec.error} onRetry={() => void rec.reload()} />;
  if (!rec.data) return <Loading><SkPanel rows={8} /></Loading>;
  const r = rec.data;
  return (
    <div className="stack legal-record">
      <PageHead
        title={`Legal record: ${r.caseRef}`}
        intro={<><Link to="/legal" className="no-print">All legal records</Link></>}
        actions={<span className="no-print" style={{ display: 'flex', gap: 8 }}>
          <Button small onClick={() => download(r)}>Download</Button>
          <Button small onClick={() => window.print()}>Print</Button>
          <Button small variant="danger" busy={busy === 'delete'} onClick={() => void remove()}>Delete</Button>
        </span>}
      />
      <div className="card card-pad">
        <dl className="facts">
          <dt>Case reference</dt><dd>{r.caseRef}</dd>
          <dt>Why it was made</dt><dd>{r.reason}</dd>
          <dt>Made</dt><dd>{fmtTime(r.at)}{r.by === 'legal_hold' ? ', by the legal hold when an account was deleted' : ''}</dd>
          <dt>Conversation</dt><dd className="mono">{r.content.chat.id}</dd>
          <dt>Status then</dt><dd>{r.content.chat.status ?? '—'}{r.content.chat.closedReason ? ` (${r.content.chat.closedReason})` : ''}</dd>
          <dt>Started</dt><dd>{fmtTime(r.content.chat.openedAt ?? r.content.chat.createdAt)}</dd>
          <dt>Fingerprint (SHA-256)</dt>
          <dd>
            <span className="mono" style={{ wordBreak: 'break-all' }}>{r.fingerprint}</span>{' '}
            {r.intact ? <Badge tone="ok">Unchanged since it was made</Badge> : <Badge tone="danger">Changed after it was made</Badge>}
          </dd>
        </dl>
      </div>
      <div className="card">
        <div className="card-head"><h2>Members</h2></div>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Name</th><th>Account id</th><th>Email</th><th>Phone</th></tr></thead>
            <tbody>
              {r.content.members.map((m) => (
                <tr key={m.uid}>
                  <td>{m.name ?? '—'}</td>
                  <td className="mono">{m.uid}</td>
                  <td>{m.email ?? '—'}</td>
                  <td>{[m.phone, m.accountPhone].filter((v, i, a) => v && a.indexOf(v) === i).join(', ') || '—'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
      <div className="card">
        <div className="card-head"><h2>Messages ({r.content.messages.length})</h2></div>
        {r.content.messages.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>No messages.</p> : (
          <div className="table-wrap">
            <table>
              <thead><tr><th>Sent</th><th>From</th><th>Message</th></tr></thead>
              <tbody>
                {r.content.messages.map((m) => (
                  <tr key={m.id}>
                    <td className="nowrap">{fmtTime(typeof m.sentAt === 'number' ? m.sentAt : null)}</td>
                    <td className="nowrap">{nameOf(r, m.sender)}</td>
                    <td style={{ whiteSpace: 'pre-wrap' }}>{typeof m.text === 'string' ? m.text : JSON.stringify(m)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
      <p className="faint">Times are in your browser's time zone. The download is the stored copy itself: its SHA-256 (for example from <span className="mono">sha256sum</span>) is the fingerprint above.</p>
    </div>
  );
}

function nameOf(r: LegalRecord, uid: unknown): string {
  const m = r.content.members.find((x) => x.uid === uid);
  return m?.name ?? (typeof uid === 'string' ? uid.slice(0, 8) : '—');
}

/** JSON with keys in order and no spaces, exactly as the server stored and fingerprinted it. */
export function canonical(v: unknown): string {
  if (Array.isArray(v)) return `[${v.map(canonical).join(',')}]`;
  if (v && typeof v === 'object') {
    return `{${Object.keys(v).sort().map((k) => `${JSON.stringify(k)}:${canonical((v as Record<string, unknown>)[k])}`).join(',')}}`;
  }
  return JSON.stringify(v ?? null);
}

/** The stored copy, byte for byte, so `sha256sum` of the file gives the fingerprint. */
function download(r: LegalRecord) {
  const blob = new Blob([canonical(r.content)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `nikah-legal-record-${r.caseRef.replace(/[^\w-]+/g, '_')}-${r.id}.json`;
  a.click();
  URL.revokeObjectURL(a.href);
}

/**
 * On a member's page, for the owner only: put the member under a legal hold,
 * or make a legal record of any of their conversations. Both need a case
 * reference and a reason, and both go in the audit log.
 */
export function LegalCard({ uid }: { uid: string }) {
  const info = useLoad(() => api.legalChats(uid), [uid]);
  const ask = useAskReason();
  const { busy, run } = useAction();
  const navigate = useNavigate();
  const [caseRef, setCaseRef] = useState('');
  const [reason, setReason] = useState('');
  const ready = caseRef.trim() !== '' && reason.trim() !== '';
  const record = async (chatId: string) => {
    let id = '';
    const ok = await run(chatId, async () => { id = (await api.legalRecordChat(chatId, reason.trim(), caseRef.trim())).id; }, 'Legal record made.');
    if (ok) navigate(`/legal/${id}`);
  };
  const holdOn = async () => {
    if (await run('hold', () => api.legalHold(uid, true, reason.trim(), caseRef.trim()), 'Legal hold on.')) await info.reload();
  };
  const holdOff = async () => {
    const why = await ask({ title: 'Lift the legal hold', body: 'Their conversations will be erased as usual if they or the other person delete their account.', confirm: 'Lift hold', templates: ['Case closed', 'Complaint withdrawn'] });
    if (why !== null && await run('hold', () => api.legalHold(uid, false, why), 'Legal hold lifted.')) await info.reload();
  };
  return (
    <div className="card">
      <div className="card-head"><h2>Legal (owner only)</h2></div>
      <div className="card-pad stack" style={{ gap: 12 }}>
        <p className="muted" style={{ margin: 0 }}>
          For a legal case or a police request only. A legal record copies a whole conversation, messages included, with a
          fingerprint that shows it was not changed. Every record and every look is in the audit log.
        </p>
        <label className="field"><span>Case reference</span>
          <input className="input" value={caseRef} maxLength={120} onChange={(e) => setCaseRef(e.target.value)} placeholder="FIR 123/2026, Lucknow, or a lawyer's notice" />
        </label>
        <label className="field"><span>Reason</span>
          <input className="input" value={reason} maxLength={500} onChange={(e) => setReason(e.target.value)} placeholder="Police asked for the chat about a money demand" />
        </label>
        {info.error && <ErrorBox error={info.error} onRetry={() => void info.reload()} />}
        {info.data && (info.data.hold ? (
          <div>
            <Badge tone="warn">Legal hold</Badge> <b>{info.data.hold.caseRef}</b> <span className="muted">since {fmtTime(info.data.hold.at)}</span>
            <div className="faint">{info.data.hold.reason}. If they or anyone they chatted with deletes their account, those conversations are copied first.</div>
            <Button small busy={busy === 'hold'} onClick={() => void holdOff()}>Lift hold</Button>
          </div>
        ) : (
          <div>
            <Button small disabled={!ready} busy={busy === 'hold'} onClick={() => void holdOn()}>Put on legal hold</Button>
            <div className="faint">Keeps their conversations as legal records if an account is deleted.</div>
          </div>
        ))}
      </div>
      {!info.data && !info.error && <Loading><SkTable cols={3} rows={2} /></Loading>}
      {info.data && (info.data.chats.length === 0 ? <p className="muted card-pad" style={{ margin: 0 }}>No conversations.</p> : (
        <div className="table-wrap">
          <table>
            <thead><tr><th>With</th><th>Messages</th><th>Last message</th><th /></tr></thead>
            <tbody>
              {info.data.chats.map((c) => (
                <tr key={c.id}>
                  <td>{c.otherName ?? c.other.slice(0, 8)}{c.status && c.status !== 'active' && <div className="faint">{c.status}</div>}</td>
                  <td data-label="Messages">{c.messages}</td>
                  <td className="nowrap" data-label="Last message">{c.lastMessageAt ? fmtDate(c.lastMessageAt) : '—'}</td>
                  <td><Button small disabled={!ready} busy={busy === c.id} onClick={() => void record(c.id)}>Make legal record</Button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ))}
      {!ready && <p className="faint card-pad" style={{ margin: 0 }}>Fill in the case reference and reason first.</p>}
    </div>
  );
}
