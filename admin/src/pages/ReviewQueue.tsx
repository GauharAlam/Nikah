import { useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router';
import { api, type QueueItem } from '../api';
import { useStats } from '../App';
import { profileFlags } from '../checks';
import { ProfileFacts } from '../components/Fields';
import {
  Badge, Button, DOC_LABEL, DOC_STATUS_TONE, Empty, ErrorBox, Loading, PageHead, ageFrom, useAction, useAskReason, useLoad,
} from '../components/ui';

const CHANGE_REASONS = [
  'Please add a clear photo of your face.',
  'Your photos need to show only you.',
  'Please complete your education and work details.',
  'Your name must match your government ID.',
  'Please remove phone numbers, links and social handles from your text.',
];
const REJECT_REASONS = [
  'This profile does not appear to be genuine.',
  'This profile is not for marriage.',
  'The details do not match the documents provided.',
  'This profile breaks our community guidelines.',
];

export function ReviewQueue() {
  const queue = useLoad(api.reviewQueue, []);
  const stats = useStats();
  const [selected, setSelected] = useState<string | null>(null);
  const items = queue.data?.items ?? [];
  const current = items.find((i) => i.uid === selected) ?? items[0] ?? null;

  const after = async () => {
    await queue.reload();
    void stats.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title="Profile reviews"
        intro="New profiles and edits wait here. What you approve is exactly what members will see."
        actions={<Button small busy={queue.loading} onClick={() => void queue.reload()}>Refresh</Button>}
      />
      {queue.error && <ErrorBox error={queue.error} onRetry={() => void queue.reload()} />}
      {!queue.data && !queue.error && <Loading />}
      {queue.data && items.length === 0 && (
        <div className="card"><Empty title="The queue is empty">New submissions will appear here.</Empty></div>
      )}
      {items.length > 0 && current && (
        <div className="split">
          <div className="card list" role="listbox" aria-label="Waiting profiles">
            {items.map((item) => {
              const d = item.draft;
              const age = ageFrom(d.dateOfBirth);
              return (
                <button
                  key={item.uid}
                  role="option"
                  aria-selected={item.uid === current.uid}
                  className={`list-item ${item.uid === current.uid ? 'selected' : ''}`}
                  onClick={() => setSelected(item.uid)}
                >
                  <b>{String(d.fullName ?? 'No name')}{age !== null ? `, ${age}` : ''}</b>
                  <span className="faint">{[d.homeCity, d.profession].filter(Boolean).join(' · ') || '—'}</span>
                  <span className="chips">
                    {item.isEdit ? <Badge tone="info">Edit</Badge> : <Badge tone="gold">New</Badge>}
                    {d.gender ? <Badge>{d.gender === 'female' ? 'Woman' : 'Man'}</Badge> : null}
                  </span>
                </button>
              );
            })}
          </div>
          <Review key={`${current.uid}:${current.version}`} item={current} onDone={after} />
        </div>
      )}
      {queue.data && queue.data.held.length > 0 && <HeldList held={queue.data.held} onDone={after} />}
    </div>
  );
}

function Review({ item, onDone }: { item: QueueItem; onDone: () => Promise<void> }) {
  const [rejected, setRejected] = useState<Set<string>>(new Set());
  const ask = useAskReason();
  const { busy, run } = useAction();
  const d = item.draft;
  const flags = useMemo(() => profileFlags(d, { photos: item.photos.length, documents: item.documents, isEdit: item.isEdit }), [item]);

  useEffect(() => setRejected(new Set()), [item.uid]);

  const toggle = (path: string) => setRejected((r) => {
    const next = new Set(r);
    if (next.has(path)) next.delete(path); else next.add(path);
    return next;
  });

  const openDocument = (type: string) => run(`doc-${type}`, async () => {
    const { urls } = await api.documentUrls(item.uid, type);
    urls.forEach((u) => window.open(u, '_blank', 'noopener,noreferrer'));
  });

  const decide = async (decision: 'approve' | 'changes' | 'reject') => {
    let reason: string | undefined;
    if (decision !== 'approve') {
      const answer = await ask({
        title: decision === 'changes' ? 'Ask for changes' : 'Reject this profile',
        body: decision === 'changes'
          ? 'The member sees this message and can fix their profile.'
          : 'The member sees this message. Use it for profiles that should not be on Nikah.',
        templates: decision === 'changes' ? CHANGE_REASONS : REJECT_REASONS,
        label: 'Message to the member',
        confirm: decision === 'changes' ? 'Send back for changes' : 'Reject profile',
        tone: decision === 'changes' ? 'warn' : 'danger',
      });
      if (answer === null) return;
      reason = answer;
    }
    const ok = await run(decision, () => api.reviewProfile(item.uid, item.version, decision, reason, [...rejected]),
      decision === 'approve' ? 'Approved. The profile is live.' : decision === 'changes' ? 'Sent back for changes.' : 'Profile rejected.');
    if (ok) await onDone();
  };

  return (
    <div className="card">
      <div className="card-head">
        <div>
          <h2>{String(d.fullName ?? 'No name')}</h2>
          <span className="faint mono">{item.uid}</span>
        </div>
        <Link to={`/members/${item.uid}`} className="btn small">Member file</Link>
      </div>
      <div className="card-pad stack">
        {flags.length > 0 && (
          <div className="stack" style={{ gap: 8 }} aria-label="Things to check">
            {flags.map((f) => (
              <div key={f.text} className={`flag ${f.level === 'danger' ? 'danger' : f.level === 'info' ? 'ok' : ''}`}>
                <span aria-hidden="true">{f.level === 'danger' ? '⚠' : f.level === 'warn' ? '!' : 'i'}</span>{f.text}
              </div>
            ))}
          </div>
        )}

        <section>
          <h3 className="section-title">Photos ({item.photos.length}) · click a photo to reject it</h3>
          {item.photos.length === 0 ? <p className="muted">No photos.</p> : (
            <div className="photos">
              {item.photos.map((p, i) => (
                <button
                  key={p.path}
                  className={`photo ${rejected.has(p.path) ? 'rejected' : ''}`}
                  aria-pressed={rejected.has(p.path)}
                  aria-label={`Photo ${i + 1}${rejected.has(p.path) ? ', marked rejected' : ''}`}
                  onClick={() => toggle(p.path)}
                >
                  {p.url ? <img src={p.url} alt="" loading="lazy" /> : <span className="faint">Unavailable</span>}
                </button>
              ))}
            </div>
          )}
        </section>

        <section>
          <h3 className="section-title">Documents</h3>
          {item.documents.length === 0 ? <p className="muted">None uploaded.</p> : (
            <div className="chips">
              {item.documents.map((doc) => (
                <span key={doc.type} className="chips" style={{ alignItems: 'center' }}>
                  <Badge tone={DOC_STATUS_TONE[doc.status] ?? 'plain'}>{DOC_LABEL[doc.type] ?? doc.type}: {doc.status.replace('_', ' ')}</Badge>
                  {doc.count > 0 && <Button small busy={busy === `doc-${doc.type}`} onClick={() => void openDocument(doc.type)}>View</Button>}
                </span>
              ))}
            </div>
          )}
          <p className="faint">Document links last 5 minutes and every view is logged. Decide documents on the Documents page.</p>
        </section>

        <ProfileFacts data={d} />
      </div>
      <div className="decision-bar">
        <Button variant="primary" busy={busy === 'approve'} disabled={!!busy || rejected.size > 0} onClick={() => void decide('approve')}
          title={rejected.size > 0 ? 'Some photos are marked rejected. Ask for changes instead.' : undefined}>
          Approve
        </Button>
        <Button variant="warn" busy={busy === 'changes'} disabled={!!busy} onClick={() => void decide('changes')}>
          Ask for changes{rejected.size > 0 ? ` (${rejected.size} photo${rejected.size > 1 ? 's' : ''})` : ''}
        </Button>
        <Button variant="danger" busy={busy === 'reject'} disabled={!!busy} onClick={() => void decide('reject')}>Reject</Button>
      </div>
    </div>
  );
}

function HeldList({ held, onDone }: { held: { uid: string; name: string; reports: number }[]; onDone: () => Promise<void> }) {
  const { busy, run } = useAction();
  return (
    <div className="card">
      <div className="card-head"><h2>On hold</h2><span className="faint">Hidden from discovery until released</span></div>
      <div className="table-wrap">
        <table>
          <thead><tr><th>Member</th><th>Open reports</th><th /></tr></thead>
          <tbody>
            {held.map((h) => (
              <tr key={h.uid}>
                <td><Link to={`/members/${h.uid}`}>{h.name || h.uid}</Link></td>
                <td>{h.reports}</td>
                <td className="actions" style={{ justifyContent: 'flex-end' }}>
                  <Button small busy={busy === h.uid} onClick={async () => {
                    if (await run(h.uid, () => api.releaseHold(h.uid), 'Released. The profile is live again.')) await onDone();
                  }}>Release hold</Button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
