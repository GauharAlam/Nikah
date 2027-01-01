import { useEffect, useState } from 'react';
import { api, type AddedUniversity, type Product, type ProductKind } from '../api';
import { Button, ErrorBox, PageHead, SkPanel, useAction, useLoad } from '../components/ui';

const KINDS: [ProductKind, string][] = [
  ['subscription', 'Premium subscription'], ['credits', 'Contact credits'], ['daily_proposal_boost', 'More proposals today'],
  ['pending_limit_boost', 'More waiting proposals'], ['profile_views_boost', 'More free profile views'],
];

/** What one product gives, in words. */
export function grants(p: Product): string {
  if (p.kind === 'subscription') return 'Premium until the store’s renewal date';
  if (p.kind === 'credits') return `${p.credits ?? 0} contact credit${p.credits === 1 ? '' : 's'}`;
  const what = p.kind === 'daily_proposal_boost' ? 'proposals today' : p.kind === 'pending_limit_boost' ? 'waiting proposals' : 'free profile views';
  return `${p.amount ?? 0} more ${what}${p.days ? ` for ${p.days} days` : ''}`;
}

/** Products the app sells and the university list, both without a new app. */
export function Catalog() {
  return (
    <div className="stack">
      <PageHead title="Products and universities" intro="Changes reach the app within a minute. Prices are set in Play Console, never here." />
      <Products />
      <Universities />
    </div>
  );
}

