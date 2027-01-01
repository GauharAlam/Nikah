# Database Schema

Every collection in our database (Firestore) and every folder for files (Storage).

How to read the tables:

- **Reader** is who can read it directly. **Writer** is who can change it.
- **Server** means only our Cloud Functions. No phone and no website can touch it.
- **Owner** means the member the document belongs to.
- **Retention** means when it is deleted.
- `{uid}` is a member's account ID. `{pair}` is the two account IDs of a match, joined.

The rules that enforce this are in [firestore.rules](../firebase/firestore.rules).

## Relationships

```mermaid
erDiagram
  ACCOUNT ||--o| DRAFT : owns
  ACCOUNT ||--o| SUBMISSION : "snapshot under review"
  ACCOUNT ||--o| PROFILE : publishes
  ACCOUNT ||--o{ DOCUMENT : uploads
  ACCOUNT ||--o{ CONSENT : records
  ACCOUNT ||--o{ NOTIFICATION : receives
  ACCOUNT ||--o{ DEVICE : registers
  ACCOUNT ||--o{ BLOCK : creates
  ACCOUNT ||--o{ PROPOSAL : sends
  ACCOUNT }o--o{ MATCH : joins
  MATCH ||--o{ MESSAGE : contains
  MATCH ||--o{ ANSWERS : contains
  MATCH ||--o| CONTACT_SHARE : unlocks
  ACCOUNT ||--o{ CONTACT_REQUEST : sends
  ACCOUNT ||--o| FAMILY : "circle owner"
  FAMILY ||--o{ MEMBERSHIP : grants
  FAMILY ||--o{ INVITATION : issues
  FAMILY ||--o{ HISTORY : logs
  FAMILY ||--o{ SHORTLIST : shares
  ACCOUNT ||--o{ PURCHASE : makes
  ACCOUNT ||--o{ CREDIT_ENTRY : "ledger"
```

## Collections

