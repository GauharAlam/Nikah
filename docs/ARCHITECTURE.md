# Architecture

## System

```mermaid
flowchart LR
  subgraph Device
    UI[Screens] --> S[AppStore interface]
    S --> C[Feature controllers]
    C --> B[Backend interface]
    B --> FB[FirebaseBackend]
    S -. debug only .-> DS[DemoAppStore]
  end
  subgraph Browser
    AW[Admin website, admin/] --> AU2[Google sign-in]
  end
  AW -->|callable, staff roles| CF
  FB -->|callable| CF[Cloud Functions]
  FB -->|read, own writes| FS[(Firestore)]
  FB -->|own uploads| ST[(Storage)]
  FB --> AU[Firebase Auth]
  CF --> FS
  CF --> ST
  CF --> AU
  CF --> FCM[Cloud Messaging]
  CF --> Stores[Apple and Google stores]
  FCM --> Device
```

**The rules:**

1. Every decision with consequences runs in a Cloud Function. Security rules are the
   boundary, and route guards are only for navigation.
2. A client writes only its own draft, read markers, journey step, answers, messages, and
   device tokens.
3. The server is the only source of truth for stage, claims, quotas, credits and
   entitlement.
4. Screens never touch Firebase. They talk to a controller; a controller talks to
   `Backend`.
5. The admin website has no power of its own and reads nothing directly. Every staff action is
   a callable that checks the role and writes to `auditLogs`.

## Flutter layers

| Layer | Location | Responsibility |
|---|---|---|
| Screens and widgets | `lib/screens`, `lib/widgets` | Rendering and local UI state |
| Feature controllers | `lib/features/*` | One `ChangeNotifier` per feature |
| Interface | `lib/providers/app_store.dart` | What screens see while they migrate to controllers |
| Production facade | `lib/providers/remote_app_store.dart` | Delegates to controllers |
| Demo | `lib/providers/demo_app_store.dart` | Debug-only local simulation, never in release |
| Backend interface | `lib/data/backend.dart` | The contract with the server |
| Implementation | `lib/data/firebase_backend.dart` | Firebase |
| Models | `lib/models` | Data and serialisation |

`lib/features` holds only what has been extracted. Files are not moved for their own sake.

## Backend

`functions/src/rules.ts` holds pure decision logic with no Firebase dependency, so each rule
has a unit test. The other modules hold Firebase code and call into it, one module per feature:
`profiles`, `review`, `discovery`, `proposals`, `contacts`, `messaging`, `meetings`, `family`,
`invites`, `safety`, `account`, `purchases` and `admin`. All run in `asia-south1`.

## Application start

```mermaid
flowchart TD
  A[Native splash] --> B[Firebase init]
  B -->|config missing| X[Setup required screen]
  B --> C[Restore auth session]
  C -->|signed out| L[Landing]
  C -->|signed in| D[Load account and draft]
  D -->|load failed| R[Retry screen]
  D -->|reviewer or member| E{Review stage}
  E -->|draft| S[Start or resume onboarding]
  E -->|submitted| W[Review pending]
  E -->|changes requested or rejected| F[Reason and edit]
  E -->|approved| P{Pledge accepted}
  P -->|no| Q[Approval pledge]
  P -->|yes| H[Home tabs]
  E -->|deleting| Z[Deletion status]
```

While this runs, a welcome animation (`lib/widgets/app_intro.dart`) plays over the router
once per cold start: the logo rises from where the native splash drew it, then the name and a
short tagline appear. It lasts about 3.6 seconds, a tap skips it, and it is skipped entirely
when the phone asks for reduced motion. It stays until the session is restored (or start-up
fails), so the plain loading screen never flashes, then fades out. Tests build `NikahApp`
with `intro: false`; `test/widget/app_intro_test.dart` covers the intro itself.

## Sign-up, looking around, and review

1. **Sign in** with a phone OTP (India only) or Google.
2. **Quick start** (`/quick-start`): name, email (required), a verified mobile number (Google
   sign-ins verify one there), who they are looking for, and who the profile is for. Saved to
   the draft with `quickStart: true`, so the full profile form starts pre-filled.
3. **Looking around** (`AppStore.isExplorer`): the tabs open. Today calls
   `previewIntroductions`: up to 15 profiles of the side they look for, **never with photos**,
   nothing recorded as a view or visit. Any real action (proposal, photos, full profile,
   search, filters, saving, chat) opens the "Create your profile to continue" sheet. A proposal
   they tried is remembered and offered again once they are live.
4. **Live at once, reviewed after.** `submitProfile` publishes the profile immediately
   (`reviewPending` on the account, `live` on the submission) and notifies everyone in `staff`.
   The review queue marks it "Live · not checked": approving marks it checked, asking for
   changes or rejecting takes it down. Edits by live members are still checked before they are
   shown. The admin setting **Review before profiles go live** (`reviewBeforeLive`) switches
   back to approval first. A family-run profile always waits until the person confirms it.

