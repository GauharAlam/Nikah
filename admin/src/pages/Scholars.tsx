import { useState, type FormEvent } from 'react';
import { api, type Desk, type Scholar, type ScholarInput } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkTable, fmtDate, useAction, useLoad } from '../components/ui';
import { DESK_LABEL, MADHABS, MADHAB_LABEL, titlesOf } from '../qa';

const blank: ScholarInput = {
  email: '', name: '', title: 'Mufti', madhab: 'hanafi', institution: '', paid: false, trusted: false, active: true,
  about: '', languages: [], showInstitution: false, enrolment: '', barCouncil: '', city: '',
};

/** What members write questions in, offered as ticks. */
const LANGUAGES = ['Hindi', 'Urdu', 'English', 'Arabic', 'Bengali', 'Malayalam', 'Tamil', 'Telugu', 'Kannada', 'Marathi', 'Gujarati'];
const LANGUAGES_MAX = 6;
const ABOUT_MAX = 600;

/**
 * The scholars and legal experts who answer members' questions, for the owner
 * alone. Verify each one first: a scholar's sanad, where they studied ifta, and
 * a call; an advocate's enrolment on their bar council's list. Members see the
 * page written here, never the email or whether they are paid.
 */
export function Scholars() {
  const list = useLoad(api.scholars, []);
  const { busy, run } = useAction();
  const [form, setForm] = useState<ScholarInput>(blank);
  const editing = list.data?.scholars.some((s) => s.email === form.email.trim().toLowerCase()) ?? false;
  const legal = form.madhab === 'legal';
  const set = (change: Partial<ScholarInput>) => setForm({ ...form, ...change });
  const setKind = (madhab: Desk) => set({ madhab, title: titlesOf(madhab).includes(form.title) ? form.title : titlesOf(madhab)[0]! });
  const toggleLanguage = (l: string) => set({
    languages: form.languages.includes(l) ? form.languages.filter((x) => x !== l) : [...form.languages, l],
  });

  const save = async (e: FormEvent) => {
    e.preventDefault();
    const done = editing ? 'Saved.' : `${form.name} can now sign in to this website with ${form.email.trim()} and answer. They should sign out and in again.`;
    if (await run('save', () => api.saveScholar({ ...form, email: form.email.trim(), name: form.name.trim(), institution: form.institution.trim(), about: form.about.trim() }), done)) {
      setForm(blank);
      await list.reload();
    }
  };
  const edit = (s: Scholar) => setForm({
    email: s.email ?? '', name: s.name, title: s.title, madhab: s.madhab, institution: s.institution,
    paid: s.paid, trusted: s.trusted, active: s.active,
    about: s.about, languages: s.languages, showInstitution: s.showInstitution, enrolment: s.enrolment, barCouncil: s.barCouncil, city: s.city,
  });

  return (
    <div className="stack">
      <PageHead
        title="Scholars & legal experts"
        intro="Who answers members' questions. They sign in to this website with Google once, then you add them here. They see only their own questions, never who asked or any member."
      />
      <form className="card card-pad stack" style={{ gap: 12 }} onSubmit={(e) => void save(e)}>
        <div className="chips" style={{ gap: 18 }} role="group" aria-label="Who to add">
          <label className="check"><input type="radio" name="kind" checked={!legal} onChange={() => setKind('hanafi')} /><span>Scholar</span></label>
          <label className="check"><input type="radio" name="kind" checked={legal} onChange={() => setKind('legal')} /><span>Legal expert (advocate)</span></label>
        </div>
        <h2>{editing ? `Change ${form.name}` : legal ? 'Add a legal expert' : 'Add a scholar'}</h2>
        <div className="actions" style={{ alignItems: 'flex-end' }}>
          <label className="field" style={{ flex: '1 1 240px' }}><span>Their Google email</span>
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
          {!legal && <label className="field"><span>Madhab</span>
            <select className="input" value={form.madhab} onChange={(e) => set({ madhab: e.target.value as Desk })}>
              {MADHABS.map((m) => <option key={m} value={m}>{MADHAB_LABEL[m]}</option>)}
            </select>
          </label>}
        </div>
        {legal ? (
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
        ) : (
          <>
            <label className="field"><span>Where they studied ifta</span>
              <input className="input" maxLength={120} value={form.institution} onChange={(e) => set({ institution: e.target.value })} />
            </label>
            <label className="check"><input type="checkbox" checked={form.showInstitution} onChange={(e) => set({ showInstitution: e.target.checked })} />
              <span>They agree to show this on their page</span></label>
          </>
        )}
        <label className="field"><span>About (members read this)</span>
          <textarea className="input" rows={3} maxLength={ABOUT_MAX} value={form.about} onChange={(e) => set({ about: e.target.value })} />
        </label>
        <div className="actions" style={{ alignItems: 'flex-start' }}>
          <label className="field"><span>City</span>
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
          <button type="submit" className="btn primary" disabled={busy === 'save'}>{editing ? 'Save' : legal ? 'Add legal expert' : 'Add scholar'}</button>
          {(form.email || form.name) && <Button variant="ghost" onClick={() => setForm(blank)}>Clear</Button>}
        </div>
      </form>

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
                    <tr key={s.uid}>
                      <td>
                        <b>{s.title} {s.name}</b>
                        <div className="muted">{s.email}{s.madhab === 'legal' ? ` · ${s.barCouncil} ${s.enrolment}` : s.institution ? ` · ${s.institution}` : ''}</div>
                        <div className="chips">
                          {!s.active && <Badge tone="danger">Switched off</Badge>}
                          {s.trusted && <Badge tone="ok">Trusted</Badge>}
                          <Badge>{s.paid ? 'Paid' : 'Volunteer'}</Badge>
                        </div>
                      </td>
                      <td>{DESK_LABEL[s.madhab]}</td>
                      <td>{s.answered}</td>
                      <td className="nowrap">{fmtDate(s.addedAt)}</td>
                      <td><Button small onClick={() => edit(s)}>Change</Button></td>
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
