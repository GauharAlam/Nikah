# MyQalb Admin

The staff website: review profiles and documents, handle reports, look into fraud, find members,
and, for admins, suspend, delete, give credits, manage the team and change limits.

It has no power of its own. Every action is a Cloud Function in `functions/src/admin.ts` (plus
`review.ts`, `safety.ts`, `legal.ts` and `qa.ts`) that checks the caller's role and writes
to `auditLogs`. Staff never read private messages. The one exception is a legal record, which
only the owner can make, for a legal case, and which is audited. See `docs/SAFETY_ESCALATION.md`.

## What it does, and who can do what

**The full guide, page by page, is [docs/ADMIN_GUIDE.md](../docs/ADMIN_GUIDE.md).** In short:

| Role | Can |
|---|---|
| Reviewer | Check profiles, documents, reports and new questions. Hide a profile. Look at members |
| Admin | Everything above, plus suspend, delete, credits, bans, team, settings, announcements, products, payments and the audit log |
| Owner | Everything above, plus scholars, legal records and legal holds |
| Scholar | Only the questions of their madhab. Never who asked, and nothing about members |

## Owners

Emails in `ADMIN_EMAILS` become admins the first time they sign in here. Put them in
`functions/.env.nikah-prod` (git ignores it), then deploy functions:

```
ADMIN_EMAILS=you@gmail.com,partner@gmail.com
```

Owners then add everyone else on the Team page. Someone new is invited: they get the role when they
prove the email is theirs, with Google or with the link we email.

## Signing in

Google, or email and password. There is no sign-up. Password sign-in needs the Email/Password
switch in Firebase, see [DEPLOYMENT.md](../docs/DEPLOYMENT.md#email-and-password). How it is kept safe:
[FIREBASE_SECURITY.md](../docs/FIREBASE_SECURITY.md#roles).

## Run it

```sh
cd admin && npm install
npm run dev:emulators   # against local emulators: firebase emulators:start --project demo-nikah
npm run dev             # against the real project, using .env.local
npm test                # the small logic: checks, bulk, catalog, funnel, history, legal, qa
npm run e2e:seed && npm run e2e   # the whole site in headless Chrome, see docs/TESTING.md
npm run build
```

With the emulators, sign in with a test account from `e2e/seed.cjs`. The emulators send no email: an
emailed link is printed in their terminal.

`.env.local` (git ignores it) holds the Firebase web app settings:

```
VITE_FIREBASE_API_KEY=...
VITE_FIREBASE_AUTH_DOMAIN=nikah-prod.firebaseapp.com
VITE_FIREBASE_PROJECT_ID=nikah-prod
VITE_FIREBASE_STORAGE_BUCKET=nikah-prod.firebasestorage.app
VITE_FIREBASE_APP_ID=...
VITE_FIREBASE_MESSAGING_SENDER_ID=...
```

Get the values with `npx --prefix functions firebase apps:sdkconfig WEB <app-id>`.

## Deploy

Live at **https://nikah-prod-admin.web.app** since 2026-11-15. It is the `admin` hosting target,
site `nikah-prod-admin`. The Firebase web app is "Nikah Admin":

```sh
npx --prefix functions firebase deploy --only hosting:admin
```

Once, in the Firebase console: **Authentication → Settings → Authorized domains → Add**
`nikah-prod-admin.web.app`, or Google sign-in is refused.

Staff are signed out when the browser closes. The site sends `noindex` and refuses to be framed.

## Look

Colours and styles are in `src/styles.css`, the menu and each page's colour in `src/nav.ts`. The
rules are in [DESIGN.md](../docs/DESIGN.md#the-admin-website). `public/logo.png`,
`public/favicon.png` (the browser tab) and `public/mark.svg` (the banner and the sign-in page) are written by
`python3 tool/brand/render_brand.py --sites`; do not edit them by hand.
