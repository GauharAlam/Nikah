import { useEffect, useRef, useState, type FormEvent } from 'react';
import { agentInviteMessage, agentMessage, whatsappLink } from '../agents';
import { api, type Agent, type AgentForm, type AgentInput, type AgentPerson } from '../api';
import {
  Badge, Button, Empty, ErrorBox, Loading, PageHead, Person, SkPage, SkPanel, SkTable, fmtDate, useAction, useAskReason, useLoad, useToast, type Tone,
} from '../components/ui';

/**
 * People who arrange marriages and bring others to us. They are added here by
 * mobile number, and their own page opens in the app when they sign in with it.
 * New ones are found with a Google Form, answered at Google: of that, this page
 * keeps only the two links.
 */
export function Agents() {
  const saved = useLoad(api.agentForm, []);
  const { busy, run } = useAction();
  const [draft, setDraft] = useState<AgentForm>({ formUrl: '', answersUrl: '' });
  useEffect(() => { if (saved.data) setDraft(saved.data); }, [saved.data]);

  if (saved.error && !saved.data) return <ErrorBox error={saved.error} onRetry={() => void saved.reload()} />;
  if (!saved.data) return <SkPage><SkPanel rows={5} /><SkPanel rows={2} /></SkPage>;
  const { formUrl, answersUrl } = saved.data;
  const changed = draft.formUrl.trim() !== formUrl || draft.answersUrl.trim() !== answersUrl;

  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (await run('save', () => api.saveAgentForm(draft), 'The links are saved.')) await saved.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title="Agents"
        intro="People who arrange marriages and bring others to MyQalb. Add one by mobile number: they sign in to the app with it and their own page opens. They never see a member's chats, number or ID."
        actions={answersUrl ? <a className="btn" href={answersUrl} target="_blank" rel="noreferrer">Read the answers</a> : undefined}
      />
      <AgentList />
      {formUrl && <Send key={formUrl} formUrl={formUrl} />}
      <form className="card card-pad stack" style={{ gap: 12 }} onSubmit={(e) => void save(e)}>
        <h2>{formUrl ? 'The form' : 'Add the form first'}</h2>
        {!formUrl && <p className="muted" style={{ margin: 0 }}>Make the Google Form once, then paste its two links here. The steps are in the admin guide, under Agents.</p>}
        <label className="field"><span>Form link, the one people open</span>
          <input className="input" type="url" value={draft.formUrl} placeholder="https://docs.google.com/forms/d/e/…/viewform"
            onChange={(e) => setDraft({ ...draft, formUrl: e.target.value })} />
        </label>
        <label className="field"><span>Answers link, the sheet only the team opens</span>
          <input className="input" type="url" value={draft.answersUrl} placeholder="https://docs.google.com/spreadsheets/d/…"
            onChange={(e) => setDraft({ ...draft, answersUrl: e.target.value })} />
        </label>
        <div className="actions">
          <button type="submit" className="btn primary" disabled={!changed || busy === 'save'}>Save links</button>
          {formUrl && <a className="btn" href={formUrl} target="_blank" rel="noreferrer">Open the form</a>}
        </div>
      </form>
    </div>
  );
}

const blank: AgentInput = { phone: '', name: '', city: '', gender: 'female', note: '', active: true };
const STEP: Record<AgentPerson['step'], [Tone, string]> = {
  filling: ['plain', 'Filling in the form'], checking: ['warn', 'With our team'], live: ['ok', 'Live'], notLive: ['danger', 'Not live'],
};

const tenDigits = (phone: string): string => phone.replace(/\D/g, '').slice(-10);

/** Copies text. A browser may refuse, so the text is always on the page too. */
function useCopy() {
  const toast = useToast();
  return async (text: string, done: string) => {
    try {
      await navigator.clipboard.writeText(text);
      toast(done);
    } catch {
      toast('The browser did not let us copy. Select the text and copy it.', true);
    }
  };
}