## Look and navigation

The app has its own identity, chosen on 2026-11-15 so it no longer resembles the reference
app (see `docs/REFERENCE_ANALYSIS.md`, whose colours and six-tab layout it used to copy).

- **Colours: Midnight & Gold.** Tokens live in `lib/theme/app_theme.dart`: `night`, `midnight`
  and `brand` (midnight blue), `gold`/`goldAccent` (the logo), `rose` (terracotta, for
  proposals and hearts) and `paper` (warm background). Screens never hard-code colours.
- **Type.** Plus Jakarta Sans for text, DM Serif Display (`AppTheme.serif`) for page titles
  and names. Both are bundled with their OFL licences.
- **The arch.** `lib/widgets/arch.dart` draws the pointed arch of the logo. Photos, avatars
  and badges use `ArchFrame`; section breaks use `StarRule`.
- **Five tabs** on a floating midnight bar (`lib/screens/home_shell.dart`):

| Tab | Route | Screen |
|---|---|---|
| Today | `/home/discovery` | Daily introductions, swiped up for the next |
| Proposals | `/home/proposals` | Proposals received and sent, contact requests. Badge: proposals waiting |
| Activity | `/home/activities` | Profile visitors, the timeline and alerts. Badge: visitors since last look |
| Journey | `/home/matches` | Each match with its journey step |
| Me | `/home/profile` | Own card, membership at `/home/profile/membership`, grouped settings |

`/home/premium` was a tab once. Notifications already sent still link there, so it redirects to
membership, and back returns to Me. `/home/matches/activity` redirects to the Activity tab.

**Scheduled notifications** (`functions/src/suggestions.ts`, times in IST). Each records what it
sent first, so a rerun sends nothing twice, and none names anyone on the lock screen.

| Job | When | Who | What |
|---|---|---|---|
| `sendProfileOfDay` | Daily 19:00 | Live members active in 30 days | The best unseen two-way fit (score 60 or more), never repeated. Free to view, leads Today for 24 hours with a gold tag. Nothing is sent when nothing fits well |
| `remindPendingProposals` | Daily 11:00 | Receivers of proposals closing within two days | One reminder per proposal |
| `sendWeeklyDigest` | Sunday 10:00 | Live members active in 30 days | One notice when members approved this week fit them both ways |
| `nudgeUnfinishedProfiles` | Daily 12:00 | Sign-ups from two to three days ago with no submission | One "Finish your profile" nudge |

Profile of the day and the digest can be turned off under "Profile of the day and weekly picks".
At scale, the two member-wide jobs read about 180 profiles per active member; move them to a
queue before the member count reaches the tens of thousands.

**Profile visitors.** Opening a full profile calls `recordVisit`; repeat visits within six hours
count once, and the visited member is notified at most every twelve hours. `listVisitors` gives
everyone the counts and a Premium member the cards. "Browse privately" (Settings) records no
visits and hides the member's own visitors.

The icon, launch screen and web icons are drawn by `tool/brand/render_brand.py`, which also writes
the logo files of both websites. The marketing site (`landing/`) and the admin site (`admin/`) use
the same tokens and fonts, with a dark mode for the admin site.

## Profile lifecycle

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> submitted: submitProfile
  submitted --> approved: reviewer approves
  submitted --> changes_requested: reviewer asks for changes
  submitted --> rejected: reviewer rejects
  changes_requested --> submitted: member resubmits
  rejected --> submitted: member resubmits
  approved --> approved: edits reviewed
  approved --> held: three reporters
  held --> approved: reviewer releases
  approved --> deactivated: member pauses
  deactivated --> approved: member returns
