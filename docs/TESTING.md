# Testing

Tests prove that the app still works after a change. Run them **before every commit**.

## The short version

```sh
flutter analyze && flutter test                 # the app
cd functions && npm run test:unit               # the server's rules, fast
cd functions && npm run test:emulator           # the server on a local Firebase, slower, needs Java
cd admin && npm test && npm run build           # the admin website
python3 tool/check_docs.py                      # the documents
```

## Every kind of test

| Layer | Location | Proves | Command |
|---|---|---|---|
| Static | `analysis_options.yaml` | Lints and types | `flutter analyze` |
| Flutter unit and widget | `test/` | Controllers on a fake server, screens on the production store, the demo | `flutter test` |
| Server logic | `functions/test/rules.test.ts` | Pure decision rules | `cd functions && npm run test:unit` |
| Rules and callables | `functions/test/*.emulator.test.ts` | Security rules and functions, as real users on the emulators | `cd functions && npm run test:emulator` |
| Device | `integration_test/` | The real Firebase SDK on Android, rules and functions together | `tool/integration_test.sh integration_test -d emulator-5554` |
| Admin website logic | `admin/src/*.test.ts` | `checks` (profile warnings), `bulk`, `catalog`, `funnel`, `history`, `legal`, `qa`, `site` (menu, sign-in words, theme, charts) | `cd admin && npm test` |
| Admin website types | `admin/src` | Every page against the server's shapes | `cd admin && npm run typecheck` |
| Admin website in a browser | `admin/e2e/` | Every page and the main actions in headless Chrome, against seeded emulators | see below |
| Marketing site in a browser | `landing/check.cjs` | All nine pages at desktop and phone size, the demo, the scroll story and the menu | `node landing/check.cjs [url]` |
| Documents | `tool/check_docs.py` | Every screen, server function, admin page, setting and collection is written down, and no link is broken | `python3 tool/check_docs.py` |

All Firebase tests use the isolated `demo-nikah` project. Nothing touches a real project.

## What each server test covers

All are in `functions/test/`, ending in `.emulator.test.ts`:

| File | Covers |
|---|---|
| `flow` | The whole way: sign up, approval, proposal, match, chat, contact |
| `rules` | The security rules, for every kind of person |
| `review` | Submitting, reviewing, documents |
| `golive` | Live before review, and looking around without a profile |
| `connections` | Discovery, preferences, proposals, blocks, contact requests |
| `chats` | The limit of four conversations, waiting, quiet chats |
| `meetings` | Meeting times |
| `journey` | The five steps: what ticks by itself, a private yes or no, and the good news to both |
| `family` | Invitations, permissions, a profile made by family |
| `qa` | Questions, scholars, legal experts and relationship advisors |
| `support` | The chat with our team |
| `team` | The Team page: who gets which work, who is told, and a role taken up in the app |
| `agents` | Agents: the invitation by number, adding someone, the yes or no, what an agent never learns, points, and deletion |
| `visitors` | Who visited |
| `suggestions` | Profile of the day, reminders, weekly digest, nudge |
| `history` | The member's history, and the order on Today |
| `purchases` | Buying, refunds, credits, with a fake store |
| `safety` | Reports, holds, limits |
| `account` | Export, pause, deletion |
| `admin` | Roles and the main admin actions |
| `admin-powers` | Many members at once, bans, switches, maintenance |
| `admin-tools` | Announcements, closing a chat, removing a photo, products, universities |
| `legal` | Legal records and holds |
| `security` | Every hole found in the security checks of December 2026, so none comes back |
| `jobs` | The one job of the morning: every part runs, one that fails stops nothing, and there are never more than three jobs |

## What the app tests cover

