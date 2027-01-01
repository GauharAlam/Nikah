import { Fragment } from 'react';
import { api, type DocDecision, type DocumentItem } from '../api';
import { useStats } from '../App';
import { CaptureFacts, EarlierUploads, openUpload } from '../components/EarlierUploads';
import {
  Badge, Button, DOC_LABEL, DOC_STATUS_TONE, Empty, ErrorBox, Loading, PageHead, Person, ago, useAction, useAskReason, useLoad, SkTable,
} from '../components/ui';

const REASONS = [
  'The document is blurry or cut off. Please upload a clear photo of the whole page.',
  'The name on the document does not match your profile.',
  'This document type is not accepted. Please upload a government ID.',
  'The document appears to be edited.',
  'Your face is not clear in the live photo. Please take it again in good light.',
];

export function Documents() {
  const list = useLoad(api.documents, []);
  const stats = useStats();
  const ask = useAskReason();
  const { busy, run } = useAction();

  const view = (d: DocumentItem) => run(`view-${d.uid}-${d.type}`, () => openUpload(d.uid, d.type, d.upload));

  const refresh = async () => {
    await list.reload();
    void stats.reload();
  };

  const decide = async (d: DocumentItem, decision: DocDecision) => {
    let reason: string | undefined;
    if (decision !== 'approve') {
      const answer = await ask({
        title: decision === 'resubmit' ? 'Ask for a new upload' : 'Reject document',
        body: 'The member sees this message.',
        templates: REASONS,
        confirm: decision === 'resubmit' ? 'Ask for new upload' : 'Reject',
        tone: decision === 'resubmit' ? 'warn' : 'danger',
      });
      if (answer === null) return;
      reason = answer;
    }
    const ok = await run(`${decision}-${d.uid}-${d.type}`, () => api.reviewDocument(d.uid, d.type, decision, reason, d.upload),
      decision === 'approve' ? 'Document approved.' : 'The member has been told.');
    if (ok) await refresh();
  };

  const docs = list.data?.documents ?? [];
  return (
    <div className="stack">
      <PageHead
        title="Documents"
        intro="Government ID, degree, employment proof and live photo. Compare a live photo with the ID and the profile photos; it is never shown to members. A member is marked verified once their ID and degree are approved. Open each file before deciding. When a member sends a new file, the earlier ones stay below it."
        actions={<Button small busy={list.loading} onClick={() => void list.reload()}>Refresh</Button>}
      />
      {list.error && <ErrorBox error={list.error} onRetry={() => void list.reload()} />}
      {!list.data && !list.error && <Loading><SkTable cols={5} rows={6} /></Loading>}
      {list.data && (
        <div className="card">
          {docs.length === 0 ? <Empty title="No documents waiting" /> : (
            <div className="table-wrap">
              <table>
                <thead><tr><th>Member</th><th>Document</th><th>Status</th><th>Uploaded</th><th /></tr></thead>
                <tbody>
                  {docs.map((d) => {
                    const key = `${d.uid}-${d.type}`;
                    return (
                      <Fragment key={key}>
                      <tr>
                        <td><Person name={d.name ?? d.uid} to={`/members/${d.uid}`} /></td>
                        <td className="nowrap">{DOC_LABEL[d.type] ?? d.type}<div className="faint">{d.count} file{d.count === 1 ? '' : 's'}</div><CaptureFacts capture={d.capture} /></td>
                        <td><Badge tone={DOC_STATUS_TONE[d.status] ?? 'plain'}>{d.status.replace('_', ' ')}</Badge></td>
                        <td className="nowrap" data-label="Uploaded">{ago(d.submittedAt)}</td>
                        <td>
                          <div className="actions four" style={{ justifyContent: 'flex-end' }}>
                            <Button small busy={busy === `view-${key}`} onClick={() => void view(d)}>View</Button>
                            <Button small variant="primary" busy={busy === `approve-${key}`} disabled={!!busy} onClick={() => void decide(d, 'approve')}>Approve</Button>
                            <Button small variant="warn" busy={busy === `resubmit-${key}`} disabled={!!busy} onClick={() => void decide(d, 'resubmit')}>New upload</Button>
                            <Button small variant="danger" busy={busy === `reject-${key}`} disabled={!!busy} onClick={() => void decide(d, 'reject')}>Reject</Button>
                          </div>
                        </td>
                      </tr>
                      {!!d.previous?.length && (
                        <tr><td colSpan={5}>
                          <EarlierUploads uid={d.uid} type={d.type} previous={d.previous} approved={false} onDone={refresh} />
                        </td></tr>
                      )}
                      </Fragment>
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