| Path | Purpose | Reader | Writer | Retention |
|---|---|---|---|---|
| `config/app` | Limits, eligibility, plans, feature switches | signed-in | admins through functions | n/a |
| `config/status` | `minAppBuild`, `maintenance`: copied from `config/app` when an admin changes them, so the app can read them before sign-in | anyone | server | n/a |
| `config/upkeep` | How far the cleaning of old photos is: `photosPage`, `photosClean`. Not needed once `photosClean` is true | server | server | n/a |
| `config/universities` | `added` (`name`, `code`, `group`) and `hidden` names: the team's changes to the app's university list | anyone | admins through functions | n/a |
| `teamSettings/agentForm` | `formUrl` and `answersUrl`: the Google Form for agents and the sheet of its answers. Not in `config`, which every member may read | admins through functions | admins through functions | n/a |
| `announcements/{id}` | One sent announcement: `title`, `body`, `audience`, `deepLink`, `by`, `day`, `sent`, `at` | admins through functions | server | per policy |
| `legalHolds/{uid}` | A legal hold on a member: `caseRef`, `reason`, `by`, `at`. Apart from the account, so the member cannot see it | owner through functions | server, through `adminLegalHold` | when lifted, or with the account |
| `legalRecords/{id}` | A legal record: `kind` ('chat'), `chatId`, `users`, `names`, `messages` (count), `reason`, `caseRef`, `by` (owner uid, or 'legal_hold'), `at`, `path` (the copy in Storage under `legal/`, canonical JSON), `fingerprint` (SHA-256 of that file) | owner through functions | server | until the owner deletes it; outlives the accounts |
| `qa/{id}` | A question to a scholar: `category`, `madhab` (hanafi, shafii, maliki, hanbali, legal for a legal expert, or advisor for a relationship advisor), `text`, `public`, `status` (review, open, answered, published, declined, removed), `askedAt`, `assignedTo`/`assignedAt` (the scholar writing it), `answer` (`body`, `references` of `type`/`source`/`detail`, `scholar` uid, `name`, `title`, `madhab`, `at`), `draft` and `returnNote` (an answer sent back), `declineReason`, `listed` (published and public), `publishedAt`, `helpful`, `reports`, `seeded`. Never who asked. Subcollection `reports/{hash of the reporter's uid}` | members through `qaList`/`qaGet`; scholars and staff through functions | server | an answered public question stays after its asker leaves; the rest goes with the account |
| `qaOwners/{id}` | Who asked question `id`: `uid`, `at`. Read only by the server, so a question can be shown to its asker and nobody else learns who asked | server | server | deleted with the account |
| `support/{uid}` | The member's chat with our team: `lastText`, `lastFrom` (member, team), `lastAt`, `waiting`, `waitingSince`, `unreadMember`, `createdAt`. Subcollection `messages/{id}`: `from`, `text`, `at` | the member; admins through functions | server; the member may set `unreadMember` to 0 | deleted with the account |
| `scholars/{uid}` | A scholar, legal expert or relationship advisor the owner verified: `email`, `name`, `title`, `madhab` (or legal, or advisor), `studies` (up to 6: `course`, `place`, `year` or null), `work` (up to 6: `role`, `place`, `from` and `to` or null; none for an advocate), `institution` (the places in one line, for builds before 18), `showInstitution` (members see these only then), `about`, `languages`, `city`, `enrolment` and `barCouncil` (advocates), `paid`, `trusted` (answers publish without a check), `active`, `answered`. The `scholar` claim opens their pages in the app and their queue on the admin website | owner through functions | owner through functions | email and everything on their page deleted with the account, the name stays with the answers |
| `expertInvites/{email}` | A page waiting for an expert who has not signed in yet, by the encoded email. The same fields as `scholars/{uid}`. Moved there by `expertJoin` or `adminSession` once the email is proved | owner through functions | server | until taken up or taken back |
| `agents/{uid}` | Someone who brings people: `phone`, `name`, `city`, `gender`, `note` (only for admins), `active`, `points`, `live` (profiles that earned points), `addedAt`, `addedBy`. The `agent` claim opens their page in the app | the agent and admins, through functions | server | deleted with the account, or by an admin |
| `agentInvites/{phone}` | An agent who has not signed in yet, by the number (+91…). The same fields without points. Moved to `agents` by `expertJoin` | admins through functions | server | until taken up or taken back |
| `agentReferrals/{hash}` | One person an agent added. The id is a SHA-256 of the number, which is not stored. `agent`, `status` (waiting, joined, refused), `createdAt`. While waiting: `name`, `gender`, `age`, `city`, `state`, `hint` (last 4 digits), `expiresAt` (14 days). After a yes: `uid`, `name`, `city`, `share`, `joinedAt`, `done`, `points`. After a no: only `expiresAt` (90 days) | the agent, without the uid, and admins, through functions | server | when it ends, or with either account |
| `bans/{hash}` | A banned phone number or email: `kind`, `hint` (a masked form), `reason`, `by`, `member` (a hash of the uid), `at`. The id is a SHA-256 of the normalised value. Checked by `submitProfile` | admins through functions | server | until lifted; outlives the account |
| `events/{id}` | A member's history: `uid`, `type`, `other?`, `at` and a few details. Never message words, numbers or payment details. See `FIREBASE_SECURITY.md` | staff through functions | server | until account deletion |
| `drafts/{uid}` | Member's working profile. The permanent address is `homeCity`, `homeState`, `homeCountry`; the current one is `workCity`, `currentState`, `currentCountry`, the same as the permanent one while `workSameAsHome` is true. Optional `brothers`, `sisters`, `smoking`, `fitness` (texts from the app's lists) and `interests` (up to 8). The old `siblings` text stays for older profiles | owner, reviewer | owner | deleted with account |
| `submissions/{uid}` | Reviewed snapshot with `version` | reviewer through functions | server | deleted with account |
| `accounts/{uid}` | Stage, quotas, entitlement, verified phone, credits and boosts (below). `expert` (true while they may answer questions). `staff` (`admin`, `reviewer` or `none`, only for someone who has or had a role on our team), so an open app shows or closes the Team page at once; it gives no power. `agent` (true while they are an agent, false once switched off). `agentLink` (`name` of the agent this member said yes to, and `share`: counts, status or none). **The member can read all of it**, so nothing they must not know belongs here | owner | server | deleted with account |
| `accounts/{uid}/documents/{type}` | Verification state and `paths`. `previous`: up to 5 earlier uploads, newest first, each with `paths`, `status` (rejected, resubmission_required, or replaced when nobody had decided), `reason`, `submittedAt`, `reviewedAt` | owner | server | deleted with account |
| `accounts/{uid}/consents/{category}` | Policy version, timestamps, purpose | owner | server | deleted with account |
| `accounts/{uid}/notifications/{id}` | In-app notifications. Opening the list marks them seen: `read`, `readAt`, and `expireAt` a day later | owner | server; owner sets only `read`, `readAt`, `expireAt` | a day after it is seen (TTL on `expireAt`); with the account |
| `accounts/{uid}/devices/{token}` | Push tokens | owner | server, through `registerDevice`; the owner may delete one | deleted with account |
| `accounts/{uid}/settings/notifications` | Which pushes the member wants, and `lang` | owner | owner | deleted with account |
| `accounts/{uid}/qaHelpful/{qa}` | That the member marked an answer helpful, so they count once: `at` | server | server | deleted with account |
| `accounts/{uid}/blocks/{other}` | Blocks made | server | server | deleted with either account |
| `accounts/{uid}/hidden/{other}` | "Don't show" | server | server | deleted with account |
| `accounts/{uid}/viewed/{other}` | Free view record | server | server | deleted with account |
| `accounts/{uid}/potd/{other}` | Past profiles of the day (`target`, `day`, `at`), so none is picked twice | nobody (server only) | server | deleted with either account |
| `accounts/{uid}/visitors/{viewer}` | Who opened this member's full profile: `viewer`, `at`, `firstAt`, `count`. Read only through `listVisitors`, which gives free members times and Premium members cards | nobody (server only) | server, through `recordVisit` | deleted with either account; not written while the viewer browses privately |
| `accounts/{uid}/bookmarks/{other}` | Saved profile, id only, at most 200 | owner | server | deleted with either account, or by a block |
| `profiles/{uid}` | Published card, with `reportCount`. `location` is the permanent city and state; `workCity`, `currentState` and `currentCountry` the current address (an older draft without a current state gets the permanent one unless `workSameAsHome` was off). `interests`, `smoking`, `fitness` on the card; `family.brothers` and `family.sisters` with the other family details, for matches only | nobody directly, served through functions | server | deleted with account |
| `proposals/{from}_{to}` | Proposal state machine | the two people | server | deleted with account |
| `contactRequests/{from}_{to}` | Contact request state, with the `month` and `creditSource` of the credit it took. `refunded` and `refundedAt` once the credit came back | the two people | server | deleted with account |
| `contactShares/{pair}` | Shared verified numbers | the pair | server | deleted on close |
| `accounts/{uid}/journeys/{other}` | The member's private steps with one match: `istikhara`, `decision` (yes or no), `updatedAt` | owner | server, through `saveJourney` | deleted when the conversation ends, and with either account |
| `matches/{pair}` | Match with counters. For the journey: `talkedAt`, `answered.{uid}`, `meetingAt`, `agreedAt`, and `journey.{uid}`, the member's own step. `status` is `active`, `waiting`, `closed` or `lapsed`; a block is `closed` too, because both people can read this | the pair | server, members set own read marker and journey step | see `FIREBASE_SECURITY.md` |
| `matches/{pair}/messages/{id}` | Messages: `sender`, `text`, `sentAt`. From a family member also `waliOf` (whose family), `senderName`, `relationship`. A line about family access has `sender` 'system', `system` ('wali_on' or 'wali_off'), `waliOf`, `relationship` | the pair while active; family with `read_chats` through the server | sender (only the three plain fields), server | see `FIREBASE_SECURITY.md` |
| `matches/{pair}/answers/{uid}` | Important Questions | participant after answering | owner | with the match |
| `matches/{pair}/meetings/{id}` | Proposed and agreed meeting times: `at`, `mode`, `notes`, `proposedBy`, `status`, `replaces` | the pair while active | server | with the match |
| `family/{member}` | Guardian names | member, guardians | server | deleted with account |
| `family/{member}/memberships/{uid}` | Permissions and relationship | member, that guardian | server | deleted with account |
| `family/{member}/invitations/{id}` | Hashed code, phone hash, expiry, status | member | server | expires |
| `family/{member}/history/{id}` | Append-only permission history | member | server | minimal, per policy |
| `family/{member}/shortlist/{profile}` | Shared summaries | circle with permission | server | deleted with account |
| `familyLinks/{uid}/circles/{member}` | Circles a guardian belongs to | that guardian | server | deleted with account |
| `reports/{reporter}_{target}` | Report: `reason`, `details`, `context`, `status`, and `ref`, a random reference. Staff only ever see `{target}.{ref}`, never the document id, because it names the reporter | reviewers through functions | server | see `FIREBASE_SECURITY.md` |
| `auditLogs/{id}` | Privileged action record: `actor`, `action`, `target`, `detail`, `at`. Read on the admin website by admins | admins through functions | server | per policy |
| `staff/{uid}` | Our team, on the admin website and in the app: `email`, `role` (`admin`, `reviewer` or `none`), `owner`, `addedBy`. The role itself lives in the custom claims | admins through functions | server | until removed |
| `staffInvites/{email}` | An invitation to the team, for an email nobody has proved yet: `email`, `role`, `by`, `at`, `expiresAt` (14 days), `madeAccount` (we made the empty sign-in). Taken up by `adminSession`, or by `expertJoin` in the app | admins through functions | server | until taken up or taken back |
| `purchases/{sha256}` | One store transaction | owner | server | kept for payment obligations |
| `creditLedger/{id}` | Credit movements | owner | server | kept for payment obligations |
| `deletionRequests/{uid}` | Deletion job state, no personal data. `requestedBy` is `member` or `admin` | owner | server | minimal completion record |
| `inviteCodes/{code}`, `inviteClaims/{uid}` | Member invites | server | server | removed with account |
| `rateLimits/{action}_{uid}` | Short-lived counters | server | server | deleted by itself (TTL on `expiresAt`) |
| `familyInviteIndex/{hash}` | Finds an invitation from its code | server | server | removed when used |
| `subjectConfirmations/{hash}` | Confirmation by the person a family profile is about | server | server | deleted with account |
| `familySubjects/{uid}` | Links a subject to the profile they confirmed | server | server | removed on withdrawal |

