import { useState, type FormEvent } from 'react';
import { api, type Role, type TeamMember } from '../api';
import { Badge, Button, ErrorBox, Loading, PageHead, ago, useAction, useLoad, SkTable } from '../components/ui';
import { useStaff } from '../session';

const ROLE_TEXT: Record<Exclude<Role, 'none'>, string> = {
  reviewer: 'Reviews profiles, documents and reports. Can hold a profile.',
  admin: 'Everything a reviewer does, plus suspend, delete, give credits, manage the team and change settings.',
};

export function Team() {
  const staff = useStaff();
  const list = useLoad(api.team, []);
  const { busy, run } = useAction();
  const [email, setEmail] = useState('');
  const [role, setRole] = useState<Exclude<Role, 'none'>>('reviewer');

  const add = async (e: FormEvent) => {
    e.preventDefault();
    if (await run('add', () => api.setRole(email.trim(), role), `${email.trim()} is now a ${role}. They should sign out and in again.`)) {
      setEmail('');
      await list.reload();
    }
  };
  const change = async (m: TeamMember, next: Role) => {
    if (!m.email) return;
    if (next === 'none' && !window.confirm(`Remove ${m.email} from the team? They are signed out at once.`)) return;
    if (await run(m.uid, () => api.setRole(m.email!, next), next === 'none' ? 'Removed from the team.' : 'Role changed.')) await list.reload();
  };

  return (
    <div className="stack">
      <PageHead title="Team" intro="People who can sign in here. They must sign in to the app or this website once before you can add them." />
      <form className="card card-pad stack" style={{ gap: 12 }} onSubmit={(e) => void add(e)}>
        <h2>Add someone</h2>
        <div className="actions" style={{ alignItems: 'flex-end' }}>
          <label className="field" style={{ flex: '1 1 260px' }}><span>Their Google email</span>
            <input className="input" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="name@gmail.com" />
          </label>
          <label className="field" style={{ width: 160 }}><span>Role</span>
            <select className="input" value={role} onChange={(e) => setRole(e.target.value as 'admin' | 'reviewer')}>
              <option value="reviewer">Reviewer</option>
              <option value="admin">Admin</option>
            </select>
          </label>
          <button type="submit" className="btn primary" disabled={busy === 'add' || !email.trim()}>Add</button>
        </div>
        <p className="faint" style={{ margin: 0 }}>{ROLE_TEXT[role]}</p>
      </form>
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={4} rows={4} /></Loading>}
      {list.data && (
        <div className="card">
          <div className="table-wrap">
            <table>
              <thead><tr><th>Email</th><th>Role</th><th>Changed</th><th /></tr></thead>
              <tbody>
                {list.data.team.map((m) => {
                  const self = m.uid === staff.user.uid;
                  return (
                    <tr key={m.uid}>
                      <td>{m.email}{self && <span className="faint"> (you)</span>}</td>
                      <td><div className="chips"><Badge tone={m.role === 'admin' ? 'gold' : 'info'}>{m.role}</Badge>{m.owner && <Badge tone="ok">Owner</Badge>}</div></td>
                      <td className="nowrap">{ago(m.updatedAt)}</td>
                      <td>
                        {!self && !m.owner && (
                          <div className="actions" style={{ justifyContent: 'flex-end' }}>
                            <Button small busy={busy === m.uid} onClick={() => void change(m, m.role === 'admin' ? 'reviewer' : 'admin')}>
                              Make {m.role === 'admin' ? 'reviewer' : 'admin'}
                            </Button>
                            <Button small variant="danger" disabled={busy === m.uid} onClick={() => void change(m, 'none')}>Remove</Button>
                          </div>
                        )}
                        {m.owner && <span className="faint">Set in ADMIN_EMAILS</span>}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
}