| Place | Covers |
|---|---|
| `test/unit/` | Store and controllers, page guards, preferences (with partner states), addresses, places, plans, proposals, reply ideas, scam warning |
| `test/unit/translations_test.dart` | Every text has Hindi and Hinglish |
| `test/unit/truthful_copy_test.dart`, `public_site_test.dart` | The app and websites promise nothing false |
| `test/unit/theme_test.dart` | Colours only in `AppTheme`, every text easy to read on its background, and the same colours in Android and the logo |
| `test/unit/launch_security_test.dart` | No backup of the app's data, nothing sent without encryption, no exact location, and drafts and profiles only through the server |
| `test/unit/photo_store_test.dart` | Which photos stay on the phone, for how long, and that sign-out deletes them |
| `test/unit/architecture_test.dart` | Demo data stays out of release, and each account keeps its own data |
| `test/widget/status_gate_test.dart` | Update and maintenance screens, and the same build number in both places |
| `test/unit/university_badge_test.dart` | Every logo has a source written down |
| `test/widget/team_test.dart` | The Team page: who gets in, the lock, and what each decision sends. Every page at 320 wide in every language |
| `test/widget/agent_desk_test.dart` | An agent and the people they add: who gets which page, the form, the yes or no, and what is never shown. Every page at 320 wide in every language |
| `test/widget/accessibility_test.dart` | Pages fit a 320-wide phone with large text, in every language, and buttons are big enough |
| `test/widget/` (the rest) | Welcome, sign-up, saving, Today, the main pages |

## Setup

The emulators need Java:

```sh
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
export PATH="$JAVA_HOME/bin:$PATH"
```

For device tests, start an Android emulator first:

```sh
~/Library/Android/sdk/emulator/emulator -avd flutter_emulator -no-window -no-audio
```

`BACKEND=emulator` then points the app at the host machine through `10.0.2.2`.

`tool/screenshots.sh <dir>` captures the screen every two seconds, for reviewing
`integration_test/app_ui_test.dart` by eye.

## Admin website in a browser

Needs Google Chrome (or set `CHROME_PATH`), and `npm ci` in both `functions/` and `admin/`. Run
in three terminals:

```sh
npx --prefix functions firebase emulators:start --project demo-nikah --only auth,firestore,functions,storage
cd admin && npm run dev:emulators -- --port 5173
cd admin && npm run e2e:seed && npm run e2e
```

It signs in as the test owner, reviews two seeded profiles (one full of scam signs), approves a
document, upholds a report, answers a member who wrote to the team, adds a legal expert and a relationship advisor, deletes the advisor, suspends a member, gives credits, adds a reviewer, changes a limit,
reads the audit log, and checks that a reviewer is turned away from admin pages. It also tries a wrong
password, changes a password, and follows an invitation from the emailed link to a working role. Last, it
checks phone width and dark mode. Each run changes the data, so start fresh emulators and seed again before the
next. Screenshots of every page go to `admin/e2e/shots/`.

## Journeys

| Journey | Where it runs |
|---|---|
| 1 Register to discovery | Device, except that sign-in uses a token instead of a real SMS |
| 2 Proposal, match, chat | Device |
| 3 Decline, no match | Device |
| 4 Family invite, use, revoke | Device, and every denial in `family.emulator.test.ts` |
| 5 Block | Device, and `connections.emulator.test.ts` |
| 6 Contact request | Device |
| 7 Account deletion | Device, and every record in `account.emulator.test.ts` |
| 8 Purchase | `purchases.emulator.test.ts`, with the store simulated |
| 9 Partner preferences and ranking | `connections.emulator.test.ts`: both ways, private, strict caste, partner states first or alone by either address, best match first, every profile paged once |
| 10 Staff work | `admin.emulator.test.ts` and `admin/e2e/`: roles, suspension, grants, deletion, reporter anonymity |

## Rules for new tests

- A security fix starts with a test that fails on the old code.
- A test on the demo store proves nothing about production. Use `RemoteAppStore` with `FakeBackend`.
- A change to a query needs its index in `firebase/firestore.indexes.json`. Emulators do not
  enforce indexes, so a missing one fails only in production.

## What no test here can prove

Real SMS, real push, real App Check, signed URLs on real Storage, real Play purchases, and whether
composite indexes are complete. Real Google sign-in has been seen working on a phone against
`nikah-prod`, but no test runs it.
