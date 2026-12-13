import { useState, type FormEvent } from 'react';
import { api, type Madhab, type Scholar, type ScholarInput } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkTable, fmtDate, useAction, useLoad } from '../components/ui';
import { MADHABS, MADHAB_LABEL, TITLES } from '../qa';

const blank: ScholarInput = {
  email: '', name: '', title: 'Mufti', madhab: 'hanafi', institution: '', paid: false, trusted: false, active: true,
};

/**
 * The scholars who answer members' questions, for the owner alone. Verify each
 * one first: their sanad, where they studied ifta, and a call. Members see only
 * the name, title and madhab; the institution stays here.
 */
export function Scholars() {
  const list = useLoad(api.scholars, []);
  const { busy, run } = useAction();
  const [form, setForm] = useState<ScholarInput>(blank);
  const editing = list.data?.scholars.some((s) => s.email === form.email.trim().toLowerCase()) ?? false;
  const set = (change: Partial<ScholarInput>) => setForm({ ...form, ...change });

  const save = async (e: FormEvent) => {
    e.preventDefault();
    const done = editing ? 'Saved.' : `${form.name} can now sign in to this website with ${form.email.trim()} and answer. They should sign out and in again.`;
    if (await run('save', () => api.saveScholar({ ...form, email: form.email.trim(), name: form.name.trim(), institution: form.institution.trim() }), done)) {
      setForm(blank);
      await list.reload();
    }
  };
  const edit = (s: Scholar) => setForm({
    email: s.email ?? '', name: s.name, title: s.title, madhab: s.madhab, institution: s.institution,
    paid: s.paid, trusted: s.trusted, active: s.active,
  });

  return (
    <div className="stack">
      <PageHead
        title="Scholars"
        intro="Who answers members' questions. They sign in to this website with Google once, then you add them here. They see only their own questions, never who asked or any member."
      />
      <form className="card card-pad stack" style={{ gap: 12 }} onSubmit={(e) => void save(e)}>
        <h2>{editing ? `Change ${form.name}` : 'Add a scholar'}</h2>
        <div className="actions" style={{ alignItems: 'flex-end' }}>
          <label className="field" style={{ flex: '1 1 240px' }}><span>Their Google email</span>
            <input className="input" type="email" required value={form.email} onChange={(e) => set({ email: e.target.value })} placeholder="name@gmail.com" />
          </label>
          <label className="field"><span>Title</span>
            <select className="input" value={form.title} onChange={(e) => set({ title: e.target.value })}>
              {TITLES.map((t) => <option key={t}>{t}</option>)}
            </select>
          </label>
          <label className="field" style={{ flex: '1 1 200px' }}><span>Name members see</span>
            <input className="input" required maxLength={80} value={form.name} onChange={(e) => set({ name: e.target.value })} />
          </label>
          <label className="field"><span>Madhab</span>
            <select className="input" value={form.madhab} onChange={(e) => set({ madhab: e.target.value as Madhab })}>
              {MADHABS.map((m) => <option key={m} value={m}>{MADHAB_LABEL[m]}</option>)}
            </select>
          </label>
        </div>
        <label className="field"><span>Where they studied ifta (for your records only)</span>
          <input className="input" maxLength={120} value={form.institution} onChange={(e) => set({ institution: e.target.value })} />
        </label>
        <div className="actions">
          <label className="check"><input type="checkbox" checked={form.paid} onChange={(e) => set({ paid: e.target.checked })} /><span>Paid per answer</span></label>
          <label className="check"><input type="checkbox" checked={form.trusted} onChange={(e) => set({ trusted: e.target.checked })} />
            <span>Trusted: answers go out without the team reading them first</span></label>
          <label className="check"><input type="checkbox" checked={form.active} onChange={(e) => set({ active: e.target.checked })} /><span>Can answer</span></label>
        </div>
        <div className="actions">
          <button type="submit" className="btn primary" disabled={busy === 'save'}>{editing ? 'Save' : 'Add scholar'}</button>
          {(form.email || form.name) && <Button variant="ghost" onClick={() => setForm(blank)}>Clear</Button>}
        </div>
      </form>

      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={3} /></Loading>}
      {list.data && (
        <div className="card">
          {list.data.scholars.length === 0 ? <Empty title="No scholars yet">Add the first one above.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Scholar</th><th>Madhab</th><th>Answers</th><th>Since</th><th /></tr></thead>
                <tbody>
                  {list.data.scholars.map((s) => (
                    <tr key={s.uid}>
                      <td>
                        <b>{s.title} {s.name}</b>
                        <div className="muted">{s.email}{s.institution ? ` · ${s.institution}` : ''}</div>
                        <div className="chips">
                          {!s.active && <Badge tone="danger">Switched off</Badge>}
                          {s.trusted && <Badge tone="ok">Trusted</Badge>}
                          <Badge>{s.paid ? 'Paid' : 'Volunteer'}</Badge>
                        </div>
                      </td>
                      <td>{MADHAB_LABEL[s.madhab]}</td>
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