### Moderation fields on `accounts/{uid}`

| Field | Meaning |
|---|---|
| `held` | A reviewer, or three open reports, took the profile out of discovery |
| `suspended`, `suspendedReason`, `suspendedBy`, `suspendedAt` | An admin stopped the member signing in. Lifting it deletes all four |

`creditLedger` entries from the admin website have the reason `admin_grant`, with `by` and
`reason`. An approved invite writes `invite_reward` (with `friend`) for the inviter and
`invite_welcome` (with `inviter`) for the friend.

### Personality quiz

`accounts/{uid}.personality` is `type` (`organiser`, `spirited`, `planner` or `dreamer`), `e` and `p`
(scores from -8 to 8), `at`, and `answers` (the 8 choices). Only the member and the server read the
answers. `profiles/{uid}.personality` holds only `type`, `e` and `p`, and goes on the card others
receive. Written by `savePersonality`, and copied to the profile again at every approval.

### Partner preferences on `profiles/{uid}` and `drafts/{uid}`

`partnerMinAge`, `partnerMaxAge`, `partnerMaritalStatuses`, `partnerSects`, `partnerCaste`,
`partnerCasteStrict`, `partnerStates` (up to 10 state names) and `partnerStatesStrict` (only with states). Unset means any. They are copied from the draft at first approval, then
changed only by `updatePartnerPrefs`, which writes both documents and needs no review. They are
stripped from every card another member receives.

