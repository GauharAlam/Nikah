import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent } from 'react';
import { Link, useNavigate, useParams } from 'react-router';
import { api, type SupportThread } from '../api';
import { useStats } from '../App';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, Sk, SkSplit, ago, fmtTime, useAction, useLoad } from '../components/ui';
import { initial } from '../people';

const TEXT_MAX = 2000;
/** How often an open page asks whether someone wrote. */
const REFRESH_MS = 60000;

/**
 * Members who wrote to the team, the longest wait first. Admins only. The
 * member sees "MyQalb team", never who answered; the audit log keeps that, and
 * each time a conversation is opened.
 */
export function Support() {
  const { uid } = useParams();
  const navigate = useNavigate();
  const list = useLoad(api.supportList, []);
  const stats = useStats();
  const items = list.data?.items ?? [];
  const current = items.find((t) => t.uid === uid) ?? null;

  useEffect(() => {
    const t = setInterval(() => { if (!document.hidden) void list.reload(); }, REFRESH_MS);
    return () => clearInterval(t);
  }, [list.reload]);

  const after = async () => {
    await list.reload();
    void stats.reload();
  };
  const waiting = items.filter((t) => t.waiting).length;

  return (
    <div className="stack">
      <PageHead
        title="Chat with members"
        intro={<>Members write here from the app. They see "MyQalb team", never your name.{waiting > 0 && <> <b>{waiting} waiting.</b></>}</>}
        actions={<Button small busy={list.loading && !!list.data} onClick={() => void after()}>Refresh</Button>}
      />
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkSplit /></Loading>}
      {list.data && items.length === 0 && <div className="card"><Empty title="Nobody has written yet">Messages from members appear here.</Empty></div>}
      {items.length > 0 && (
        <div className="split">
          <div className="card list" role="listbox" aria-label="Conversations">
            {items.map((t) => (
              <button key={t.uid} role="option" aria-selected={t.uid === uid} className={`list-item ${t.uid === uid ? 'selected' : ''}`}
                onClick={() => navigate(`/support/${encodeURIComponent(t.uid)}`)}>
                <span className="list-row">
                  <span className="avatar" aria-hidden="true">{initial(t.name ?? '')}</span>
                  <span style={{ display: 'grid', gap: 2, minWidth: 0 }}>
                    <b>{t.name ?? 'No name yet'}</b>
                    <span className="faint one-line">{t.lastFrom === 'team' ? 'You: ' : ''}{t.lastText}</span>
                    <span className="chips">
                      {t.waiting ? <Badge tone="warn">Waiting {ago(t.waitingSince).replace(' ago', '')}</Badge> : <span className="faint">{ago(t.lastAt)}</span>}
                    </span>
                  </span>
                </span>
              </button>
            ))}
          </div>
          {current
            ? <Thread key={current.uid} thread={current} onChange={after} />
            : <div className="card"><Empty quiet title="Choose a conversation" /></div>}
        </div>
      )}
    </div>
  );
}

function Thread({ thread, onChange }: { thread: SupportThread; onChange: () => Promise<void> }) {
  // Read again only when something was written: each reading is in the audit log.
  const chat = useLoad(() => api.supportThread(thread.uid), [thread.uid, thread.lastAt]);
  const { busy, run } = useAction();
  const [text, setText] = useState('');
  const end = useRef<HTMLDivElement>(null);
  const count = chat.data?.messages.length ?? 0;
  useEffect(() => { end.current?.scrollIntoView({ block: 'nearest' }); }, [count]);

  const send = async (e?: FormEvent) => {
    e?.preventDefault();
    const words = text.trim();
    if (!words || busy) return;
    if (await run('send', () => api.supportReply(thread.uid, words), 'Sent. The member gets a notification.')) {
      setText('');
      await onChange();
    }
  };
  const onKey = (e: KeyboardEvent) => {
    if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) void send();
  };
  const done = async () => {
    if (await run('done', () => api.supportDone(thread.uid), 'Taken off the waiting list.')) await onChange();
  };

  return (
    <section className="card talk" aria-label={`Conversation with ${thread.name ?? 'a member'}`}>
      <div className="card-head">
        <h2>{thread.name ?? 'No name yet'}</h2>
        <div className="actions">
          {thread.waiting && <Button small busy={busy === 'done'} onClick={() => void done()}>No answer needed</Button>}
          <Link className="btn small" to={`/members/${encodeURIComponent(thread.uid)}`}>Open member file</Link>
        </div>
      </div>
      <div className="talk-log">
        {chat.error && <ErrorBox error={chat.error} onRetry={() => void chat.reload()} />}
        {!chat.data && !chat.error && <Loading><div className="sk-stack" style={{ gap: 12 }}><Sk w="55%" h={44} r={14} /><Sk w="40%" h={44} r={14} /></div></Loading>}
        {chat.data?.messages.map((m) => (
          <div key={m.id} className={`talk-msg ${m.from}`}>
            <p>{m.text}</p>
            <small>{m.from === 'team' ? 'MyQalb team · ' : ''}{fmtTime(m.at)}</small>
          </div>
        ))}
        <div ref={end} />
      </div>
      <form className="talk-box" onSubmit={(e) => void send(e)}>
        <label className="field"><span>Your answer</span>
          <textarea className="input" rows={3} maxLength={TEXT_MAX} value={text} onKeyDown={onKey} onChange={(e) => setText(e.target.value)} placeholder="Never ask for a password, an OTP or a UPI PIN." />
        </label>
        <div className="actions">
          <button type="submit" className="btn primary" disabled={busy === 'send' || text.trim() === ''}>Send</button>
          <span className="faint">Ctrl or ⌘ + Enter sends it</span>
        </div>
      </form>
    </section>
  );
}
