import { api, type EarlierUpload, type LiveCapture } from '../api';
import { useStaff } from '../session';
import { Badge, Button, DOC_STATUS_TONE, ago, useAction } from './ui';

/** Opens each file of an upload in its own tab. */
export async function openUpload(uid: string, type: string, upload?: string | null): Promise<void> {
  const { urls } = await api.documentUrls(uid, type, upload);
  urls.forEach((u) => window.open(u, '_blank', 'noopener,noreferrer'));
}

/** When and where a live photo was taken, as the phone reported it. Nothing for other documents. */
export function CaptureFacts({ capture }: { capture?: LiveCapture }) {
  if (!capture) return null;
  const { at, lat, lng, accuracy, place, mocked } = capture;
  return (
    <div className="faint">
      Taken {new Date(at).toLocaleString()} ·{' '}
      <a href={`https://www.google.com/maps?q=${lat},${lng}`} target="_blank" rel="noopener noreferrer">{place || `${lat}, ${lng}`}</a>
      {' '}(within {accuracy >= 1000 ? `${Math.round(accuracy / 1000)} km` : `${accuracy} m`})
      {mocked && <> <Badge tone="danger">Place may be faked</Badge></>}
    </div>
  );
}

const says = (u: EarlierUpload) => (u.status === 'replaced' ? 'replaced by the member' : u.status.replace('_', ' '));

/**
 * The files a member sent before the one now on the document. Any reviewer can
 * look; an admin can approve one of them in place of the newer file.
 */
export function EarlierUploads({ uid, type, previous, approved, onView, onDone }: {
  uid: string; type: string; previous?: EarlierUpload[]; approved: boolean;
  /** Shows the file on the page. Without it, the file opens in a new tab. */
  onView?: (upload: string) => Promise<unknown>;
  onDone?: () => Promise<unknown>;
}) {
  const { busy, run } = useAction();
  const isAdmin = useStaff().role === 'admin';
  if (!previous?.length) return null;
  return (
    <div className="stack" style={{ gap: 8, paddingLeft: 12, borderLeft: '2px solid var(--border)' }}>
      <span className="faint">Earlier upload{previous.length === 1 ? '' : 's'}</span>
      {previous.map((u) => (
        <div key={u.upload} className="actions" style={{ justifyContent: 'space-between' }}>
          <span>
            <Badge tone={DOC_STATUS_TONE[u.status] ?? 'plain'}>{says(u)}</Badge> <span className="faint">{ago(u.submittedAt)}</span>
            {u.reason && <div className="faint">{u.reason}</div>}
            <CaptureFacts capture={u.capture} />
          </span>
          <span className="actions">
            <Button small aria-label="View the earlier upload" busy={busy === `view-${u.upload}`} disabled={!!busy}
              onClick={() => void run(`view-${u.upload}`, () => (onView ? onView(u.upload) : openUpload(uid, type, u.upload)))}>View</Button>
            {isAdmin && !approved && onDone && (
              <Button small variant="primary" busy={busy === `approve-${u.upload}`} disabled={!!busy}
                onClick={() => void run(`approve-${u.upload}`, () => api.reviewDocument(uid, type, 'approve', undefined, u.upload),
                  'Earlier upload approved.').then((ok) => (ok ? onDone() : undefined))}>Approve this one</Button>
            )}
          </span>
        </div>
      ))}
    </div>
  );
}
