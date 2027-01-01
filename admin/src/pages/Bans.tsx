import { api } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, SkTable, fmtTime, useAction, useAskReason, useLoad } from '../components/ui';

/**
 * Phone numbers and emails that cannot be used to join again, added when a
 * member is suspended or deleted with the box ticked. Only hints are shown:
 * the server keeps a one-way hash, never the number or email itself.
 */
export function Bans() {
  const list = useLoad(api.bans, []);
  const ask = useAskReason();
  const { busy, run } = useAction();
  const lift = async (id: string, hint: string) => {
    const reason = await ask({ title: `Lift the ban on ${hint}`, body: 'It can be used to join again. Their old account does not come back.', confirm: 'Lift ban' });
    if (reason !== null && await run(id, () => api.unban(id, reason), 'Ban lifted.')) await list.reload();
  };
  return (
    <div className="stack">
      <PageHead
        title="Bans"
        intro="Numbers and emails that cannot be used to join MyQalb again. A profile submitted with one is refused."
        actions={<Button small busy={list.loading && !!list.data} onClick={() => void list.reload()}>Refresh</Button>}
      />
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={4} rows={5} /></Loading>}
      {list.data && (
        <div className="card">
          {list.data.bans.length === 0 ? <Empty title="No bans">Tick the box when suspending or deleting a member to add one.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Number or email</th><th>Why</th><th>When</th><th /></tr></thead>
                <tbody>
                  {list.data.bans.map((b) => (
                    <tr key={b.id}>
                      <td><Badge>{b.kind === 'phone' ? 'Phone' : 'Email'}</Badge> <span className="mono">{b.hint}</span></td>
                      <td>{b.reason}</td>
                      <td className="nowrap faint">{b.at ? fmtTime(b.at) : ''}</td>
                      <td><Button small busy={busy === b.id} onClick={() => void lift(b.id, b.hint)}>Lift</Button></td>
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