```

The server snapshots a submission. Approval publishes that snapshot, never the live draft.

## Websites

| Site | Folder | What |
|---|---|---|
| nikah-landing.web.app | `landing/` | Marketing pages and the legal pages. Static; the deletion page calls `requestAccountDeletion` |
| nikah-prod-admin.web.app | `admin/` | The staff website. Every action is a role-checked callable |
| nikah-prod.web.app | `public/` | The first draft of the legal pages. Not deployed |

All three are Firebase Hosting targets in one project, deployed by hand.

## Discovery

`fetchIntroductions` in `functions/src/discovery.ts` chooses who a member sees. The app shows the
result as a vertical, reel-style feed (`lib/screens/discovery_screen.dart`): one profile per
screen, swiped up for the next and down to go back, pulled down on the first card to refresh.

1. **Window.** It reads 60 live profiles of the opposite gender, newest approval first.
2. **Hard rules.** It drops blocks in either direction, existing proposals and matches, hidden
   and inactive profiles, and in nearby mode anyone outside the member's city.
3. **Both sides' preferences.** It keeps a profile only if each person fits the other's partner
   preferences (`mutuallyCompatible` in `rules.ts`): age range, marital statuses and sects, and
   caste when it is strict. An unset preference means any. A sect or marital-status preference
   excludes people who have not given one. A strict caste excludes hidden castes, so a hidden
   caste cannot be inferred.
4. **Filters.** The member's search filters narrow the list further. Premium-only filters are
   dropped for free members.
5. **Rank.** It orders the window by fit, then adjusts (`deckRank`):
   - **Fit** (`matchScore`, shown as the match percent): 40 to 98, from 100 points of shared
     details. Deen 25 (sect 12, prayer 8, practices 5), stage of life 20 (readiness 8, marital
     status 5, children 2, age gap 5), place 20 (same town 20, else same state 12, else same
     country 6), education and work 15 (degree level 8, profession 7), family 10 (values 6,
     type 4), language 5, and 5 when their caste is the one this member said they would like.
     Nothing about looks, income or skin. The card shows `mutualScore`, the lower of the two
     directions, since a proposal needs both to say yes.
   - **New and active** (`rankScore`): +6 if approved in the last week, +6 or +3 if active in the
     last 3 or 14 days.
   - **Complete** (`qualityBonus`): +2 for an about-me of 40 characters, +2 for two photos, +3
     for a checked name proof.
   - **Attention** (`attentionAdjust`): −4 or −8 for a profile with 5 or 10 proposals already
     waiting, so a few profiles are not flooded while others go unseen; and up to −10 for one
     that lets proposals expire unanswered (after 3 answers or expiries). Declining is an
     answer and costs nothing. The counters `pendingIn`, `answeredIn` and `expiredIn` live on
     the profile, move inside the proposal transactions, and never reach another member.
   - **Variety** (`diversify`): never three in a row from the same town while someone from
     elsewhere is among the next few.
6. **Page.** The cursor is `<window start>.<profiles served from it>`, so search pages through
   every ranked result once. A window with nobody to show moves on, up to 3 windows per call.
7. **Near fits.** When the strict deck runs out (not in Nearby), it goes round once more for
   profiles up to 2 years outside the member's own age range, everything else as asked. The
   other person's preferences still hold in full. These cards carry `nearFit: true`, show
   "A little outside your preferences", rank 10 lower, and page with an `n` cursor
   (`n<window start>.<served>`).

Partner preferences live on the member's own `profiles/{uid}`, which only they can read, and
`toPublicCard` strips them. They are copied from the draft at first approval. After that,
`updatePartnerPrefs` changes them at once, with no review, because nobody else sees them.

Ranking is per window, not across the whole collection. That is enough while there are a few
thousand members. Beyond that, precompute a ranked list per member on a schedule, or move to a
search index.

## Admin website

`admin/` is a React and TypeScript site, built with Vite and hosted as the `nikah-prod-admin`
site. Staff sign in with Google; the session ends when the browser closes.

```mermaid
flowchart LR
  Staff --> Site[admin website]
  Site -->|adminSession| Role{role claim}
  Role -->|reviewer| R[review, documents, reports, risk, members, hold]
  Role -->|admin| A[also suspend, delete, grant, team, settings, payments, audit]
  R --> Log[(auditLogs)]
  A --> Log
```

- **Roles** are custom claims: `reviewer`, and `admin`, which also carries `reviewer`. Owners
  listed in `ADMIN_EMAILS` (`functions/.env.nikah-prod`) become admins on their first sign-in, with a
  verified email. Admins give and remove roles on the Team page, recorded in `staff/{uid}`.
- **Nobody acts on their own account**, and staff must lose their role before they can be
  suspended or deleted.
- **Fraud and risk** (`riskScore` in `rules.ts`) scores members from upheld and open reports,
  the message-volume flag, blocks, rejected documents and holds. It never acts by itself.
- **Profile checks** (`admin/src/checks.ts`) warn a reviewer about phone numbers, links, social
  handles and money talk in a profile's text, odd names, ages and missing documents.
- **Suspension** disables sign-in, revokes sessions, removes the `approved` claim and hides the
  profile. Lifting it restores the exact earlier state. A session already open can last up to
  an hour, until its token expires.
- **Deletion** by an admin runs `startDeletion`, the same job as a member's own request.
- **Staff never read private messages.** The owner alone can make a legal record of a
  conversation for a legal case, with a case reference, a fingerprint and an audit entry. See
  `SAFETY_ESCALATION.md`.

## Proposal to match

```mermaid
stateDiagram-v2
  [*] --> pending: sendProposal
  pending --> accepted: recipient accepts, or a crossing proposal
  pending --> declined: recipient declines, or a block
  pending --> withdrawn: sender withdraws
  pending --> expired: scheduler
  accepted --> [*]: match opens
```

A match exists only through `openMatch`, called from a transaction after both sides have
acted. Every terminal state is final.

## Decisions

Recorded in `IMPLEMENTATION_ROADMAP.md`.
