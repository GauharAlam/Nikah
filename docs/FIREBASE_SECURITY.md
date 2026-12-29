# Firebase Security

Who can read and change what, and what happens to the data when an account is deleted. The simple version for members is in
[09-safety-and-privacy.md](features/09-safety-and-privacy.md).

The rules are `firebase/firestore.rules` and `firebase/storage.rules`. Both deny by default.
Rules are the security boundary; route guards exist only for navigation.

## Data classes

| Class | Examples | Who can reach it | How |
|---|---|---|---|
| Public profile | First name, age, education, city, profession, verified flag | Approved members allowed by `canViewProfile` | `fetchIntroductions`, `getProfiles` |
| Matched-user | Full name, employer, family details, meeting times | Active matches | `redactCard`, rules on `meetings` |
| Private personal | Draft, date of birth, verified phone, settings, partner preferences | Owner, and staff through the admin website | Rules. Preferences are used by `fetchIntroductions` and never sent in a card |
| Private from the match too | Istikhara, and yes or no at the end of the journey | Owner only. The other person learns only of a yes from both | Rules on `accounts/{uid}/journeys`, written by `saveJourney` |
| Family-only | Shortlist summaries, memberships | Owner, and guardians by permission | Rules, callables |
| Verification documents | ID, degree files, with the earlier uploads | Reviewers only | Five-minute signed URLs, each one logged, also for an earlier upload |
| Questions to scholars | Text and answer. Who asked is apart, in `qaOwners` | Members read published public ones and their own; scholars and staff never learn who asked | `qa…` callables. No client rule |
| Chat with our team | What the member and the team wrote | Owner and admins | Rules: the member reads their own `support/{uid}` and can only clear the unread number. Admins through functions, each reading logged |
| Administrative | Audit log, reports, review notes | Console or reviewer callables | No client rule |

Profiles cannot be read directly, not even your own, so nothing can be scraped from Firestore. Every card leaves
the server through `toPublicCard`, and a test lists the fields that must not appear.

## Values a script could send

The app writes only tidy values. A script can write anything the rules allow, so:

- `validDraft` in the rules checks that each field of a draft is the right kind, and not too long. `draftProblems` on the
  server checks again, also inside lists, when a profile is sent. A test keeps the two in step.
- **The rules may use 1000 expressions for one request.** A full draft uses most of them, so the short texts are checked
  together in `shortTexts`. Adding many checks there would stop every member from saving. The `security` test saves a
  draft with every field, and fails if that happens.
- The list on Today leaves out a profile it cannot read, and shows the rest.

## When an approval is taken back

A sign-in token says `approved` for up to an hour after the team holds, rejects or suspends someone. So what shows or
reaches other members uses `activeUid`, which also reads the account: the Today list, opening profiles, visitors,
proposals, contact requests, meetings, sending edits and sharing with family. Open chats read only the token, so those
can work until it expires.

Whether a profile is shown is decided in one place, `showsProfile`: approved, not held, not suspended, not paused.
Approving an edit, lifting a suspension and releasing a hold all ask it.

## Photos

| Path | Reader | Writer |
|---|---|---|
| `photos/{uid}/*` | Owner | Owner: create and delete only, never replace |
| `published/{uid}/*` | Nobody directly | Server only |

Approval copies reviewed bytes to `published/`. Each viewer then receives one-hour signed links
only for photos they may see. Turning on "photos after match" stops new links at once; a link
already issued works until it expires, at most an hour later.

**Deployment requirement:** the Functions service account needs the Service Account Token
Creator role, or signed URLs fail. This path cannot run on the emulator.

## Roles

`approved`, `reviewer`, `admin` and `scholar` are custom claims set only by trusted code. Nothing in a client
can set a claim.

