import { Fragment, useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router';
import { api, type QueueItem } from '../api';
import { useStats } from '../App';
import { profileFlags } from '../checks';
import { CaptureFacts, EarlierUploads } from '../components/EarlierUploads';
import { ProfileFacts } from '../components/Fields';
import { Icon } from '../components/icons';
import {
  Badge, Button, DOC_LABEL, DOC_STATUS_TONE, Empty, ErrorBox, Loading, PageHead, ageFrom, useAction, useAskReason, useLoad, Person, Sk, SkSplit,
} from '../components/ui';
import { initial } from '../people';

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

  // J / K (or the arrow keys) move through the queue.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (typing(e) || items.length === 0 || !current) return;
      const at = items.findIndex((i) => i.uid === current.uid);
      const step = e.key === 'j' || e.key === 'ArrowDown' ? 1 : e.key === 'k' || e.key === 'ArrowUp' ? -1 : 0;
      if (step === 0) return;
      e.preventDefault();
      const next = items[Math.min(items.length - 1, Math.max(0, at + step))];
      setSelected(next.uid);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [items, current]);

  const after = async () => {
    await queue.reload();
    void stats.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title="Profile reviews"
        intro={<>New profiles and edits wait here. What you approve is exactly what members will see.{items.length > 0 && <> <b>{items.length} waiting.</b></>}</>}
        actions={<Button small busy={queue.loading} onClick={() => void queue.reload()}>Refresh</Button>}
      />
      {queue.error && <ErrorBox error={queue.error} onRetry={() => void queue.reload()} />}
      {!queue.data && !queue.error && <Loading><SkSplit /></Loading>}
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
                  <span className="list-row">
                    <span className="avatar" aria-hidden="true">{initial(String(d.fullName ?? ''))}</span>
                    <span style={{ display: 'grid', gap: 2, minWidth: 0 }}>
                      <b>{String(d.fullName ?? 'No name')}{age !== null ? `, ${age}` : ''}</b>
                      <span className="faint">{[d.homeCity, d.profession].filter(Boolean).join(' · ') || '—'}</span>
                      <span className="chips">
                        {item.isEdit ? <Badge tone="info">Edit</Badge> : <Badge tone="gold">New</Badge>}
                        {item.live ? <Badge tone="warn">Live · not checked</Badge> : null}
                        {item.holdReasons?.length ? <Badge tone="danger">Held</Badge> : null}
                        {d.gender ? <Badge>{d.gender === 'female' ? 'Woman' : 'Man'}</Badge> : null}
                      </span>
                    </span>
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
  const [preview, setPreview] = useState<{ type: string; urls: string[] } | null>(null);
  const ask = useAskReason();
  const { busy, run } = useAction();
  const d = item.draft;
  const flags = useMemo(() => profileFlags(d, { photos: item.photos.length, documents: item.documents, isEdit: item.isEdit }), [item]);

  useEffect(() => { setRejected(new Set()); setPreview(null); }, [item.uid]);

  const toggle = (path: string) => setRejected((r) => {
    const next = new Set(r);
    if (next.has(path)) next.delete(path); else next.add(path);
    return next;
  });

  // Shown beside the profile, so a name and face can be compared with the ID.
  const showUpload = async (type: string, upload?: string | null) => {
    const { urls } = await api.documentUrls(item.uid, type, upload);
    setPreview({ type, urls });
  };
  const openDocument = (type: string) => run(`doc-${type}`, () => showUpload(type));

  const decide = async (decision: 'approve' | 'changes' | 'reject') => {
    let reason: string | undefined;
    if (decision !== 'approve') {
      const answer = await ask({
        title: decision === 'changes' ? 'Ask for changes' : 'Reject this profile',
        body: decision === 'changes'
          ? 'The member sees this message and can fix their profile.'
          : 'The member sees this message. Use it for profiles that should not be on MyQalb.',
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

  // A approves, C asks for changes, R rejects. Never while typing or in a dialog.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (typing(e) || busy || document.querySelector('dialog[open]')) return;
      const k = e.key.toLowerCase();
      if (k === 'a' && rejected.size === 0) { e.preventDefault(); void decide('approve'); }
      if (k === 'c') { e.preventDefault(); void decide('changes'); }
      if (k === 'r') { e.preventDefault(); void decide('reject'); }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  });

  return (
    <div className="card">
      <div className="card-head">
        <div className="person">
          <span className="avatar big" aria-hidden="true">{initial(String(d.fullName ?? ''))}</span>
          <span><h2 style={{ fontSize: 19 }}>{String(d.fullName ?? 'No name')}</h2><span className="faint mono">{item.uid}</span></span>
        </div>
        <Link to={`/members/${item.uid}`} className="btn small">Member file</Link>
      </div>
      <div className="card-pad review-body">
      <div className="stack">
        {item.live && (
          <div className="flag ok" role="note">
            <Icon name="info" /><span>This profile is already live. Approve marks it checked; Ask for changes or Reject takes it down at once.</span>
          </div>
        )}
        {!item.live && (item.holdReasons?.length ?? 0) > 0 && (
          <div className="flag danger" role="note">
            <Icon name="alert" /><span>Held back and hidden from members: {item.holdReasons!.join('; ')}. Approve puts it live.</span>
          </div>
        )}
        {flags.length > 0 && (
          <div className="stack" style={{ gap: 8 }} aria-label="Things to check">
            {flags.map((f) => (
              <div key={f.text} className={`flag ${f.level === 'danger' ? 'danger' : f.level === 'info' ? 'ok' : ''}`}>
                <Icon name={f.level === 'info' ? 'info' : 'alert'} /><span>{f.text}</span>
              </div>
            ))}
          </div>
        )}

        <section>
          <h3 className="section-title">Photos ({item.photos.length}) <span className="faint" style={{ fontWeight: 400 }}>Click one to reject it</span></h3>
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

        <ProfileFacts data={d} />
      </div>

        <aside className="doc-panel" aria-label="Documents">
          <h3 className="section-title" style={{ margin: 0 }}>Documents</h3>
          {item.documents.length === 0 ? <p className="muted" style={{ margin: 0 }}>None uploaded.</p> : (
            <div className="stack" style={{ gap: 8 }}>
              {item.documents.map((doc) => (
                <Fragment key={doc.type}>
                <span className="chips" style={{ alignItems: 'center', justifyContent: 'space-between' }}>
                  <Badge tone={DOC_STATUS_TONE[doc.status] ?? 'plain'}>{DOC_LABEL[doc.type] ?? doc.type}: {doc.status.replace('_', ' ')}</Badge>
                  {doc.count > 0 && <Button small busy={busy === `doc-${doc.type}`} onClick={() => void openDocument(doc.type)}>View</Button>}
                </span>
                <CaptureFacts capture={doc.capture} />
                <EarlierUploads uid={item.uid} type={doc.type} previous={doc.previous} approved={doc.status === 'approved'}
                  onView={(upload) => showUpload(doc.type, upload)} />
                </Fragment>
              ))}
            </div>
          )}
          {!preview && busy?.startsWith('doc-') && <Sk h={340} r={10} />}
          {preview && preview.urls.map((u, i) => (
            <iframe key={u} src={u} title={`${DOC_LABEL[preview.type] ?? preview.type}, page ${i + 1}`} />
          ))}
          {preview && preview.urls.length > 0 && (
            <a className="faint" href={preview.urls[0]} target="_blank" rel="noopener noreferrer">Open in a new tab</a>
          )}
          <p className="faint" style={{ margin: 0 }}>Links last 5 minutes and every view is logged. Decide documents on the Documents page.</p>
        </aside>
      </div>
      <div className="decision-bar">
        <Button variant="primary" busy={busy === 'approve'} disabled={!!busy || rejected.size > 0} onClick={() => void decide('approve')}
          title={rejected.size > 0 ? 'Some photos are marked rejected. Ask for changes instead.' : undefined}>
          Approve <kbd aria-hidden="true">A</kbd>
        </Button>
        <Button variant="warn" busy={busy === 'changes'} disabled={!!busy} onClick={() => void decide('changes')}>
          Ask for changes{rejected.size > 0 ? ` (${rejected.size} photo${rejected.size > 1 ? 's' : ''})` : ''} <kbd aria-hidden="true">C</kbd>
        </Button>
        <Button variant="danger" busy={busy === 'reject'} disabled={!!busy} onClick={() => void decide('reject')}>Reject <kbd aria-hidden="true">R</kbd></Button>
        <span className="spacer" />
        <span className="shortcuts" aria-hidden="true">
          <span><span className="kbd">J</span><span className="kbd">K</span> next / previous</span>
        </span>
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
                <td><Person name={h.name || h.uid} to={`/members/${h.uid}`} /></td>
                <td>{h.reports}</td>
                <td><div className="actions" style={{ justifyContent: 'flex-end' }}>
                  <Button small busy={busy === h.uid} onClick={async () => {
                    if (await run(h.uid, () => api.releaseHold(h.uid), 'Released. The profile is live again.')) await onDone();
                  }}>Release hold</Button>
                </div></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

/** True while the member is typing, so a letter never triggers a decision. */
function typing(e: KeyboardEvent): boolean {
  const el = e.target as HTMLElement | null;
  return e.metaKey || e.ctrlKey || e.altKey || !!el?.closest('input, textarea, select, [contenteditable="true"]');
}
