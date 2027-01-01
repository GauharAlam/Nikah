import { Link } from 'react-router';
import { api } from '../api';
import { Badge, Button, Empty, ErrorBox, Loading, PageHead, fmtDate, fmtTime, useLoad, SkTable } from '../components/ui';

export function Payments() {
  const list = useLoad(api.purchases, []);
  const rows = list.data?.purchases ?? [];
  return (
    <div className="stack">
      <PageHead
        title="Payments"
        intro="The latest 100 purchases, each checked with Google Play before anything was given. Prices and revenue are in Play Console."
        actions={<Button small busy={list.loading} onClick={() => void list.reload()}>Refresh</Button>}
      />
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={8} /></Loading>}
      {list.data && (
        <div className="card">
          {rows.length === 0 ? <Empty title="No purchases yet">They appear here once Play billing is live.</Empty> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>When</th><th>Product</th><th>Member</th><th>State</th><th>Expires</th></tr></thead>
                <tbody>
                  {rows.map((p) => {
                    // A deleted member's id is replaced by a 64-character hash.
                    const deleted = !p.uid || p.uid.length === 64;
                    return (
                      <tr key={p.id}>
                        <td className="nowrap faint">{fmtTime(p.createdAt)}</td>
                        <td><b className="mono">{p.productId}</b><div className="faint">{p.kind} · {p.platform}</div></td>
                        <td>{deleted ? <span className="faint">Deleted account</span> : <Link to={`/members/${p.uid}`} className="mono">{p.uid}</Link>}</td>
                        <td><Badge tone={p.state === 'active' ? 'ok' : p.state === 'refunded' || p.state === 'revoked' ? 'danger' : 'plain'}>{p.state}</Badge></td>
                        <td className="nowrap" data-label="Expires">{p.expiresAt ? fmtDate(p.expiresAt) : '—'}</td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