### Credits and boosts on `accounts/{uid}`

| Field | Meaning |
|---|---|
| `creditMonth`, `creditsSpent` | Credits taken from the monthly allowance, in that month. Resets each month |
| `purchasedCredits` | Bought and earned credits still unspent. Never expire; reduced when spent |
| `bonusProposalDay`, `bonusProposalsToday` | Extra proposals bought for that day |
| `bonusPendingLimit`, `bonusPendingUntil` | Extra waiting proposals, until that time |
| `bonusViewKey`, `bonusProfileViews` | Extra free profile views, in that view window |

A credit is taken from the allowance first, then the wallet. The allowance is
`monthlyContactCredits`, or `premiumMonthlyContactCredits` while Premium. A refund returns it to the bucket
recorded on the request. Every wallet and boost movement is in `creditLedger`.

`accounts/{uid}/settings/notifications` also holds `lang` (`en`, `hi` or `hinglish`), the
language pushes are written in.

## Storage

| Path | Reader | Writer |
|---|---|---|
| `photos/{uid}/{file}` | owner | owner, create and delete, JPEG, PNG or WebP, under 10 MB |
| `published/{uid}/{photoId}` | server, viewers through signed URLs | server. A clean JPEG, 1440 pixels at most, without the place it was taken |
| `published/{uid}/{photoId}-blur.jpg` | the blurred copy of a masked photo, shown until a match | server |
| `verification/{uid}/{type}/{file}` | server, reviewers through signed URLs | owner, create only, image or PDF, under 10 MB |

