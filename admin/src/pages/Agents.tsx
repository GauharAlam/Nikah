import { useEffect, useState, type FormEvent } from 'react';
import { agentMessage, whatsappLink } from '../agents';
import { api, type AgentForm } from '../api';
import { Button, ErrorBox, PageHead, SkPage, SkPanel, useAction, useLoad, useToast } from '../components/ui';

/**
 * Sends the Google Form to people who arrange marriages and want to work with
 * us. They answer at Google: this page keeps only the two links.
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
        intro="People who arrange marriages and want to work with us. Send them the form, read what they wrote, then call them."
        actions={answersUrl ? <a className="btn" href={answersUrl} target="_blank" rel="noreferrer">Read the answers</a> : undefined}
      />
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

function Send({ formUrl }: { formUrl: string }) {
  const toast = useToast();
  const [message, setMessage] = useState(() => agentMessage(formUrl));
  const [phone, setPhone] = useState('');
  const link = whatsappLink(message, phone);
  // Someone who changes the words may take the link out without seeing it.
  const problem = !message.includes(formUrl) ? 'The form link is missing from the message.'
    : !link ? 'Write a mobile number of 10 digits, or leave it empty.' : null;

  const copy = async (text: string, done: string) => {
    try {
      await navigator.clipboard.writeText(text);
      toast(done);
    } catch {
      toast('The browser did not let us copy. Select the text and copy it.', true);
    }
  };

  return (
    <section className="card card-pad stack" style={{ gap: 12 }}>
      <h2>Send the form</h2>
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
