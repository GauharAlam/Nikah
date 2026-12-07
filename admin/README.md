# Nikah Admin

The staff website: review profiles and documents, handle reports, look into fraud, find members,
and, for admins, suspend, delete, give credits, manage the team and change limits.

It has no power of its own. Every action is a Cloud Function in `functions/src/admin.ts` (plus the
older reviewer functions in `review.ts` and `safety.ts`) that checks the caller's role and writes
to `auditLogs`. Staff never read private messages. The one exception is a legal record, which
only the owner can make, for a legal case, and which is audited. See `docs/SAFETY_ESCALATION.md`.

## Roles

| Role | Can |
|---|---|
| Reviewer | Review profiles and documents, decide reports, hold and release profiles, search members, read a member's history, see the fraud list, the test profiles and the funnel, remove one photo or one piece of profile text, close a chat for safety (without reading it) |
| Admin | Everything above, plus suspend, delete, give credits or premium, act on up to 100 members at once, ban and unban numbers and emails, see payments, manage the team, change limits and feature switches, force an update or pause the app, send announcements, edit products and the university list, read the audit log |

| Owner (an admin whose verified email is in `ADMIN_EMAILS`) | Everything above, plus legal records and legal holds, and reviewing their own profile and documents |

Nobody can act on their own account, except that the owner may review their own profile and
documents (the audit entry says "owner, own profile"). Staff cannot be suspended or deleted until
their role is removed.

**Legal records (owner only).** On a member's page, the Legal card asks for a case reference (an
FIR number, a court case, a lawyer's notice) and a reason. *Make legal record* copies a whole
conversation, messages included, with both members' names, emails and phone numbers, and stores
it where only the server can read it, with a SHA-256 fingerprint. The Legal records page lists
them; opening one checks the fingerprint again, and it can be printed or downloaded (the
downloaded file's `sha256sum` is the fingerprint). Making, opening and deleting a record are each
in the audit log. Delete a record when its case is over. *Put on legal hold* means that if this
member, or anyone they chatted with, deletes their account, those conversations are copied into
legal records before they are erased.

**Bulk actions.** On Members, tick members (or press Test profiles, then Select all) and choose
hold, suspend, lift suspension, delete or give credits. Each member is handled as on their own
page; one failure never stops the rest, and the result says what happened. Deleting asks for
`DELETE <count>` to be typed.

**Bans.** Suspending or deleting has a box: "Also stop their phone number and email from being used
to join again". A profile submitted with a banned number or email is refused. The Bans page lists
them, as hints only (the server keeps a hash), and lifts a ban.

**Updates and maintenance.** In Settings. *Oldest app build allowed* makes older builds show an
update screen; the build is the number after `+` in the app version. *Maintenance mode* shows
everyone a "back shortly" screen until turned off. Both work before sign-in, from `config/status`.

**Announcements.** A notification to every live member, or to women or men, one home city, or
Premium members. Count first, then send. At most two a day. Members who turned off suggestion
notifications still see it in the app.

**Funnel.** On the dashboard: how many members signed up, sent a profile, went live, looked,
proposed, matched and shared numbers, in the last 7, 30 or 90 days. Counted from the history, so
it starts from the deploy that added the history.

**Safety tools on a member's page.** Remove one photo, clear one piece of text (About me, work,
employer, family background or location), or close an open chat. The member is told why; for a
chat, both are told the team closed it, never who asked. Nobody reads the chat.

**Products and universities.** Change what each store product gives, add one, or hide it from the
app (a paid purchase is still given). Prices stay in Play Console. Add universities to the pickers
and seals, or hide some; a new university shows its short form on a crest until a logo ships.

**Features.** Nearby, Refer and earn, Profile of the day and the weekly digest can each be switched
off in Settings. The app hides them and the server refuses them.

**Owners.** Emails in `ADMIN_EMAILS` become admins the first time they sign in here. Put them in
`functions/.env.nikah-prod` (git ignores it), then deploy functions:

```
ADMIN_EMAILS=you@gmail.com,partner@gmail.com
```

Owners then add everyone else on the Team page. A person must have signed in to the app or this
site once before they can be added.

## Run it

```sh
cd admin && npm install
npm run dev:emulators   # against local emulators: firebase emulators:start --project demo-nikah
npm run dev             # against the real project, using .env.local
npm test                # the profile checks
npm run e2e:seed && npm run e2e   # the whole site in headless Chrome, see docs/TESTING.md
npm run build
```

With the emulators, a test sign-in form appears (email and password). It is removed from real builds.

`.env.local` (git ignores it) holds the Firebase web app settings:

```
VITE_FIREBASE_API_KEY=...
VITE_FIREBASE_AUTH_DOMAIN=nikah-prod.firebaseapp.com
VITE_FIREBASE_PROJECT_ID=nikah-prod
VITE_FIREBASE_STORAGE_BUCKET=nikah-prod.firebasestorage.app
VITE_FIREBASE_APP_ID=...
VITE_FIREBASE_MESSAGING_SENDER_ID=...
```

Get the values with `npx firebase apps:sdkconfig WEB <app-id>`.

## Deploy

Live at **https://nikah-prod-admin.web.app** since 2026-11-15. It is the `admin` hosting target,
site `nikah-prod-admin`. The Firebase web app is "Nikah Admin":

```sh
npx firebase deploy --only hosting:admin
```

Once, in the Firebase console: **Authentication → Settings → Authorized domains → Add**
`nikah-prod-admin.web.app`, or Google sign-in is refused.

Staff are signed out when the browser closes. The site sends `noindex` and refuses to be framed.

## Look

Midnight & Gold, the app's colours: the tokens at the top of `src/styles.css` match
`lib/theme/app_theme.dart`, with a dark mode that follows the browser. Page titles use DM Serif
Display (`public/fonts`, with its licence). `public/logo.png` is written by
`python3 tool/brand/render_brand.py`; do not edit it by hand.