/** Everyone who is an agent or was invited, and the form to add or change one. */
function AgentList() {
  const list = useLoad(api.agents, []);
  const { busy, run } = useAction();
  const ask = useAskReason();
  const copy = useCopy();
  const top = useRef<HTMLFormElement>(null);
  const [form, setForm] = useState<AgentInput>(blank);
  /** The one being changed. Their number stays: it is how they sign in. */
  const [editing, setEditing] = useState(false);
  const [invite, setInvite] = useState<{ name: string; phone: string } | null>(null);
  const [open, setOpen] = useState<Agent | null>(null);
  const set = (change: Partial<AgentInput>) => setForm({ ...form, ...change });
  const clear = () => { setForm(blank); setEditing(false); };
  const inputOf = (a: Agent): AgentInput => ({ phone: a.phone, name: a.name, city: a.city, gender: a.gender, note: a.note, active: a.active });

  const save = async (e: FormEvent) => {
    e.preventDefault();
    const sent = { ...form, name: form.name.trim(), city: form.city.trim(), note: form.note.trim() };
    if (!await run('save', () => api.saveAgent(sent), editing ? `${sent.name} is saved.` : `${sent.name} is added. Send them the message below.`)) return;
    if (!editing) setInvite({ name: sent.name, phone: sent.phone.trim() });
    clear();
    await list.reload();
  };
  const turn = async (a: Agent) => {
    const active = !a.active;
    const done = active ? `${a.name} can work again.` : a.invited ? `The invite of ${a.name} is taken back.` : `${a.name} is switched off. You can delete them now.`;
    if (!await run(`turn-${a.phone}`, () => api.saveAgent({ ...inputOf(a), active }), done)) return;
    if (form.phone === a.phone) clear();
    // It was typed by hand, so only the last ten digits are sure to be the same.
    if (invite && tenDigits(invite.phone) === tenDigits(a.phone)) setInvite(null);
    await list.reload();
  };
  const remove = async (a: Agent) => {
    const sure = await ask({
      title: `Delete ${a.name}?`,
      body: 'Their page, points and list are deleted. This cannot be undone. The people they brought keep their profiles.',
      confirm: 'Delete', tone: 'danger', typeToConfirm: 'DELETE', noReason: true,
    });
    if (sure === null) return;
    if (!await run(`delete-${a.uid}`, () => api.deleteAgent(a.uid), `${a.name} is deleted.`)) return;
    if (open?.uid === a.uid) setOpen(null);
    await list.reload();
  };

  const message = invite ? agentInviteMessage(invite) : '';
  return (
    <>
      <form ref={top} className="card card-pad stack" style={{ gap: 12, scrollMarginTop: 90 }} onSubmit={(e) => void save(e)}>
        <h2>{editing ? `Change ${form.name}` : 'Add an agent'}</h2>
        <div className="actions" style={{ alignItems: 'flex-end' }}>
          <label className="field" style={{ flex: '1 1 190px' }}><span>Mobile number they sign in with</span>
            <input className="input" type="tel" required disabled={editing} value={form.phone} placeholder="98765 43210" onChange={(e) => set({ phone: e.target.value })} />
          </label>
          <label className="field" style={{ flex: '1 1 200px' }}><span>Name people see</span>
            <input className="input" required maxLength={80} value={form.name} onChange={(e) => set({ name: e.target.value })} />
          </label>
          <label className="field" style={{ flex: '1 1 150px' }}><span>Agent's city</span>
            <input className="input" required maxLength={60} value={form.city} onChange={(e) => set({ city: e.target.value })} />
          </label>
          <label className="field"><span>Agent is a</span>
            <select className="input" value={form.gender} onChange={(e) => set({ gender: e.target.value as AgentInput['gender'] })}>
              <option value="female">Woman</option>
              <option value="male">Man</option>
            </select>
          </label>
        </div>
        <label className="field"><span>Private note, only the admins see it</span>
          <textarea className="input" rows={2} maxLength={500} value={form.note} placeholder="How you know them, when you called them" onChange={(e) => set({ note: e.target.value })} />
        </label>
        <p className="faint" style={{ margin: 0 }}>Call them first. The number must be their own, and not one that already has a profile on MyQalb.</p>
        <div className="actions">
          <button type="submit" className="btn primary" disabled={busy === 'save'}>{editing ? 'Save' : 'Add agent'}</button>
          {(editing || form.phone || form.name) && <Button variant="ghost" onClick={clear}>{editing ? 'Cancel' : 'Clear'}</Button>}
        </div>
      </form>

      {invite && (
        <div className="card card-pad stack" style={{ gap: 10 }} role="status">
          <h2>Send this to {invite.name}</h2>
          <textarea className="input" rows={9} readOnly value={message} aria-label="Message for the agent" onFocus={(e) => e.target.select()} />
          <div className="actions">
            <a className="btn small primary" href={whatsappLink(message, invite.phone) ?? whatsappLink(message)!} target="_blank" rel="noreferrer">Send to the agent on WhatsApp</a>
            <Button small onClick={() => void copy(message, 'Message copied.')}>Copy</Button>
            <Button small variant="ghost" onClick={() => setInvite(null)}>Close</Button>
          </div>
        </div>
      )}

      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={3} /></Loading>}
      {list.data && (
        <div className="card">
          {list.data.agents.length === 0 ? <Empty title="No agents yet">Add the first one above.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Agent</th><th>People</th><th>Points</th><th>Since</th><th /></tr></thead>
                <tbody>
                  {list.data.agents.map((a) => (
                    <tr key={a.phone}>
                      <td>
                        <b>{a.name}</b>
                        <div className="muted">{a.phone} · {a.city}</div>
                        {a.note && <div className="faint">{a.note}</div>}
                        <div className="chips">
                          {!a.active ? <Badge tone="danger">Switched off</Badge>
                            : a.invited ? <Badge tone="warn">Invited, not signed in yet</Badge> : <Badge tone="ok">Active</Badge>}
                        </div>
                      </td>
                      <td data-label="People">
                        {a.joined} said yes
                        <div className="muted">{a.waiting} waiting · {a.refused} said no</div>
                      </td>
                      <td data-label="Points">{a.points}<div className="muted">{a.live} live for a week</div></td>
                      <td className="nowrap" data-label="Since">{fmtDate(a.addedAt)}</td>
                      <td>
                        <div className="actions">
                          {a.joined > 0 && <Button small onClick={() => setOpen(open?.uid === a.uid ? null : a)}>{open?.uid === a.uid ? 'Hide people' : 'People'}</Button>}
                          <Button small onClick={() => { setForm(inputOf(a)); setEditing(true); top.current?.scrollIntoView({ block: 'start' }); }}>Change</Button>
                          <Button small disabled={busy !== null} onClick={() => void turn(a)}>{a.invited ? 'Take the invite back' : a.active ? 'Switch off' : 'Switch on'}</Button>
                          {a.active && a.invited && <Button small variant="ghost" onClick={() => setInvite(a)}>Show the message</Button>}
                          {!a.active && !a.invited && <Button small variant="danger" disabled={busy !== null} onClick={() => void remove(a)}>Delete</Button>}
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
      {open && <Brought key={open.uid} agent={open} />}
    </>
  );
}

/** Who an agent brought, each with a way to open their file: many odd ones from one agent is worth a look. */
function Brought({ agent }: { agent: Agent }) {
  const list = useLoad(() => api.agentPeople(agent.uid), [agent.uid]);
  return (
    <div className="card">
      <div className="card-head"><h2>Brought by {agent.name}</h2></div>
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={4} rows={3} /></Loading>}
      {list.data && (
        <div className="table-wrap">
          <table>
            <thead><tr><th>Person</th><th>Step</th><th>Said yes</th><th>Points</th></tr></thead>
            <tbody>
              {list.data.people.map((p) => (
                <tr key={p.uid}>
                  <td><Person name={p.name} to={`/members/${p.uid}`}><span className="faint">{p.city}</span></Person></td>
                  <td><Badge tone={STEP[p.step][0]}>{STEP[p.step][1]}</Badge></td>
                  <td className="nowrap" data-label="Said yes">{fmtDate(p.joinedAt)}</td>
                  <td data-label="Points">{p.points}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}

function Send({ formUrl }: { formUrl: string }) {
  const copy = useCopy();
  const [message, setMessage] = useState(() => agentMessage(formUrl));
  const [phone, setPhone] = useState('');
  const link = whatsappLink(message, phone);
  // Someone who changes the words may take the link out without seeing it.
  const problem = !message.includes(formUrl) ? 'The form link is missing from the message.'
    : !link ? 'Write a mobile number of 10 digits, or leave it empty.' : null;

  return (
    <section className="card card-pad stack" style={{ gap: 12 }}>
      <h2>Find new agents: send the form</h2>
      <label className="field"><span>Message</span>
        <textarea className="input" rows={8} value={message} onChange={(e) => setMessage(e.target.value)} />
      </label>
      <label className="field" style={{ maxWidth: 340 }}><span>WhatsApp number (not needed)</span>
        <input className="input" type="tel" value={phone} placeholder="98765 43210" onChange={(e) => setPhone(e.target.value)} />
      </label>
      <p className="muted" style={{ margin: 0 }}>With no number, WhatsApp asks you whom to send it to. The number is not saved.</p>
      <div className="actions">
        {problem ? <button type="button" className="btn primary" disabled>Send on WhatsApp</button>
          : <a className="btn primary" href={link!} target="_blank" rel="noreferrer">Send on WhatsApp</a>}
        <Button onClick={() => void copy(message, 'Message copied.')}>Copy message</Button>
        <Button variant="ghost" onClick={() => void copy(formUrl, 'Link copied.')}>Copy only the link</Button>
        {problem && <span className="form-problem" role="alert">{problem}</span>}
      </div>
    </section>
  );
}
