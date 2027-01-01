import { useState, type FormEvent, type ReactNode } from 'react';
import { api, type Desk, type QaCategory, type TeamQuestion } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SectionTitle, SkCards, ago, useAction, useAskReason, useLoad } from '../components/ui';
import { CATEGORY_LABEL, DECLINE_TEMPLATES, DESKS, DESK_LABEL, categoriesOf } from '../qa';
import { useStaff } from '../session';
import { AnswerView } from './ScholarDesk';

/**
 * Ask a scholar, for the team. New questions are checked before any scholar
 * sees them; a new scholar's answers are read by an admin before members do.
 * Nobody here ever sees who asked.
 */
export function Questions() {
  const staff = useStaff();
  const isAdmin = staff.role === 'admin';
  const queue = useLoad(api.qaQueue, []);
  const { busy, run } = useAction();
  const ask = useAskReason();
  const q = queue.data;

  const accept = async (item: TeamQuestion, change: { category?: QaCategory; madhab?: Desk }) => {
    if (await run(item.id, () => api.qaDecide(item.id, 'accept', undefined, change), 'Sent to be answered.')) await queue.reload();
  };
  const decline = async (item: TeamQuestion) => {
    const reason = await ask({
      title: 'Decline this question', body: 'The member sees this reason. Be kind and say where they can ask instead.',
      templates: DECLINE_TEMPLATES, confirm: 'Decline', tone: 'danger',
    });
    if (reason !== null && await run(item.id, () => api.qaDecide(item.id, 'decline', reason), 'Declined.')) await queue.reload();
  };
  const publish = async (item: TeamQuestion) => {
    if (await run(item.id, () => api.qaCheck(item.id, 'publish'), 'Published. The member was told.')) await queue.reload();
  };
  const sendBack = async (item: TeamQuestion) => {
    const note = await ask({ title: 'Send back to the scholar', label: 'What should change', confirm: 'Send back' });
    if (note !== null && await run(item.id, () => api.qaCheck(item.id, 'return', note), 'Sent back.')) await queue.reload();
  };
  const remove = async (item: TeamQuestion) => {
    const reason = await ask({ title: 'Take this answer down', body: 'Members stop seeing it. The asker still sees their question.', confirm: 'Take down', tone: 'danger' });
    if (reason !== null && await run(item.id, () => api.qaRemove(item.id, reason), 'Taken down.')) await queue.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title="Community questions"
        intro="Members ask about deen and marriage; the scholars, legal experts and relationship advisors the owner added answer. Questions never show who asked."
        actions={<Button small busy={queue.loading && !!q} onClick={() => void queue.reload()}>Refresh</Button>}
      />
      {queue.error && <ErrorBox error={queue.error} onRetry={() => void queue.reload()} />}
      {!q && !queue.error && <Loading><SkCards count={3} /></Loading>}
      {q && (
        <>
          <section className="card desks" aria-label="Being answered now">
            {DESKS.map((m) => <div key={m} className={(q.openByMadhab[m] ?? 0) > 0 ? 'some' : undefined}><span>{DESK_LABEL[m]}</span> <b>{q.openByMadhab[m] ?? 0}</b></div>)}
            <p className="faint">Being answered now, by who answers</p>
          </section>

          <SectionTitle title="New questions" count={q.review.length} />
          {q.review.length === 0 ? <div className="card"><Empty quiet title="Nothing to check" /></div> : q.review.map((item) => (
            <NewQuestion key={item.id} item={item} busy={busy === item.id} onAccept={(c) => void accept(item, c)} onDecline={() => void decline(item)} />
          ))}

          <SectionTitle title="Answers to read" count={q.answered.length} />
          <p className="muted">A new scholar's answers wait here. When you trust a scholar, tick Trusted on the Scholars page and their answers go out at once.</p>
          {q.answered.length === 0 ? <div className="card"><Empty quiet title="No answers waiting" /></div> : q.answered.map((item) => (
            <div key={item.id} className="card card-pad stack" style={{ gap: 10 }}>
              <QuestionHead item={item} />
              {item.answer && <AnswerView answer={item.answer} />}
              {isAdmin ? (
                <div className="actions">
                  <Button variant="primary" small busy={busy === item.id} onClick={() => void publish(item)}>Publish</Button>
                  <Button small onClick={() => void sendBack(item)}>Send back</Button>
                </div>
              ) : <p className="muted">An admin publishes answers.</p>}
            </div>
          ))}

          <SectionTitle title="Reported answers" count={q.reported.length} />
          {q.reported.length === 0 ? <div className="card"><Empty quiet title="No reports" /></div> : q.reported.map((item) => (
            <div key={item.id} className="card card-pad stack" style={{ gap: 10 }}>
              <QuestionHead item={item} extra={<Badge tone="danger">{item.reports} report{item.reports === 1 ? '' : 's'}</Badge>} />
              {item.answer && <AnswerView answer={item.answer} />}
              {isAdmin && <div className="actions"><Button variant="danger" small busy={busy === item.id} onClick={() => void remove(item)}>Take down</Button></div>}
            </div>
          ))}

          {isAdmin && <SeedForm onDone={() => void queue.reload()} />}
        </>
      )}
    </div>
  );
}