## Denormalisation

| Field | Source | Kept consistent by |
|---|---|---|
| `matches.lastMessage`, `lastMessageAt`, `unread` | messages | `onMessageCreated` trigger |
| `profiles.verified`, `verifiedDocs` | documents | `reviewDocument` |
| `profiles.reportCount`, `held` | reports | `reportProfile`, `resolveReport` |
| `profiles.partnerMinAge`, `partnerMaxAge`, `partnerMaritalStatuses`, `partnerSects`, `partnerCaste`, `partnerCasteStrict`, `partnerStates`, `partnerStatesStrict` | draft, at first approval | `updatePartnerPrefs` writes the profile and the draft together. Never in a card |
| `profiles.premiumUntil` | `accounts.premiumUntil` | Every grant and refund (`validatePurchase`, store notifications, admin grant) writes both. The card shows only `premium: true/false`, never the date |
| `profiles.blurPaths` | `profiles.photoPaths`, when the profile is masked | `reviewProfile`, `submitProfile` (go live) and `updatePrivacy` make the blurred copies. Never in a card |
| `profiles.madhab` | draft, at each approval | `reviewProfile` and go live copy it like every other field |
| `family/.../shortlist` | profiles, frozen at share time | removed on account deletion |

## Indexes

All composite indexes are in `firebase/firestore.indexes.json`. A change to a query in
`functions/src` must include its index in the same commit.

## Migrations

The real project `nikah-prod` has had real and test members since November 2026, so old data must keep working:

- **Only add fields. Never rename or remove one** while old apps are still in use.
- Read a new field with a default, because old documents do not have it.
- `WardProfile.fromDraft` still understands drafts from the first seven-step form.

No big data migration has been needed so far.

`emulatorStore` is used only by the tests, as a fake Google Play. It is not in the real project.