| Role | Granted by | Can |
|---|---|---|
| Reviewer | An admin on the admin website's Team page (an invitation, if the email is new), or `functions/scripts/grant-reviewer.ts` | Review profiles and documents, decide reports, hold and release, search members, see the risk list |
| Admin | An owner on first sign-in (`ADMIN_EMAILS`, verified email only), or another admin | All of the above, plus suspend, delete, grant credits or premium, bans, team roles, limits, products, announcements, payments, publishing scholars' answers, the audit log |
| Owner | Being listed in `ADMIN_EMAILS`, checked on every call | All of the above, plus scholars, legal records and holds, and reviewing their own profile |
| Scholar | The owner, on the Scholars page (an invitation, if the email is new) | Only open questions of their madhab, and their own answers. `scholars/{uid}.active` is checked on every call |

**A password sign-in counts only once the email is proved.** Firebase's *Email/Password* switch is for the whole project,
so anyone can make an account with any address. Until the emailed link is opened, that account can do nothing:

- `uidOf` refuses it (`isUnprovedPassword` in `rules.ts`), so every member and staff function does. Only `adminSession`
  answers, and says "no role".
- The Firestore and Storage rules refuse it: they need `email_verified` for a password sign-in.
- **A typed email never goes on an existing account before it is proved.** If it did, its real owner could open that account
  with Google or *Forgot password*. `startLoginEmail` puts it on a separate, empty account marked `proofFor`, and
  `setLoginPassword` moves it only with a live sign-in to that account, for the same member, after the link was opened. If the
  owner of the address has taken it meanwhile, the proof has ended.
- `setLoginPassword` replaces an existing password only within 10 minutes of a sign-in. The password goes to the server
  over HTTPS, is handed to Firebase, and is never stored or logged.
- A proved password gives no role. Members and staff keep the same claims however they sign in.
- A role never goes to an address nobody has proved. `adminSetRole` writes `staffInvites/{email}` instead, and
  `adminSession` on the website, or `expertJoin` in the app, gives the role once, when the person signs in with a **verified**
  email: by Google, or after choosing a password from the emailed link. Someone who registers the address first stays unverified and gets
  nothing, and the link replaces their password. An invitation lasts 14 days.
- An expert is invited the same way: `expertInvites/{email}`, taken up by `expertJoin` in the app or by `adminSession`, only
  with a **verified** email. It does not run out, because it opens questions without names and no member's data. The owner can
  take it back.
- The sign-in pages give the same answer for a wrong email and a wrong password.

Nobody can act on their own account. Staff cannot be suspended or deleted until their role is
removed, and an owner cannot be demoted from the website. Removing a role revokes the person's
sessions at once. A sign-in that was already given can still call staff functions until it ends, at most an hour. Every staff
action writes to `auditLogs`.

**In the app** staff have the same roles and the same functions as on the website, and no rule was opened for them. Every
page with a member on it waits for the fingerprint or PIN of the phone, and nothing is kept on the phone. `teamProfile`
never sends an email or a number. What is hard to take back (suspend, delete, credits, roles, settings) is not in the app.

**Reporters stay anonymous.** A report's document id is `{reporter}_{target}`, so it never leaves
the server. Staff see `{target}.{ref}`, where `ref` is random, in lists, member files and the
audit log. No staff tool can read private messages, except the owner's legal record, which needs a case
reference and is audited. See [SAFETY_ESCALATION.md](SAFETY_ESCALATION.md).

## Test matrix

