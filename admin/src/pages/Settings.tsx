import { useEffect, useState } from 'react';
import { api, type LimitRule, type LimitValue } from '../api';
import { Icon } from '../components/icons';
import { Badge, Button, ErrorBox, PageHead, useAction, useLoad, SkPage, SkPanel, SkTable } from '../components/ui';

/** Every limit in functions/src/rules.ts, grouped and explained. */
const GROUPS: { title: string; icon: string; keys: [string, string, string][] }[] = [
  {
    title: 'Updates and maintenance', icon: 'settings',
    keys: [
      ['maintenance', 'Maintenance mode', 'On: everyone using the app sees a "back shortly" screen until you turn it off. Nothing is lost.'],
      ['minAppBuild', 'Oldest app build allowed', 'Older builds must update before they can be used. The build is the number after + in the app version, for example 9 in 1.0.0+9. 0 lets every build in.'],
    ],
  },
  {
    title: 'Features', icon: 'live',
    keys: [
      ['featureNearby', 'Nearby', 'Finding people from the same home city. Off: hidden in the app, and refused.'],
      ['featureInvites', 'Refer and earn', 'Off: hidden in the app, and no invite credits are given.'],
      ['featureProfileOfDay', 'Profile of the day', 'The evening suggestion and its notification.'],
      ['featureWeeklyDigest', 'Weekly digest', 'The Sunday notification about new members who fit.'],
    ],
  },
  {
    title: 'Who can join', icon: 'review',
    keys: [
      ['minAge', 'Minimum age', 'A bride is never below 18 and a groom never below 21. A higher number here counts for both.'],
      ['graduatesOnly', 'Graduates only', 'Members must have a degree or be studying for one.'],
      ['firstMarriageOnly', 'First marriages only', 'Turn on to refuse divorced and widowed members.'],
      ['minPhotos', 'Photos required', 'At submission.'],
      ['requireIdProof', 'Government ID required', ''],
      ['requireLivePhoto', 'Live photo required', 'On: a new profile needs a photo taken in the app, with its time and place. Members on build 18 or older cannot take one and must update first.'],
      ['requirePhone', 'Mobile number verification required', 'Each SMS code costs money. Off: the number is optional, and an email is shared instead when there is none.'],
      ['requirePassword', 'Email and password required', 'On: every member, old and new, sets them once before the app opens. First switch on Email/Password in Firebase, and wait until most members have build 18.'],
      ['relaxedMatching', 'Show people outside preferences too', 'On: those who fit come first, then others, with ages up to 5 years outside the range. Good while there are few members. Off: both must fit each other\'s preferences.'],
      ['reviewBeforeLive', 'Review before profiles go live', 'Off: new profiles go live at once and your team checks them after. On: nobody is visible until approved.'],
    ],
  },
  {
    title: 'Daily limits', icon: 'proposals',
    keys: [
      ['proposalsPerDay', 'Proposals per day', 'Free members. Boosts add to this.'],
      ['decisionsPerDay', '"Don\'t show" per day', ''],
      ['pendingLimit', 'Waiting proposals', 'Sent proposals still unanswered.'],
      ['monthlyContactCredits', 'Contact credits per month (free)', 'Each credit asks one person for their number.'],
      ['premiumMonthlyContactCredits', 'Contact credits per month (Premium)', 'In place of the free amount, while Premium is running.'],
    ],
  },
  {
    title: 'Conversations', icon: 'chat',
    keys: [
      ['activeChatLimit', 'Conversations at once', 'Per member, premium too. At the limit, they end one before proposing or accepting.'],
      ['chatIdleDays', 'Close a quiet chat after (days)', 'No message for this long. Pairs who shared numbers are left alone.'],
      ['chatWaitDays', 'A yes waits for room (days)', 'When the proposer is full, the match waits this long for them to end one.'],
      ['requireWali', 'Her wali must be in a new chat', 'On: in chats opened from then on, nobody writes or shares numbers until the woman\'s wali (father, brother, uncle or guardian) has joined with chat access. He joins with an SMS code, so try one on a real phone first.'],
    ],
  },
  {
    title: 'Free plan', icon: 'eye',
    keys: [
      ['freeProfileLimit', 'Free profiles to view', ''],
      ['freeProfileWindow', 'Counted per', 'day, month, or total for the account.'],
    ],
  },
  {
    title: 'Timing', icon: 'audit',
    keys: [
      ['proposalExpiryDays', 'Proposals expire after (days)', ''],
      ['contactExpiryDays', 'Contact requests expire after (days)', ''],
      ['hideDays', '"Don\'t show" lasts (days)', ''],
      ['staleDays', 'Hide inactive profiles after (days)', ''],
    ],
  },
  {
    title: 'Safety', icon: 'risk',
    keys: [
      ['reportHoldThreshold', 'Open reports before an automatic hold', 'From different members.'],
      ['suspiciousMessagesPerDay', 'Messages per day before a system flag', 'A flag only asks a reviewer to look.'],
    ],
  },
  {
    title: 'Agents', icon: 'agents',
    keys: [
      ['agentPoints', 'Points for a profile', 'Given to the agent once the profile has been live for 7 days and our team checked it. 0 gives none.'],
      ['agentWaitingMax', 'People waiting for a yes at one time', 'For one agent. There is no limit on how many profiles they bring in all.'],
    ],
  },
  {
    title: 'Invites', icon: 'mail',
    keys: [
      ['inviteRewardCredits', 'Credits per approved invite', ''],
      ['inviteRewardCap', 'Most invite credits per member', ''],
      ['inviteFriendCredits', 'Credits the invited friend gets', 'Once, when their profile is approved.'],
    ],
  },
];

