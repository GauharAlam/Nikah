import { useState } from 'react';
import { api, type Audience } from '../api';
import { Lattice } from '../components/icons';
import { Badge, Button, Empty, ErrorBox, PageHead, SectionTitle, SkTable, fmtTime, useAction, useLoad } from '../components/ui';

const LINKS: [string, string][] = [
  ['/notifications', 'Their notifications'], ['/home/discovery', 'Today’s profiles'], ['/home/proposals', 'Proposals'],
  ['/home/matches', 'Matches'], ['/home/premium', 'Premium'], ['/invite', 'Refer and earn'], ['/profile/edit', 'Edit profile'],
];

const clock = new Intl.DateTimeFormat('en-IN', { hour: 'numeric', minute: '2-digit', hour12: false });
const day = new Intl.DateTimeFormat('en-IN', { weekday: 'long', day: 'numeric', month: 'long' });

/** Who an audience is, in words. */
export function audienceText(a: Audience): string {
  const who = a.gender === 'female' ? 'Women' : a.gender === 'male' ? 'Men' : 'Everyone';
  return `${who}${a.city ? ` in ${a.city}` : ''}${a.premium ? ', Premium only' : ''}`;
}

/**
 * A notification to many live members at once: a new feature, Ramadan
 * timings, a safety warning. Count first, then send. At most two a day.
 */
export function Announcements() {
  const past = useLoad(api.announcements, []);
  const { busy, run } = useAction();
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [audience, setAudience] = useState<Audience>({});
  const [link, setLink] = useState('/notifications');
  const [count, setCount] = useState<number | null>(null);
  const change = (a: Audience) => { setAudience(a); setCount(null); };

  const preview = () => run('count', async () => setCount((await api.announce({ audience, deepLink: link, dryRun: true })).count));
  const send = async () => {
    if (count === null) return;
    if (!window.confirm(`Send "${title}" to ${count} member${count === 1 ? '' : 's'}? It cannot be taken back.`)) return;
    if (await run('send', () => api.announce({ title, body, audience, deepLink: link }), 'Sent.')) {
      setTitle(''); setBody(''); setCount(null);
      await past.reload();
    }
  };

  return (
    <div className="stack">
      <PageHead title="Announcements" intro="A notification to live members. It arrives as a push and stays in their notifications. Members who turned off suggestions get it in the app only." />
      <div className="with-rail">
      <div className="card card-pad stack" style={{ gap: 16 }}>
        <label className="field"><span>Title (up to 60)</span>
          <input className="input" value={title} maxLength={60} onChange={(e) => setTitle(e.target.value)} placeholder="Ramadan Mubarak from MyQalb" />
        </label>
        <label className="field"><span>Message (up to 300)</span>
          <textarea className="input" value={body} maxLength={300} onChange={(e) => setBody(e.target.value)} />
        </label>
        <div className="actions" style={{ alignItems: 'flex-end', gap: 12 }}>
          <label className="field"><span>Who</span>
            <select className="input" value={audience.gender ?? ''} onChange={(e) => change({ ...audience, gender: (e.target.value || undefined) as Audience['gender'] })}>
              <option value="">Everyone</option><option value="female">Women</option><option value="male">Men</option>
            </select>
          </label>
          <label className="field"><span>Home city (optional)</span>
            <input className="input" value={audience.city ?? ''} onChange={(e) => change({ ...audience, city: e.target.value || undefined })} placeholder="Lucknow" />
          </label>
          <label className="check in-row">
            <input type="checkbox" checked={audience.premium === true} onChange={(e) => change({ ...audience, premium: e.target.checked || undefined })} />
            <span>Premium only</span>
          </label>
          <label className="field"><span>Opens</span>
            <select className="input" value={link} onChange={(e) => setLink(e.target.value)}>
              {LINKS.map(([k, l]) => <option key={k} value={k}>{l}</option>)}
            </select>
          </label>
        </div>
        <div className="actions">
          <Button busy={busy === 'count'} onClick={() => void preview()}>Count who gets it</Button>
          {count !== null && <span><b>{count}</b> member{count === 1 ? '' : 's'}: {audienceText(audience)}</span>}
          <Button variant="primary" busy={busy === 'send'} disabled={count === null || count === 0 || !title.trim() || !body.trim()} onClick={() => void send()}>Send</Button>
        </div>
      </div>
      <div className="stack" style={{ gap: 10 }}>
        <div className="phone" aria-label="How it looks on a phone">
          <Lattice />
          <div className="phone-clock" aria-hidden="true">{clock.format(new Date())}<small>{day.format(new Date())}</small></div>
          <div className="push">
            <img src="/logo.png" alt="" />
            <small>MyQalb, now</small>
            <b>{title.trim() || 'Your title'}</b>
            <span>{body.trim() || 'Your message shows here as you type.'}</span>
          </div>
        </div>
        <p className="faint" style={{ margin: 0 }}>Long messages are cut short on the lock screen and shown in full in the app.</p>
      </div>
      </div>

      <SectionTitle title="Sent" count={past.data?.announcements.length} />
      {past.error && <ErrorBox error={past.error} onRetry={() => void past.reload()} />}
      {!past.data && !past.error && <SkTable cols={3} rows={3} />}
      {past.data && (
        <div className="card">
          {past.data.announcements.length === 0 ? <Empty title="None yet" /> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>When</th><th>What</th><th>To</th></tr></thead>
                <tbody>
                  {past.data.announcements.map((a) => (
                    <tr key={a.id}>
                      <td className="nowrap faint">{a.at ? fmtTime(a.at) : ''}</td>
                      <td><b>{a.title}</b><div className="faint">{a.body}</div></td>
                      <td>{audienceText(a.audience)}<div><Badge>{a.sent} sent</Badge></div></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          <p className="faint card-pad" style={{ margin: 0 }}>At most {past.data.perDay} a day.</p>
        </div>
      )}
    </div>
  );
}