function Products() {
  const config = useLoad(api.config, []);
  const { busy, run } = useAction();
  const [rows, setRows] = useState<[string, Product][]>([]);
  const [newId, setNewId] = useState('');
  useEffect(() => { if (config.data) setRows(Object.entries(config.data.products)); }, [config.data]);
  const set = (i: number, p: Partial<Product>) => setRows(rows.map((r, j) => (j === i ? [r[0], { ...r[1], ...p }] : r)));
  const save = () => run('save', () => api.updateProducts(Object.fromEntries(rows)), 'Products saved.');
  if (config.error) return <ErrorBox error={config.error} onRetry={() => void config.reload()} />;
  if (!config.data) return <SkPanel rows={6} />;
  return (
    <div className="card">
      <div className="card-head"><h2>Products</h2></div>
      <div className="table-wrap">
        <table className="shelf">
          <thead><tr><th>Store id</th><th>Kind</th><th>Gives</th><th>Shown in the app</th><th /></tr></thead>
          <tbody>
            {rows.map(([id, p], i) => (
              <tr key={id}>
                <td className="mono">{id}</td>
                <td>
                  <select className="input" value={p.kind} onChange={(e) => set(i, { kind: e.target.value as ProductKind })}>
                    {KINDS.map(([k, l]) => <option key={k} value={k}>{l}</option>)}
                  </select>
                </td>
                <td data-label="Gives">
                  {p.kind === 'credits' && <input className="input" type="number" min={1} max={500} value={p.credits ?? 1} onChange={(e) => set(i, { credits: Number(e.target.value) })} style={{ width: 80 }} aria-label="Credits" />}
                  {p.kind !== 'credits' && p.kind !== 'subscription' && (
                    <span className="actions">
                      <input className="input" type="number" min={1} max={500} value={p.amount ?? 1} onChange={(e) => set(i, { amount: Number(e.target.value) })} style={{ width: 80 }} aria-label="Amount" />
                      {p.kind === 'pending_limit_boost' && <input className="input" type="number" min={1} max={366} value={p.days ?? 30} onChange={(e) => set(i, { days: Number(e.target.value) })} style={{ width: 80 }} aria-label="Days" />}
                    </span>
                  )}
                  <div className="faint">{grants(p)}</div>
                </td>
                <td data-label="Shown in the app"><input type="checkbox" aria-label={`Show ${id}`} checked={p.active !== false} onChange={(e) => set(i, { active: e.target.checked })} /></td>
                <td><Button small variant="ghost" onClick={() => setRows(rows.filter((_, j) => j !== i))}>Remove</Button></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <div className="card-pad actions" style={{ flexWrap: 'wrap' }}>
        <input className="input mono" value={newId} onChange={(e) => setNewId(e.target.value.trim())} placeholder="nikah_credits_large" aria-label="New store id" style={{ width: 240 }} />
        <Button small disabled={!newId || rows.some(([id]) => id === newId)} onClick={() => { setRows([...rows, [newId, { kind: 'credits', credits: 10, active: true }]]); setNewId(''); }}>Add product</Button>
        <Button variant="primary" busy={busy === 'save'} onClick={() => void save()}>Save products</Button>
      </div>
      <p className="faint card-pad" style={{ margin: 0 }}>
        The id must be the same as in Play Console. Unticking hides a product from the app; a purchase already paid for is still given.
      </p>
    </div>
  );
}

function Universities() {
  const data = useLoad(api.universities, []);
  const { busy, run } = useAction();
  const [added, setAdded] = useState<AddedUniversity[]>([]);
  const [hidden, setHidden] = useState('');
  const [draft, setDraft] = useState<AddedUniversity>({ name: '', code: '', group: 'More universities' });
  useEffect(() => {
    if (!data.data) return;
    setAdded(data.data.added);
    setHidden(data.data.hidden.join('\n'));
  }, [data.data]);
  const save = () => run('u', () => api.updateUniversities({
    added, hidden: hidden.split('\n').map((h) => h.trim()).filter(Boolean),
  }), 'Universities saved.');
  if (data.error) return <ErrorBox error={data.error} onRetry={() => void data.reload()} />;
  if (!data.data) return <SkPanel rows={4} />;
  return (
    <div className="card">
      <div className="card-head"><h2>Universities</h2></div>
      <div className="card-pad stack" style={{ gap: 12 }}>
        <p className="muted" style={{ margin: 0 }}>
          Added here, a university appears in the app&rsquo;s pickers and gets a seal with its short form. A logo image still needs a new app.
        </p>
        {added.length > 0 && (
          <div className="table-wrap"><table className="shelf">
            <thead><tr><th>Name</th><th>Short form</th><th>Group</th><th /></tr></thead>
            <tbody>
              {added.map((u, i) => (
                <tr key={u.name}>
                  <td>{u.name}</td><td className="mono" data-label="Short form">{u.code}</td><td data-label="Group">{u.group}</td>
                  <td><Button small variant="ghost" onClick={() => setAdded(added.filter((_, j) => j !== i))}>Remove</Button></td>
                </tr>
              ))}
            </tbody>
          </table></div>
        )}
        <div className="actions" style={{ flexWrap: 'wrap' }}>
          <input className="input" placeholder="Integral University" value={draft.name} onChange={(e) => setDraft({ ...draft, name: e.target.value })} aria-label="University name" style={{ flex: '2 1 220px' }} />
          <input className="input mono" placeholder="IUL" value={draft.code} maxLength={10} onChange={(e) => setDraft({ ...draft, code: e.target.value })} aria-label="Short form" style={{ flex: '0 0 100px' }} />
          <input className="input" placeholder="More universities" value={draft.group} onChange={(e) => setDraft({ ...draft, group: e.target.value })} aria-label="Group" style={{ flex: '1 1 180px' }} />
          <Button small disabled={draft.name.trim().length < 3 || !draft.code.trim()} onClick={() => {
            setAdded([...added, { name: draft.name.trim(), code: draft.code.trim(), group: draft.group.trim() || 'More universities' }]);
            setDraft({ name: '', code: '', group: draft.group });
          }}>Add</Button>
        </div>
        <label className="field">
          <span>Hidden from the app, one name per line, exactly as the app lists it</span>
          <textarea className="input" rows={4} value={hidden} onChange={(e) => setHidden(e.target.value)} />
        </label>
        <div><Button variant="primary" busy={busy === 'u'} onClick={() => void save()}>Save universities</Button></div>
      </div>
    </div>
  );
}