| Actor | Covered by |
|---|---|
| Anonymous | `rules.emulator.test.ts`: nobody can read while signed out |
| Normal and unapproved user | `flow`, `rules`: cannot act on anyone, or grant themselves anything |
| Approved user | `flow`, `connections`: discovery, proposals, contact |
| Profile owner | `rules`, `account`: own draft, export, pause |
| Invited guardian | `family`, `rules`: only granted permissions. Chats only with `read_chats`, only open ones, and a member cannot fake a guardian's or system message |
| Revoked guardian | `family`, `rules`: loses access on the next request |
| Unrelated user | `rules`: accounts, drafts, matches, shares and photos closed |
| Reviewer | `review`: decides, but never on themselves. `admin`: cannot use admin tools. `team`: gets no chats, never learns who reported or who asked, and does not see a report about themselves |
| Admin | `admin`: suspension and its undo, grants, roles, limits, deletion, and never on themselves or other staff |
| Owner | `admin`: promoted only with a verified email listed in `ADMIN_EMAILS`. `legal`: only the owner makes, opens or deletes legal records and holds, and may review their own profile, audited |
| Scholar | `qa`: sees only open questions of their madhab (a legal expert or relationship advisor, only their own kind), never who asked, and never which other scholar held one, what they wrote, or what our team told them. A role needs a verified email, also through an invitation |
| Unauthorised admin impersonation | `flow`: a member cannot approve anything. `admin`: a member cannot call any staff function, an invitation goes only to a proved email, runs out and can be taken back |
| Password account, email not proved | `admin`, `rules`: no member or staff function, and no data |
| Adding an email and a password | `account`: nothing before the link, a proof works for one account only, and the owner of an address wins over a typing mistake |
| Blocked user | `connections`, `flow`: proposals, contact and messages stop both ways |
| The other person of a match | `journey`, `rules`: cannot see or guess a yes, a no or an istikhara |
| Matched and non-matched user | `rules`, `connections`, `meetings`: messages (text only, and none with a number or link), meeting times and full details |

## Retention

These are engineering defaults, and need legal review (see [OPEN_ITEMS.md](OPEN_ITEMS.md)).

| Data | On account deletion |
|---|---|
| Profile, draft, submission, account, consents, notifications, devices | Deleted |
| Photos and verification files | Deleted |
| Proposals, contact requests, shares | Deleted |
| Private journey notes, their own and the other person's about them | Deleted |
| Conversations | Deleted for both sides. Neither person can open a conversation after a match ends. If either person is under a legal hold, a legal record is made first |
| Legal records (`legalRecords`, Storage `legal/`) | Kept until the owner deletes them when the case is over |
| Family circle, memberships, history, invitations, shared summaries | Deleted |
| Blocks, hidden records and saved profiles pointing at the member | Deleted |
| Reports made by the member | Reporter removed; report stays for safety review |
| Reports about the member | Kept for safety review |
| Purchases and credit ledger | Kept for payment law, with the uid replaced by a hash |
| Audit log | Kept, with ids only |
| Bans (`bans`) set by staff | Kept, as a hash and a masked hint, so the person cannot join again |
| Questions to scholars (`qa`, `qaOwners`) | The link to the member is deleted. An answered public question stays, because it never had a name. Everything else they asked is deleted |
| Chat with our team (`support`) | Deleted |
| Scholars, legal experts and relationship advisors (`scholars`) | Email, studies, work and everything on their page deleted, and the right to answer ends. The name stays, because published answers carry it |
| History (`events`) | The member's own deleted; lines in others' histories naming them deleted; their id removed from others' deck lines |
| `deletionRequests/{uid}` | Status and timestamps only |

## Deletion job

`requestAccountDeletion` needs a sign-in within ten minutes. It records the request, removes
claims and revokes refresh tokens at once, then runs named steps, recording each. Every step is
safe to repeat. A failure is resumed by the hourly `retryDeletions`, or by a reviewer through
`resumeDeletion`, starting from the first unfinished step. An admin can start the same job from
the admin website (`adminDeleteMember`, which asks for the account id to be typed); the audit log
then keeps only a hash of the id.

## Member history

`events` holds one line per thing that happened to a member: `{uid, type, other?, at, ...}`.
Proposals, chats opening and closing, a message being sent (its length only), numbers being
shared (never the numbers), contact requests, blocks, reports (only in the reporter's history),
saves, passes, profiles opened, decks shown (the ids), meetings, a yes from both at the end of the journey (never one alone), purchases (product only),
review decisions, invites, pausing, and opening the app (at most hourly). It never holds the
words of a message, a phone number, an email or a payment detail: those stay where they were.

Only the server writes it; the rules deny every client. Staff read one member at a time
through `adminMemberHistory`, which hides who a member reported, as the rest of the admin site
does. Asking a scholar is left out on purpose: its time would match the question in the queue and
show who asked. Members get their own lines in `exportMyData`, without other members' ids. Account
deletion removes it, as in the retention table. It feeds the deck order and, later, learning
which suggestions lead to a yes.
