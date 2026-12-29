import { useRef, useState, type FormEvent } from 'react';
import { api, type Desk, type Scholar, type ScholarInput, type Study, type Work } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkTable, fmtDate, useAction, useAskReason, useLoad, useToast } from '../components/ui';
import {
  DESK_LABEL, MADHABS, MADHAB_LABEL, STUDIES_MAX, WORK_MAX, cleanStudies, cleanWork, coursesOf, emptyStudy, emptyWork, inviteMessage, isScholarDesk,
  studiesOf, studiesProblem, titlesOf, workProblem,
} from '../qa';

const blank: ScholarInput = {
  email: '', name: '', title: 'Mufti', madhab: 'hanafi', institution: '', paid: false, trusted: false, active: true,
  studies: [], work: [], about: '', languages: [], showInstitution: false, enrolment: '', barCouncil: '', city: '',
};

/** What members write questions in, offered as ticks. */
const LANGUAGES = ['Hindi', 'Urdu', 'English', 'Arabic', 'Bengali', 'Malayalam', 'Tamil', 'Telugu', 'Kannada', 'Marathi', 'Gujarati'];
const LANGUAGES_MAX = 6;
const ABOUT_MAX = 600;

/** The three kinds of people who answer. Members see them on separate lists. */
const KINDS: { desk: Desk; label: string; noun: string; eg: { study: string; place: string; role: string; at: string } }[] = [
  { desk: 'hanafi', label: 'Scholar', noun: 'scholar', eg: { study: 'Ifta (Mufti course)', place: 'Darul Uloom Deoband', role: 'Imam', at: 'Jama Masjid, Delhi' } },
  { desk: 'legal', label: 'Legal expert (advocate)', noun: 'legal expert', eg: { study: 'LLB', place: 'Aligarh Muslim University', role: '', at: '' } },
  { desk: 'advisor', label: 'Relationship advisor', noun: 'relationship advisor', eg: { study: 'MA Psychology', place: 'Jamia Millia Islamia', role: 'Family counsellor', at: 'City Counselling Centre' } },
];

/** An empty box is an unknown year. */
const yearOf = (v: string): number | null => (v === '' ? null : Number(v));

/**
 * The scholars, legal experts and relationship advisors who answer members'
 * questions, for the owner alone. Verify each one first: a scholar's sanad,
 * where they studied ifta, and a call; an advocate's enrolment on their bar
 * council's list; an advisor's degree or certificate. Members see the page
 * written here, never the email or whether they are paid.
 */
