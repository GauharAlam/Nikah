import { useState, type ReactNode } from 'react';
import { api, type QaAnswer, type QaReference, type ReferenceType, type ScholarQuestion } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkCards, ago, useAction, useLoad } from '../components/ui';
import {
  ANSWER_MAX, CATEGORY_LABEL, DESK_LABEL, REFERENCE_HINT, REFERENCE_LABEL, STATUS_LABEL,
  answerProblem, cleanReferences, isScholarDesk, referenceTypesOf,
} from '../qa';

/**
 * Where a scholar works: open questions of their madhab, and the answers they
 * have given. They never see who asked, nor anything else about members.
 */
export function ScholarDesk() {
  const desk = useLoad(api.scholarDesk, []);
  const { busy, run } = useAction();
  const [writing, setWriting] = useState<string | null>(null);
  const d = desk.data;

  const take = async (q: ScholarQuestion) => {
    if (q.assignedTo === null && !await run(q.id, () => api.scholarClaim(q.id))) return;
    setWriting(q.id);
    await desk.reload();
  };
  const leave = async (q: ScholarQuestion) => {
    if (await run(q.id, () => api.scholarClaim(q.id, true), 'Left for someone else.')) {
      setWriting(null);
      await desk.reload();
    }
  };

  return (
    <div className="stack">
      <PageHead
        title="Questions for you"
        intro={d ? `${d.me.title} ${d.me.name} · ${DESK_LABEL[d.me.madhab]}. You see ${isScholarDesk(d.me.madhab) ? 'questions of your madhab' : d.me.madhab === 'legal' ? 'legal questions' : 'questions for relationship advisors'} only, never who asked.` : undefined}
        actions={<Button small busy={desk.loading && !!d} onClick={() => void desk.reload()}>Refresh</Button>}
      />
      {desk.error && <ErrorBox error={desk.error} onRetry={() => void desk.reload()} />}
      {!d && !desk.error && <Loading><SkCards count={3} /></Loading>}
      {d && (
        <>
          <div className="card card-pad muted">
            {d.me.madhab === 'legal'
              ? 'Every answer needs at least one reference: the Act and section, or the judgment.'
              : d.me.madhab === 'advisor'
              ? 'Answer in simple words, from your training and work. A reference helps, but is not needed. For fiqh or law, ask them to send the question to a scholar or a legal expert.'
              : 'Every answer needs at least one reference: Quran, Hadith, a fiqh book or a Darul Ifta fatwa.'}{' '}
            {d.me.trusted
              ? 'Your answers go to members as soon as you send them.'
              : 'Your answers are read by the team before members see them.'}{' '}
            {d.me.madhab === 'legal'
              ? 'Explain the law in general. Do not advise on one case, offer your services or give your number: the Bar Council does not allow advocates to find work this way.'
              : d.me.madhab === 'advisor'
              ? "Give general guidance, not treatment, and do not offer your services or give your number. If somebody may be in danger, write the women's helpline 181 and the police 112 in your answer."
              : "For someone's own talaq or khula case, ask them to meet a local mufti or Darul Qaza."}
          </div>

          <h2 className="section-title">Open ({d.open.length})</h2>
          {d.open.length === 0 ? <div className="card"><Empty quiet title="No open questions">New ones appear here after the team checks them.</Empty></div> : d.open.map((q) => (
            <div key={q.id} className="card card-pad stack" style={{ gap: 10 }}>
              <QuestionText q={q} />
              {q.returnNote && <div className="error">The team sent this back: {q.returnNote}</div>}
              {writing === q.id ? (
                <AnswerEditor q={q} onSent={async (published) => {
                  setWriting(null);
                  await desk.reload();
                  return published;
                }} onCancel={() => void leave(q)} />
              ) : (
                <div className="actions">
                  <Button variant="primary" small busy={busy === q.id} onClick={() => void take(q)}>
                    {q.assignedTo ? 'Continue answering' : 'Answer this'}
                  </Button>
                </div>
              )}
            </div>
          ))}

          <h2 className="section-title">Your answers ({d.answered.length})</h2>
          {d.answered.length === 0 ? <div className="card"><Empty quiet title="No answers yet" /></div> : d.answered.map((q) => (
            <div key={q.id} className="card card-pad stack" style={{ gap: 10 }}>
              <QuestionText q={q} extra={<Badge tone={q.status === 'published' ? 'ok' : 'plain'}>{STATUS_LABEL[q.status]}</Badge>} />
              {q.answer && <AnswerView answer={q.answer} />}
              {q.status === 'published' && <span className="muted">{q.helpful} found it helpful</span>}
            </div>
          ))}
        </>
      )}
    </div>
  );
}

