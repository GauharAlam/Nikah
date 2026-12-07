# Nikah Admin

The staff website: review profiles and documents, handle reports, look into fraud, find members,
and, for admins, suspend, delete, give credits, manage the team and change limits.

It has no power of its own. Every action is a Cloud Function in `functions/src/admin.ts` (plus the
older reviewer functions in `review.ts` and `safety.ts`) that checks the caller's role and writes
to `auditLogs`. Private messages are never readable here, by design. See
`docs/SAFETY_ESCALATION.md`.

## Roles

| Role | Can |
|---|---|
| Reviewer | Review profiles and documents, decide reports, hold and release profiles, search members, read a member's history, see the fraud list and the test profiles |
| Admin | Everything above, plus suspend, delete, give credits or premium, act on up to 100 members at once, ban and unban numbers and emails, see payments, manage the team, change limits and feature switches, force an update or pause the app, read the audit log |

Nobody can act on their own account. Staff cannot be suspended or deleted until their role is removed.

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