function QuestionHead({ item, extra }: { item: TeamQuestion; extra?: ReactNode }) {
  return (
    <div className="stack" style={{ gap: 6 }}>
      <div className="chips">
        <Badge tone="gold">{DESK_LABEL[item.madhab]}</Badge>
        <Badge>{CATEGORY_LABEL[item.category]}</Badge>
        <Badge tone={item.public ? 'info' : 'plain'}>{item.public ? 'Public' : 'Private'}</Badge>
        {item.seeded && <Badge>Added by the team</Badge>}
        {extra}
        <span className="muted">{ago(item.askedAt)}</span>
      </div>
      <div className="asked">{item.text}</div>
    </div>
  );
}

/** Who answers, then a topic they answer. */
function DeskAndTopic({ desk, category, onChange }: { desk: Desk; category: QaCategory; onChange: (desk: Desk, category: QaCategory) => void }) {
  const topics = categoriesOf(desk);
  return (
    <>
      <label className="field"><span>Who answers</span>
        <select className="input" value={desk} onChange={(e) => {
          const next = e.target.value as Desk;
          const its = categoriesOf(next);
          onChange(next, its.includes(category) ? category : its[0]!);
        }}>
          {DESKS.map((m) => <option key={m} value={m}>{DESK_LABEL[m]}</option>)}
        </select>
      </label>
      <label className="field"><span>Topic</span>
        <select className="input" value={category} onChange={(e) => onChange(desk, e.target.value as QaCategory)}>
          {topics.map((c) => <option key={c} value={c}>{CATEGORY_LABEL[c]}</option>)}
        </select>
      </label>
    </>
  );
}

function NewQuestion({ item, busy, onAccept, onDecline }: {
  item: TeamQuestion; busy: boolean; onAccept: (c: { category?: QaCategory; madhab?: Desk }) => void; onDecline: () => void;
}) {
  const [category, setCategory] = useState<QaCategory>(item.category);
  const [desk, setDesk] = useState<Desk>(item.madhab);
  return (
    <div className="card card-pad stack" style={{ gap: 10 }}>
      <QuestionHead item={item} />
      <div className="actions" style={{ alignItems: 'flex-end' }}>
        <DeskAndTopic desk={desk} category={category} onChange={(d, c) => { setDesk(d); setCategory(c); }} />
        <Button variant="primary" busy={busy} onClick={() => onAccept({
          ...(category !== item.category ? { category } : {}), ...(desk !== item.madhab ? { madhab: desk } : {}),
        })}>Send to be answered</Button>
        <Button variant="ghost" onClick={onDecline}>Decline</Button>
      </div>
    </div>
  );
}

/** A common question, asked by the team so the section is not empty on day one. */
function SeedForm({ onDone }: { onDone: () => void }) {
  const { busy, run } = useAction();
  const [text, setText] = useState('');
  const [category, setCategory] = useState<QaCategory>('nikah');
  const [desk, setDesk] = useState<Desk>('hanafi');
  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (await run('seed', () => api.qaSeed(category, desk, text.trim()), 'Added. It is waiting for an answer now.')) {
      setText('');
      onDone();
    }
  };
  return (
    <form className="card card-pad stack" style={{ gap: 12 }} onSubmit={(e) => void submit(e)}>
      <h2>Add a common question</h2>
      <p className="muted">It goes straight to who you choose and is answered in public, so members find answers on day one.</p>
      <label className="field"><span>Question</span>
        <textarea className="input" value={text} required minLength={20} maxLength={1000} onChange={(e) => setText(e.target.value)} />
      </label>
      <div className="actions" style={{ alignItems: 'flex-end' }}>
        <DeskAndTopic desk={desk} category={category} onChange={(d, c) => { setDesk(d); setCategory(c); }} />
        <button type="submit" className="btn primary" disabled={busy === 'seed' || text.trim().length < 20}>Add question</button>
      </div>
    </form>
  );
}