function QuestionText({ q, extra }: { q: ScholarQuestion; extra?: ReactNode }) {
  return (
    <div className="stack" style={{ gap: 6 }}>
      <div className="chips">
        <Badge tone="gold">{DESK_LABEL[q.madhab]}</Badge>
        <Badge>{CATEGORY_LABEL[q.category]}</Badge>
        {!q.public && <Badge>Private: only the asker reads the answer</Badge>}
        {extra}
        <span className="muted">{ago(q.askedAt)}</span>
      </div>
      <div style={{ whiteSpace: 'pre-wrap', fontWeight: 600 }}>{q.text}</div>
    </div>
  );
}

/** An answer with its references, as members will read it. */
export function AnswerView({ answer }: { answer: QaAnswer }) {
  return (
    <div className="stack" style={{ gap: 8 }}>
      <div className="muted">{answer.title} {answer.name}{answer.madhab ? ` · ${DESK_LABEL[answer.madhab]}` : ''}</div>
      <div style={{ whiteSpace: 'pre-wrap' }}>{answer.body}</div>
      {answer.references.length > 0 && (
        <div>
          <b>References</b>
          <ol style={{ margin: '6px 0 0', paddingLeft: 20 }}>
            {answer.references.map((r, i) => <li key={i}>{REFERENCE_LABEL[r.type]}: {r.source}, {r.detail}</li>)}
          </ol>
        </div>
      )}
    </div>
  );
}

const emptyRef = (type: ReferenceType = 'quran'): QaReference => ({ type, source: '', detail: '' });

function AnswerEditor({ q, onSent, onCancel }: {
  q: ScholarQuestion; onSent: (published: boolean) => Promise<boolean>; onCancel: () => void;
}) {
  const { busy, run } = useAction();
  const [body, setBody] = useState(q.draft?.body ?? '');
  const [refs, setRefs] = useState<QaReference[]>(q.draft?.references.length ? q.draft.references : [emptyRef(referenceTypesOf(q.madhab)[0])]);
  const [tried, setTried] = useState(false);
  const problem = answerProblem(body, refs, q.madhab);
  const setRef = (i: number, change: Partial<QaReference>) => setRefs(refs.map((r, j) => (j === i ? { ...r, ...change } : r)));

  const send = async () => {
    setTried(true);
    if (problem) return;
    let published = false;
    const ok = await run('send', async () => {
      published = (await api.scholarAnswer(q.id, body.trim(), cleanReferences(refs))).published;
    });
    if (ok) await onSent(published);
  };

  return (
    <div className="stack" style={{ gap: 12 }}>
      <label className="field"><span>Your answer</span>
        <textarea className="input" style={{ minHeight: 180 }} value={body} maxLength={ANSWER_MAX} onChange={(e) => setBody(e.target.value)} />
      </label>
      <div className="stack" style={{ gap: 8 }}>
        <b>{q.madhab === 'advisor' ? 'References, if you have any' : 'References'}</b>
        {refs.map((r, i) => (
          <div key={i} className="actions" style={{ alignItems: 'flex-end' }}>
            <label className="field"><span>Kind</span>
              <select className="input" value={r.type} onChange={(e) => setRef(i, { type: e.target.value as ReferenceType })}>
                {referenceTypesOf(q.madhab).map((t) => <option key={t} value={t}>{REFERENCE_LABEL[t]}</option>)}
              </select>
            </label>
            <label className="field" style={{ flex: '1 1 200px' }}><span>Source</span>
              <input className="input" value={r.source} maxLength={120} placeholder={REFERENCE_HINT[r.type][0]} onChange={(e) => setRef(i, { source: e.target.value })} />
            </label>
            <label className="field" style={{ flex: '1 1 200px' }}><span>Where</span>
              <input className="input" value={r.detail} maxLength={200} placeholder={REFERENCE_HINT[r.type][1]} onChange={(e) => setRef(i, { detail: e.target.value })} />
            </label>
            {refs.length > 1 && <Button small variant="ghost" aria-label="Remove this reference" onClick={() => setRefs(refs.filter((_, j) => j !== i))}>Remove</Button>}
          </div>
        ))}
        {refs.length < 10 && <div><Button small onClick={() => setRefs([...refs, emptyRef(refs[refs.length - 1]?.type)])}>Add a reference</Button></div>}
      </div>
      {tried && problem && <div className="error">{problem}</div>}
      <div className="actions">
        <Button variant="primary" busy={busy === 'send'} onClick={() => void send()}>Send answer</Button>
        <Button variant="ghost" onClick={onCancel}>Leave it for someone else</Button>
      </div>
    </div>
  );
}