export function Settings() {
  const config = useLoad(api.config, []);
  const [draft, setDraft] = useState<Record<string, LimitValue>>({});
  const { busy, run } = useAction();

  useEffect(() => { if (config.data) setDraft(config.data.limits); }, [config.data]);

  if (config.error && !config.data) return <ErrorBox error={config.error} onRetry={() => void config.reload()} />;
  if (!config.data) {
    return (
      <SkPage>
        <div className="packed">{[5, 4, 4, 3].map((rows, i) => <SkPanel key={i} rows={rows} />)}</div>
        <SkTable cols={2} rows={4} />
      </SkPage>
    );
  }
  const c = config.data;
  const changed = Object.fromEntries(Object.entries(draft).filter(([k, v]) => c.limits[k] !== v));
  const count = Object.keys(changed).length;

  const save = async () => {
    if (!window.confirm(`Change ${count} setting${count === 1 ? '' : 's'}? It applies to every member at once.`)) return;
    if (await run('save', () => api.updateLimits(changed), 'Settings saved.')) await config.reload();
  };

  return (
    <div className="stack">
      <PageHead
        title="Settings"
        intro="Limits for the whole app. Changes apply at once and are logged. A value that is not the usual one says so."
      />
      <div className="packed">
        {GROUPS.map((g) => (
          <section key={g.title} className="card card-pad stack settings-list" style={{ gap: 15 }}>
            <h2 className="with-icon"><span className="soft-icon"><Icon name={g.icon} /></span>{g.title}</h2>
            {g.keys.map(([key, label, help]) => (
              <Setting
                key={key} name={key} label={label} help={help} rule={c.rules[key]} value={draft[key]}
                isDefault={draft[key] === c.defaults[key]} defaultValue={c.defaults[key]} changed={key in changed}
                onChange={(v) => setDraft((d) => ({ ...d, [key]: v }))}
              />
            ))}
          </section>
        ))}
      </div>
      <section className="card">
        <div className="card-head"><h2>Store products</h2><span className="faint">Prices are set in Play Console</span></div>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Product id</th><th>Gives</th></tr></thead>
            <tbody>
              {Object.entries(c.products).map(([id, p]) => (
                <tr key={id}>
                  <td className="mono">{id}</td>
                  <td>{p.kind === 'subscription' ? 'Premium until the store says it ends'
                    : p.kind === 'credits' ? `${p.credits} contact credit${p.credits === 1 ? '' : 's'}`
                      : `${p.kind.replace(/_/g, ' ')}: ${p.amount ?? ''}${p.days ? ` for ${p.days} days` : ''}`}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
      <p className="faint" style={{ margin: 0 }}>Policy version: {c.policyVersion}</p>
      {count > 0 && (
        <div className="savebar" role="region" aria-label="Unsaved changes">
          <b>{count} unsaved change{count === 1 ? '' : 's'}</b>
          <span className="spacer" />
          <Button variant="ghost" onClick={() => setDraft(c.limits)}>Undo</Button>
          <Button variant="primary" busy={busy === 'save'} onClick={() => void save()}>Save {count} change{count === 1 ? '' : 's'}</Button>
        </div>
      )}
    </div>
  );
}

function Setting({ name, label, help, rule, value, isDefault, defaultValue, changed, onChange }: {
  name: string; label: string; help: string; rule: LimitRule | undefined; value: LimitValue | undefined;
  isDefault: boolean; defaultValue: LimitValue | undefined; changed: boolean; onChange: (v: LimitValue) => void;
}) {
  if (!rule || value === undefined) return null;
  const id = `setting-${name}`;
  const note = (
    <span className="faint">
      {help}{help && !/[.?]$/.test(help) ? '.' : ''}{isDefault ? '' : ` Usually ${defaultValue === true ? 'on' : defaultValue === false ? 'off' : String(defaultValue)}.`}
      {changed && <> <Badge tone="gold">Not saved</Badge></>}
    </span>
  );
  if (rule.kind === 'bool') {
    return (
      <label className="switch" htmlFor={id}>
        <span className="words"><b>{label}</b>{note}</span>
        <input id={id} type="checkbox" role="switch" checked={value === true} onChange={(e) => onChange(e.target.checked)} />
      </label>
    );
  }
  return (
    <div className="setting">
      <span className="words"><b><label htmlFor={id}>{label}</label></b>{note}</span>
      {rule.kind === 'enum' ? (
        <select id={id} className="input" value={String(value)} onChange={(e) => onChange(e.target.value)}>
          {rule.values.map((v) => <option key={v} value={v}>{v}</option>)}
        </select>
      ) : (
        <input
          id={id} className="input" type="number" min={rule.min} max={rule.max} value={Number(value)}
          onChange={(e) => onChange(Math.min(rule.max, Math.max(rule.min, Math.trunc(Number(e.target.value) || rule.min))))}
        />
      )}
    </div>
  );
}