export function Scholars() {
  const list = useLoad(api.scholars, []);
  const { busy, run } = useAction();
  const toast = useToast();
  const top = useRef<HTMLFormElement>(null);
  const ask = useAskReason();
  const [form, setForm] = useState<ScholarInput>(blank);
  /** The person added just now, whose invite message is shown until the next one. */
  const [added, setAdded] = useState<{ name: string; message: string } | null>(null);
  const editing = list.data?.scholars.some((s) => s.email === form.email.trim().toLowerCase()) ?? false;
  const legal = form.madhab === 'legal';
  const kind = KINDS.find((k) => k.desk === form.madhab) ?? KINDS[0]!;
  const set = (change: Partial<ScholarInput>) => setForm({ ...form, ...change });
  const setKind = (madhab: Desk) => set({ madhab, title: titlesOf(madhab).includes(form.title) ? form.title : titlesOf(madhab)[0]! });
  const toggleLanguage = (l: string) => set({
    languages: form.languages.includes(l) ? form.languages.filter((x) => x !== l) : [...form.languages, l],
  });

  // Always one row to write in, so what is asked shows at once.
  const studies = form.studies.length > 0 ? form.studies : [emptyStudy];
  const setStudy = (i: number, change: Partial<Study>) => set({ studies: studies.map((r, j) => (j === i ? { ...r, ...change } : r)) });
  const written = cleanStudies(form.studies);
  const studyProblem = studiesProblem(form.studies)
    ?? (form.madhab === 'advisor' && form.name !== '' && written.length === 0 ? 'Write what they studied. It is what our team checks for an advisor.' : null);

  const work = form.work.length > 0 ? form.work : [emptyWork];
  const setWork = (i: number, change: Partial<Work>) => set({ work: work.map((r, j) => (j === i ? { ...r, ...change } : r)) });
  const worked = legal ? [] : cleanWork(form.work);
  const workWrong = legal ? null : workProblem(form.work);
  const problem = studyProblem ?? workWrong;

  const save = async (e: FormEvent) => {
    e.preventDefault();
    if (problem) return toast(`Not saved. ${problem}`, true);
    const isNew = !editing && form.active;
    const done = editing ? `${form.name.trim()} is saved${form.active ? '' : ' and switched off'}.` : `${form.name} is added. Send them the invite message.`;
    if (await run('save', () => api.saveScholar({ ...form, email: form.email.trim(), name: form.name.trim(), studies: written, work: worked, institution: written.length > 0 ? form.institution.trim() : '', about: form.about.trim() }), done)) {
      const message = inviteMessage({ ...form, name: form.name.trim(), email: form.email.trim() });
      setAdded(isNew ? { name: `${form.title} ${form.name.trim()}`, message } : null);
      if (isNew) await copy(message);
      setForm(blank);
      await list.reload();
    }
  };
  /** Copies [message]. A browser may refuse, so the text is always on the page or one press away. */
  const copy = async (message: string) => {
    try {
      await navigator.clipboard.writeText(message);
      toast('Invite message copied. Send it to them on WhatsApp or by email.');
    } catch {
      toast('The browser did not let us copy. Select the message and copy it.', true);
    }
  };
  const invite = async (s: Scholar) => {
    const message = inviteMessage({ ...s, email: s.email ?? '' });
    setAdded({ name: `${s.title} ${s.name}`, message });
    await copy(message);
  };
  const remove = async (s: Scholar) => {
    const sure = await ask({
      title: `Delete ${s.title} ${s.name}?`,
      body: 'Their page, email, studies and work are deleted. This cannot be undone. Answers members can already read stay, with their name. If they have an account in the app, it stays too.',
      confirm: 'Delete', tone: 'danger', typeToConfirm: 'DELETE', noReason: true,
    });
    if (sure === null) return;
    if (await run(`delete-${s.uid}`, () => api.deleteScholar(s.uid), `${s.name} is deleted.`)) {
      if (form.email === s.email) setForm(blank);
      await list.reload();
    }
  };
  const formOf = (s: Scholar): ScholarInput => ({
    email: s.email ?? '', name: s.name, title: s.title, madhab: s.madhab, institution: s.institution,
    paid: s.paid, trusted: s.trusted, active: s.active, studies: s.studies ?? [], work: s.work ?? [],
    about: s.about, languages: s.languages, showInstitution: s.showInstitution, enrolment: s.enrolment, barCouncil: s.barCouncil, city: s.city,
  });
  const edit = (s: Scholar) => {
    setForm({ ...formOf(s), studies: studiesOf(s) });
    top.current?.scrollIntoView({ block: 'start' });
  };
  /** On or off from the list, with everything else as it was saved. */
  const turn = async (s: Scholar) => {
    const active = !s.active;
    const done = active ? `${s.name} can answer again.` : s.invited ? `The invite of ${s.name} is taken back.` : `${s.name} is switched off. You can delete them now.`;
    if (await run(`turn-${s.uid || s.email}`, () => api.saveScholar({ ...formOf(s), active }), done)) {
      if (form.email === s.email) setForm(blank);
      await list.reload();
    }
  };

  return (
    <div className="stack">
      <PageHead
        title="Scholars & experts"
        intro="Who answers members' questions. Add them here with their email. They download the app, sign in with that email, and their own page opens. They see only their own questions, never who asked or any member."
      />
      <form ref={top} className="card card-pad stack" style={{ gap: 12, scrollMarginTop: 90 }} onSubmit={(e) => void save(e)}>
        <div className="chips" style={{ gap: 18 }} role="group" aria-label="Who to add">
          {KINDS.map((k) => (
            <label key={k.desk} className="check">
              <input type="radio" name="kind" checked={k === kind} onChange={() => setKind(k.desk)} /><span>{k.label}</span>
            </label>
          ))}
        </div>
        <h2>{editing ? `Change ${form.name}` : `Add a ${kind.noun}`}</h2>
        <div className="actions" style={{ alignItems: 'flex-end' }}>
          <label className="field" style={{ flex: '1 1 240px' }}><span>Their email (Google account)</span>
            <input className="input" type="email" required value={form.email} onChange={(e) => set({ email: e.target.value })} placeholder="name@gmail.com" />
          </label>
          <label className="field"><span>Title</span>
            <select className="input" value={form.title} onChange={(e) => set({ title: e.target.value })}>
              {titlesOf(form.madhab).map((t) => <option key={t}>{t}</option>)}
            </select>
          </label>
          <label className="field" style={{ flex: '1 1 200px' }}><span>Name members see</span>
            <input className="input" required maxLength={80} value={form.name} onChange={(e) => set({ name: e.target.value })} />
          </label>
          {isScholarDesk(form.madhab) && <label className="field"><span>Madhab</span>
            <select className="input" value={form.madhab} onChange={(e) => set({ madhab: e.target.value as Desk })}>
              {MADHABS.map((m) => <option key={m} value={m}>{MADHAB_LABEL[m]}</option>)}
            </select>
          </label>}
        </div>
        {legal && (
          <>
            <div className="actions" style={{ alignItems: 'flex-end' }}>
              <label className="field"><span>Enrolment number</span>
                <input className="input" required maxLength={40} value={form.enrolment} placeholder="D/1234/2015" onChange={(e) => set({ enrolment: e.target.value })} />
              </label>
              <label className="field" style={{ flex: '1 1 220px' }}><span>Bar council</span>
                <input className="input" required maxLength={80} value={form.barCouncil} placeholder="Bar Council of Delhi" onChange={(e) => set({ barCouncil: e.target.value })} />
              </label>
            </div>
            <p className="muted">Check the number on the bar council's own list first. Advocates may not advertise (Bar Council of India, Rule 36), so their page has no ranking, fees or contact. Do not write praise, results or an office address in About.</p>
          </>
        )}
        <fieldset className="field" style={{ border: 0, margin: 0, padding: 0 }}><legend><span>What they studied, the highest first</span></legend>
          <datalist id="courses">{coursesOf(form.madhab).map((c) => <option key={c} value={c} />)}</datalist>
          <div className="stack" style={{ gap: 8 }}>
            {studies.map((r, i) => (
              <div key={i} className="actions">
                <input className="input" style={{ flex: '1 1 200px' }} list="courses" maxLength={120} aria-label={`Study ${i + 1}: what`}
                  placeholder={`What, e.g. ${kind.eg.study}`} value={r.course} onChange={(e) => setStudy(i, { course: e.target.value })} />
                <input className="input" style={{ flex: '2 1 240px' }} maxLength={120} aria-label={`Study ${i + 1}: where`}
                  placeholder={`Where, e.g. ${kind.eg.place}`} value={r.place} onChange={(e) => setStudy(i, { place: e.target.value })} />
                <input className="input" style={{ flex: '0 1 110px' }} type="number" aria-label={`Study ${i + 1}: year finished`}
                  placeholder="Year" value={r.year ?? ''} onChange={(e) => setStudy(i, { year: yearOf(e.target.value) })} />
                <Button small variant="ghost" onClick={() => set({ studies: studies.filter((_, j) => j !== i) })}>Remove</Button>
              </div>
            ))}
          </div>
        </fieldset>
        {studies.length < STUDIES_MAX && <div className="actions"><Button small onClick={() => set({ studies: [...studies, emptyStudy] })}>Add another study</Button></div>}
        {studyProblem && <p className="form-problem">{studyProblem}</p>}
        {!legal && (
          <>
            <fieldset className="field" style={{ border: 0, margin: 0, padding: 0 }}><legend><span>Where they work or worked, the newest first</span></legend>
              <div className="stack" style={{ gap: 8 }}>
                {work.map((r, i) => (
                  <div key={i} className="actions">
                    <input className="input" style={{ flex: '1 1 200px' }} maxLength={120} aria-label={`Work ${i + 1}: what`}
                      placeholder={`What, e.g. ${kind.eg.role}`} value={r.role} onChange={(e) => setWork(i, { role: e.target.value })} />
                    <input className="input" style={{ flex: '2 1 240px' }} maxLength={120} aria-label={`Work ${i + 1}: where`}
                      placeholder={`Where, e.g. ${kind.eg.at}`} value={r.place} onChange={(e) => setWork(i, { place: e.target.value })} />
                    <input className="input" style={{ flex: '0 1 110px' }} type="number" aria-label={`Work ${i + 1}: year started`}
                      placeholder="From" value={r.from ?? ''} onChange={(e) => setWork(i, { from: yearOf(e.target.value) })} />
                    <input className="input" style={{ flex: '0 1 110px' }} type="number" aria-label={`Work ${i + 1}: year ended, empty if they are still there`}
                      placeholder="To" value={r.to ?? ''} onChange={(e) => setWork(i, { to: yearOf(e.target.value) })} />
                    <Button small variant="ghost" onClick={() => set({ work: work.filter((_, j) => j !== i) })}>Remove</Button>
                  </div>
                ))}
              </div>
            </fieldset>
            <p className="muted">Leave To empty if they are still there. Write no house address.</p>
            {work.length < WORK_MAX && <div className="actions"><Button small onClick={() => set({ work: [...work, emptyWork] })}>Add another work</Button></div>}
            {workWrong && <p className="form-problem">{workWrong}</p>}
          </>
        )}
        <label className="check"><input type="checkbox" checked={form.showInstitution} onChange={(e) => set({ showInstitution: e.target.checked })} />
          <span>They agree to show {legal ? 'their studies' : 'their studies and work'} on their page</span></label>
        {written.length + worked.length > 0 && !form.showInstitution && <p className="muted">Members will not see these until this is ticked.</p>}
        <label className="field"><span>About (members read this)</span>
          <textarea className="input" rows={3} maxLength={ABOUT_MAX} value={form.about} onChange={(e) => set({ about: e.target.value })} />
        </label>
        <div className="actions" style={{ alignItems: 'flex-start' }}>
          <label className="field"><span>City (members see it)</span>
            <input className="input" maxLength={60} value={form.city} onChange={(e) => set({ city: e.target.value })} />
          </label>
          <fieldset className="field" style={{ border: 0, margin: 0, padding: 0, flex: '1 1 300px' }}><legend><span>Languages, up to {LANGUAGES_MAX}</span></legend>
            <div className="chips" style={{ gap: '6px 16px' }}>
              {[...new Set([...LANGUAGES, ...form.languages])].map((l) => {
                const on = form.languages.includes(l);
                return (
                  <label key={l} className="check">
                    <input type="checkbox" checked={on} disabled={!on && form.languages.length >= LANGUAGES_MAX} onChange={() => toggleLanguage(l)} /><span>{l}</span>
                  </label>
                );
              })}
            </div>
          </fieldset>
        </div>
        <div className="actions">
          <label className="check"><input type="checkbox" checked={form.paid} onChange={(e) => set({ paid: e.target.checked })} /><span>Paid per answer</span></label>
          <label className="check"><input type="checkbox" checked={form.trusted} onChange={(e) => set({ trusted: e.target.checked })} />
            <span>Trusted: answers go out without the team reading them first</span></label>
          <label className="check"><input type="checkbox" checked={form.active} onChange={(e) => set({ active: e.target.checked })} /><span>Can answer</span></label>
        </div>
        <div className="actions">
          <button type="submit" className="btn primary" disabled={busy === 'save'}>{editing ? 'Save' : `Add ${kind.noun} and copy the invite`}</button>
          {(form.email || form.name) && <Button variant="ghost" onClick={() => setForm(blank)}>Clear</Button>}
          {problem && <span className="form-problem" role="alert">Cannot save yet. {problem}</span>}
        </div>
      </form>

      {added && (
        <div className="card card-pad stack" style={{ gap: 10 }} role="status">
          <h2>Send this to {added.name}</h2>
          <textarea className="input" rows={8} readOnly value={added.message} aria-label="Invite message" onFocus={(e) => e.target.select()} />
          <div className="actions">
            <Button small variant="primary" onClick={() => void copy(added.message)}>Copy</Button>
            <Button small variant="ghost" onClick={() => setAdded(null)}>Close</Button>
          </div>
        </div>
      )}

      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={3} /></Loading>}
      {list.data && (
        <div className="card">
          {list.data.scholars.length === 0 ? <Empty title="Nobody here yet">Add the first one above.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Name</th><th>Answers as</th><th>Answers</th><th>Since</th><th /></tr></thead>
                <tbody>
                  {list.data.scholars.map((s) => (
                    <tr key={s.uid || s.email}>
                      <td>
                        <b>{s.title} {s.name}</b>
                        <div className="muted">{s.email}{s.madhab === 'legal' ? ` · ${s.barCouncil} ${s.enrolment}` : s.institution ? ` · ${s.institution}` : ''}</div>
                        <div className="chips">
                          {!s.active ? <Badge tone="danger">Switched off</Badge>
                            : s.invited ? <Badge tone="warn">Invited, not signed in yet</Badge> : <Badge tone="ok">Active</Badge>}
                          {s.trusted && <Badge tone="ok">Trusted</Badge>}
                          <Badge>{s.paid ? 'Paid' : 'Volunteer'}</Badge>
                        </div>
                      </td>
                      <td>{DESK_LABEL[s.madhab]}</td>
                      <td>{s.answered}</td>
                      <td className="nowrap">{fmtDate(s.addedAt)}</td>
                      <td>
                        <div className="actions">
                          <Button small onClick={() => edit(s)}>Change</Button>
                          {s.email && <Button small disabled={busy !== null} onClick={() => void turn(s)}>{s.invited ? 'Take the invite back' : s.active ? 'Switch off' : 'Switch on'}</Button>}
                          {s.active && s.invited && <Button small variant="ghost" onClick={() => void invite(s)}>Copy invite</Button>}
                          {!s.active && !s.invited && <Button small variant="danger" disabled={busy !== null} onClick={() => void remove(s)}>Delete</Button>}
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
    </div>
  );
}
