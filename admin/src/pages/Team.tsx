import { useState, type FormEvent } from 'react';
import { api, type Role, type TeamInvite, type TeamMember } from '../api';
import { Icon } from '../components/icons';
import { Badge, Button, ErrorBox, Loading, PageHead, Person, ago, fmtDate, useAction, useLoad, SkTable, useToast } from '../components/ui';
import { ROLES, staffTitle } from '../people';
import { sendPasswordLink, useStaff } from '../session';

type Given = Exclude<Role, 'none'>;

/**
 * Who may sign in here, and as what. Someone new is invited: the role is theirs
 * once they prove the address, with Google or with the link we email.
 */
export function Team() {
  const staff = useStaff();
  const list = useLoad(api.team, []);
  const { busy, run } = useAction();
  const toast = useToast();
  const [email, setEmail] = useState('');
  const [role, setRole] = useState<Given>('reviewer');

  /** The invitation stands even when the email cannot go: they can use Google. */
  const mail = async (to: string) => {
    try {
      await sendPasswordLink(to);
      toast(`We emailed ${to} a link to choose a password.`);
    } catch (e) {
      toast(`${to} is invited, but no email went out. ${(e as Error).message} They can sign in with Google.`, true);
    }
  };
  const add = async (e: FormEvent) => {
    e.preventDefault();
    const to = email.trim().toLowerCase();
    let invited = false;
    if (!await run('add', async () => { invited = (await api.setRole(to, role)).invited; })) return;
    setEmail('');
    if (invited) await mail(to);
    else toast(`${to} is now ${role === 'admin' ? 'an admin' : 'a reviewer'}. They should sign out and in again.`);
    await list.reload();
  };
  const change = async (m: TeamMember, next: Role) => {
    if (!m.email) return;
    if (next === 'none' && !window.confirm(`Remove ${m.email} from the team? They are signed out at once.`)) return;
    if (await run(m.uid, () => api.setRole(m.email!, next), next === 'none' ? 'Removed from the team.' : 'Role changed.')) await list.reload();
  };
  const withdraw = async (i: TeamInvite) => {
    if (await run(i.email, () => api.setRole(i.email, 'none'), 'Invitation taken back.')) await list.reload();
  };

  const invites = list.data?.invites ?? [];
  return (
    <div className="stack">
      <PageHead title="Team" intro="Who can sign in here, and what they may do. Add people by email: they come in with Google or with a password." />
      <div className="roles">
        {ROLES.map((r) => (
          <div key={r.title} className="card role">
            <span className="page-icon"><Icon name={r.icon} /></span>
            <b>{r.title}</b>
            <p>{r.can}</p>
          </div>
        ))}
      </div>
      <form className="card card-pad stack" style={{ gap: 14 }} onSubmit={(e) => void add(e)}>
        <h2>Add someone</h2>
        <div className="actions" style={{ alignItems: 'flex-end', gap: 12 }}>
          <label className="field" style={{ flex: '1 1 260px' }}><span>Their email</span>
            <input className="input" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} placeholder="name@gmail.com" />
          </label>
          <label className="field" style={{ width: 170 }}><span>Role</span>
            <select className="input" value={role} onChange={(e) => setRole(e.target.value as Given)}>
              <option value="reviewer">Reviewer</option>
              <option value="admin">Admin</option>
            </select>
          </label>
          <button type="submit" className="btn primary" disabled={busy === 'add' || !email.trim()}>Add to the team</button>
        </div>
        <p className="faint" style={{ margin: 0 }}>
          If the address is new to us, the role waits 14 days until they prove it is theirs: by signing in with Google, or with the link we email.
          They can also work on the phone: they install the MyQalb app and sign in with this email.
        </p>
      </form>
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={4} rows={4} /></Loading>}
      {list.data && invites.length > 0 && (
        <div className="card">
          <div className="card-head"><h2>Invited, not in yet</h2></div>
          <div className="table-wrap">
            <table>
              <thead><tr><th>Email</th><th>Role</th><th>Invitation</th><th /></tr></thead>
              <tbody>
                {invites.map((i) => {
                  const over = i.expiresAt <= Date.now();
                  return (
                    <tr key={i.email}>
                      <td><Person name={i.email} /></td>
                      <td><Badge tone="gold">{staffTitle(i.role, false)}</Badge></td>
                      <td className="nowrap">{over ? <Badge tone="warn">Ran out</Badge> : `Open until ${fmtDate(i.expiresAt)}`}</td>
                      <td>
                        <div className="actions" style={{ justifyContent: 'flex-end' }}>
                          <Button small disabled={busy !== null} onClick={async () => {
                            // Asking again starts the 14 days afresh.
                            if (await run(i.email, () => api.setRole(i.email, i.role))) { await mail(i.email); await list.reload(); }
                          }}>Send the link again</Button>
                          <Button small variant="danger" busy={busy === i.email} onClick={() => void withdraw(i)}>Take back</Button>
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
      {list.data && (
        <div className="card">
          <div className="card-head"><h2>On the team</h2><span className="faint">{list.data.team.length} {list.data.team.length === 1 ? 'person' : 'people'}</span></div>
          <div className="table-wrap">
            <table>
              <thead><tr><th>Person</th><th>Role</th><th>Changed</th><th /></tr></thead>
              <tbody>
                {list.data.team.map((m) => {
                  const self = m.uid === staff.user.uid;
                  return (
                    <tr key={m.uid}>
                      <td><Person name={m.email ?? m.uid}>{self && <span className="faint">You</span>}</Person></td>
                      <td><Badge tone={m.owner ? 'ok' : m.role === 'admin' ? 'gold' : 'plain'}>{staffTitle(m.role as Given, m.owner)}</Badge></td>
                      <td className="nowrap" data-label="Changed">{ago(m.updatedAt)}</td>
                      <td>
                        {!self && !m.owner && (
                          <div className="actions" style={{ justifyContent: 'flex-end' }}>
                            <Button small busy={busy === m.uid} onClick={() => void change(m, m.role === 'admin' ? 'reviewer' : 'admin')}>
                              Make {m.role === 'admin' ? 'reviewer' : 'admin'}
                            </Button>
                            <Button small variant="danger" disabled={busy === m.uid} onClick={() => void change(m, 'none')}>Remove</Button>
                          </div>
                        )}
                        {m.owner && <div className="faint" style={{ textAlign: 'right' }}>Set in ADMIN_EMAILS</div>}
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
