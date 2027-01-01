# Deployment

How to put things live: the server, the websites and the app.

## The short version

```sh
npx --prefix functions firebase deploy --only firestore:indexes     # 1. new indexes first, then wait until they are ready
npx --prefix functions firebase deploy --only firestore:rules,storage
npx --prefix functions firebase deploy --only functions             # 2. the server
npx --prefix functions firebase deploy --only hosting:admin         # 3. the websites, one at a time
npx --prefix functions firebase deploy --only hosting:landing
npx --prefix functions firebase deploy --only hosting:public
```

Run these from the main folder. The Firebase tool is installed inside `functions/`, so every command
needs `--prefix functions`. A plain `npx firebase` fails there with "could not determine executable to run".

4. The app comes last, see *Test builds for invited testers* and *Android release* below.

**Nothing goes live by itself.** A commit or a push changes nothing for members. What waits to be deployed is in
[OPEN_ITEMS.md](OPEN_ITEMS.md).

## Where we are

The production project `nikah-prod` exists and the backend is deployed to it (2026-11-14). The
Play Store steps have not been done. First-time Firebase setup is in `SETUP.md`. What already ran
is marked **Done** below, so a second environment can follow the same order.

## Environments

Use one Firebase project per environment, and never share data between them.

| Environment | Project | Build |
|---|---|---|
| Local | `demo-nikah` emulators | `flutter run --dart-define=BACKEND=emulator` |
| Staging | `nikah-staging` | Separate config files, internal testers only |
| Production | `nikah-prod` | `tool/build_release.sh` |

## Before the first deploy

| Item | Status | Owner |
|---|---|---|
| Firebase project `nikah-prod` on Blaze, Android app registered, `google-services.json` added (git ignores it) | Done | You |
| Debug SHA-1 and SHA-256 added. The release key's fingerprints still need adding | Partly done | You |
| Phone and Google sign-in on, SMS limited to India, Firestore and Storage in `asia-south1` | Done | You |
| Final name: **MyQalb**, one word | Done in the code. See [Changing the name to MyQalb](#changing-the-name-to-myqalb) | You |
| Final app id. It is `com.gauharalam.nikah`, and cannot change after the first publish | Please confirm | You |
| Terms, privacy policy, retention periods reviewed by a lawyer | Not done | You |
| Launcher icon and logo | Done: the word qalb as a heart, drawn by `tool/brand/render_brand.py`. Landing artwork is still yours | You |
| Owner of the admin website (`ADMIN_EMAILS`) | Done: set in `functions/.env.nikah-prod` | You |
| Reviewers named, and a real support address | Not done. Reviewers are added on the admin website's Team page | You |
| Real institution list and quota decisions | Not done | You |

## Backend

```sh
(cd functions && npm ci)                        # also installs the Firebase tool
npx --prefix functions firebase login
npx --prefix functions firebase use <project-id>
npx --prefix functions firebase deploy --only firestore,storage,functions,hosting
```

What happened on the first deploy, so the next one goes faster:

- Deploying functions turns on Cloud Functions, Cloud Build, Artifact Registry and Eventarc. The
  three event-triggered functions (`onMessageCreated`, `onNotificationCreated`,
  `onPlayNotification`) failed the first time with an Eventarc permission error, which is normal
  on a new project. Deploying just those three again a few minutes later worked.
- The public website (`hosting:public`) was not part of the first deploy. It is live now, for shared
  links and the APK download, but its old policy pages still carry draft notices.

Then, in the Google Cloud console:

1. Give the Functions service account **Service Account Token Creator**. Without it, signed photo
   and document links fail. **Done** on `nikah-prod`: the account is
   `<project number>-compute@developer.gserviceaccount.com`. On a new project it may not appear in
   the IAM list until it has a role, so use **Grant access** and type it in.
2. Give it Play Developer API access, for purchase checks.
3. Turn on a **TTL policy** for `rateLimits` on the field `expiresAt`.
4. Create the Pub/Sub topic `play-notifications`, and select it in Play Console under Real-time
   developer notifications.

Check that every query works on the real project. Emulators do not enforce composite indexes.

## Configuration

`config/app` holds limits and store products. Write the first version with the script, which takes
both from `functions/src/rules.ts`, so the deployed values match the code:

```sh
cd functions
npx ts-node scripts/init-config.ts nikah-prod --dry-run   # print what would be written
GOOGLE_APPLICATION_CREDENTIALS=/secure/path/key.json npx ts-node scripts/init-config.ts nikah-prod
```

An existing document is left alone unless `--force` is passed. Change values in the console later;
anything left out falls back to the default in `rules.ts`.

| Product id | Kind | Grants |
|---|---|---|
| `nikah_weekly`, `nikah_monthly`, `nikah_quarterly` | Subscription | Premium until the store's expiry date |
| `nikah_credit_single`, `nikah_credits_small` | Consumable | 1 or 5 contact credits that never expire |
| `nikah_daily_intro_boost` | Consumable | 5 more proposals, for the day bought |
| `nikah_pending_limit_boost` | Consumable | 10 more waiting proposals, for 30 days |
| `nikah_unlock_profile` | Consumable | 5 more free profile views, in the current view window |

Create each in Play Console with the same id. Prices live only in the store. 5, 10 and 15 were seen
in the reference app; every other value is a placeholder for you to decide.

### Taking payments

Payment is Google Play Billing only: Play's policy requires it for subscriptions and in-app extras
in an app installed from Play. The app shows Play's own prices and Play's payment sheet (UPI,
cards and so on); the server (`validatePurchase`) checks every purchase with Google before anything
is granted, and refunds arrive through `onPlayNotification`.

The paywall (`lib/screens/plans_screen.dart`) reads everything from Play: one card per subscription
period, sorted shortest first. A Play **offer**, such as a lower first month, shows as the price with
the regular price struck through, and "then ₹X". "Save N%" compares regular prices per month, so an
offer never inflates it. A Premium member gets "Change or cancel in Google Play" instead of a buy
button, so no one pays for two subscriptions at once.

Purchases only work in a build **installed from Google Play** (any test track). A sideloaded APK
shows "Plans are not available". To switch payments on:

1. Upload a signed release (AAB) to the **Internal testing** track in Play Console, and add your
   Google account as a tester and as a **licence tester** (Setup → License testing), so test
   purchases are free.
2. Set up a payments profile (Play Console → Settings → Payments profile) to receive money.
3. Create each subscription under **Monetize → Subscriptions** with the ids above: one base plan
   each, auto-renewing, billing period P1W, P1M and P3M. Set prices in INR. Add an introductory
   offer on a base plan if you want one; the paywall picks it up.
4. Create the one-off extras under **Monetize → In-app products** with the ids above.
5. Let the server ask Google about purchases. Enable the **Google Play Android Developer API** in
   Google Cloud for `nikah-prod`. Then, in Play Console → Users and permissions, invite the account
   the functions run as, `725810090240-compute@developer.gserviceaccount.com`, with **View
   financial data** and **Manage orders and subscriptions**. Without it every purchase fails
   verification.
6. Real-time notifications: create the Pub/Sub topic `play-notifications`, give
   `google-play-developer-notifications@system.gserviceaccount.com` the Publisher role on it, and
   enter the topic in Play Console → Monetize → Monetization setup.
7. Open the admin website → **Products and universities** and check that every id above is listed.
   Until an admin saves that page, the app and the server both use the list in the code
   (`DEFAULT_PRODUCTS`), which has all of them. After it is saved, the app offers only what is
   listed there.

## Websites

Three Firebase Hosting sites, mapped in `.firebaserc`:

| Target | Site | Folder | State |
|---|---|---|---|
| `landing` | https://nikah-landing.web.app | `landing/` (built into `landing/dist`) | Live since 2026-11-15. Marketing pages, plus the **privacy policy, terms and account deletion page**, published as marked drafts |
| `admin` | https://nikah-prod-admin.web.app | `admin/` (built into `admin/dist`) | Live since 2026-11-15. Staff only |
| `public` | https://nikah-prod.web.app | `public/` | Live. Shared profile links (`/p/`), invites (`/ref/`) and the APK download. Its legal pages are superseded by `landing/` |

Deploy one at a time, only when you mean to: `npx --prefix functions firebase deploy --only hosting:landing`.

**Legal pages now live on the landing site.** Use these addresses for Google Play (privacy policy and
account deletion) and in release builds:

| Setting | Value |
|---|---|
| Privacy policy | https://nikah-landing.web.app/privacy |
| Terms | https://nikah-landing.web.app/terms |
| Account deletion | https://nikah-landing.web.app/delete-account |

Before the Play Store listing: a lawyer reviews `landing/src/pages/privacy.html` and `terms.html`,
every "To be confirmed" item is filled, and the draft notices are removed. For the deletion page to
sign people in, add `nikah-landing.web.app` under Firebase Authentication → Settings → Authorized
domains.

To finish the old pages in `public/` (or delete them and keep only the links):

1. Have a lawyer review `privacy.html` and `terms.html`, fill every `[bracketed]` item, and remove
   the `draft-notice` paragraph from each.
2. The support address is the same as on the landing website. If it changes, change it in both places.
3. Put the Play app signing SHA-256 (Play Console → Setup → App signing) in
   `public/.well-known/assetlinks.json`.
4. In Firebase Authentication, add the hosting domain to the authorised domains, so the deletion
   page can send an SMS code. If App Check is enforced, register the website too.
5. `firebase deploy --only hosting`.

`tool/build_release.sh` refuses to build while any of the public files still has a draft notice
or a placeholder.

App Links: `AndroidManifest.xml` already has the intent filter for `https://nikah-prod.web.app/p/`, with
`android:autoVerify="true"`. Only step 3 is missing, so for now a tap on a link opens the web page, and its
button opens the app.

### Our own domain

`myqalbapp.com` was bought at Hostinger on 1 January 2027. Its DNS records are changed there, never the nameservers.

| Address | Firebase Hosting site | Record at Hostinger | Status |
|---|---|---|---|
| `myqalbapp.com` | `nikah-landing` | A `@` → `199.36.158.100`, TXT `@` → `hosting-site=nikah-landing` | Records added, waiting for Firebase |
| `admin.myqalbapp.com` | `nikah-prod-admin` | CNAME `admin` → `nikah-prod-admin.web.app` | Record added, waiting for Firebase |
| `www.myqalbapp.com` | `nikah-landing`, as a redirect | Not added in Firebase yet | Not done |

- Add each address in Firebase → Authentication → Settings → **Authorised domains**. Without it, Google sign-in and the
  password email do not work there, nor does sign-in on *Delete your account*.
- The `web.app` addresses keep working. The app's share links still use `nikah-prod.web.app`.
- When `myqalbapp.com` opens the landing page, change `site` in [build.mjs](../landing/build.mjs) to it, and deploy the landing site.

### Changing the name to MyQalb

The app, websites, admin, notifications and docs say MyQalb in the code. These are changed by hand, in the consoles:

1. Firebase → Project settings → General → **Public-facing name**: `MyQalb`. Sign-in emails use it.
2. Firebase → Authentication → **Templates**: the sender name, and later the sender address on `myqalbapp.com`.
3. Google Cloud → Google Auth Platform → **Branding**: the app name people see when they sign in with Google.
4. **The app id,** before the first Play Store release. A new id needs a new Android app in Firebase, a new
   `google-services.json`, and everyone who tests the app installs it again.

## Admin website

The staff website is in `admin/`. Setup, roles and deployment are in `admin/README.md`. Owners are
set with `ADMIN_EMAILS` in `functions/.env.nikah-prod`, so no service account key is needed.

Staff can also use a password: see the next section. Until it is switched on, Google works as before, and the password
form says it is not switched on.

## Email and password

For members and for staff. In this order:

1. Deploy the **rules and all functions**. Every function checks the sign-in, so a function left behind would refuse members
   who use a password. Do not skip this: the old rules and functions are safe, but they lock those members out.
2. Firebase Console → Authentication → Sign-in method → **Email/Password** → on. Leave *Email link* off.
3. Authentication → Settings → **User actions** → *Email enumeration protection* on. Do **not** untick *Enable create
   (sign-up)*: new app members need it.
4. Authentication → Settings → **Password policy** → require at least 10 characters.
5. Authentication → Templates → **Email address verification** and **Password reset** → check the sender name and the
   words. Send one to yourself and see if it lands in spam.
6. Release the app (build 18). Try it on a real phone: join with an email, and add an email to a phone account.
7. Admin website → Settings → **Email and password required** → on. From now on every member on build 18 sets them once.

## Reviewers (without the admin website)

```sh
cd functions && GOOGLE_APPLICATION_CREDENTIALS=/secure/path/key.json npx ts-node scripts/grant-reviewer.ts <uid>
```

Keep that key outside the repo. The reviewer signs out and back in. Follow
`SAFETY_ESCALATION.md` for reports.

## App Check

Register both apps, then deploy with `ENFORCE_APP_CHECK=true` once real builds are sending tokens.
Turning it on sooner blocks every client.

## Test builds for invited testers

Until the Play Store listing exists, share builds through **Firebase App Distribution**:

```sh
flutter build apk --release --dart-define=BACKEND=firebase
npx --prefix functions firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app <Android app id from google-services.json> --testers "a@gmail.com,b@gmail.com"
```

**Build it alone.** `flutter test` and `make_screens.py` at the same time change a file the build needs, and it fails. An old APK then
stays in the folder, so check the build number: `aapt2 dump badging <apk>`.

Pass the real links, or the app shows `example.com` placeholders. **The first tester build
(1.0.0 (1)) and build 16 were built without them**, so their privacy, terms and support links point to
example.com. Before sharing, check that `strings` on `libapp.so` from the APK shows the real links:

```sh
flutter build apk --release --dart-define=BACKEND=firebase \
  --dart-define=PRIVACY_URL=https://nikah-landing.web.app/privacy \
  --dart-define=TERMS_URL=https://nikah-landing.web.app/terms \
  --dart-define=SUPPORT_EMAIL=myqalbapp@gmail.com \
  --dart-define=APP_LINK=https://nikah-landing.web.app
```

Testers get an email invite and install through App Tester. A build signed with the debug key works
for sign-in only on machines whose SHA fingerprints are in Firebase. Play Billing never works in a
build installed this way, so purchases cannot be tested here.

## Android release

Create a key once, and back it up. Losing it means you cannot update the app.

```sh
keytool -genkey -v -keystore ~/nikah-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias nikah
```

Create `android/key.properties`, which git ignores:

```
storePassword=...
keyPassword=...
keyAlias=nikah
storeFile=/absolute/path/to/nikah-release.jks
```

Add its SHA-1 and SHA-256 to Firebase, then:

```sh
APP_LINK=... SUPPORT_EMAIL=... TERMS_URL=... PRIVACY_URL=... tool/build_release.sh
```

## iOS (not planned for now)

The first release is Android only. iOS code stays in the repo but has never been compiled, and
Apple billing is off. If iOS starts later:

1. Install full Xcode and CocoaPods, run `pod install`, and add `GoogleService-Info.plist`.
2. Add the reversed client id URL scheme, an APNs key, and the Push capability.
3. Set the three Apple secrets, then follow the note at the top of `functions/src/purchases.ts`.
4. Set the App Store Server Notifications URL to `onAppStoreNotification`, version 2.
5. Test the screenshot protection in `AppDelegate.swift` on a device. It has never run.

## Privacy disclosures

Declare these in Play Data safety, and have them checked against the final privacy policy.

| Data | Purpose | Linked to the person | Shared with other members |
|---|---|---|---|
| Name, gender, date of birth, marital status, location at city level | Profile, matching | Yes | Partly, by viewer |
| Religious and caste details, optional | Matching | Yes | Yes, if the member allows |
| Phone number | Sign-in, contact sharing | Yes | Only on an accepted request |
| Photos | Profile | Yes | By the member's setting |
| Government ID, degree and work documents | Review | Yes | Never |
| Live photo with its date, time and rough location | Verification | Yes | Never |
| Messages | Conversations | Yes | With the match only |
| Purchase history | Entitlement | Yes | Never |
| Device token | Notifications | Yes | Never |
| Crash logs and diagnostics (Crashlytics) | App stability | No | Never |

Data is encrypted in transit. Members can delete their account in the app, or at
https://nikah-landing.web.app/delete-account, which Google Play requires.

## Permissions

| Permission | Why |
|---|---|
| Internet | Everything |
| Camera, photos | Profile photos, documents and the live photo |
| Coarse location, while in use | Suggesting a home city, only when the member taps it. And the place of a live photo |
| Notifications | Push |
| Biometric | Optional app lock |

## Release checklist

- [ ] All of `TESTING.md` passes, including device tests
- [ ] Real SMS sign-in, Google linking and push on a physical phone
- [ ] Real purchase, renewal, restore and refund with Play test accounts
- [ ] Signed photo and document links work on real Storage
- [ ] A full deletion on staging, checked by hand
- [ ] Performance on a mid-range Android phone

## Backups

Firestore makes a backup of the whole database every day, kept for 7 days (set up 29 Nov 2026).
Check it with:

```sh
functions/node_modules/.bin/firebase firestore:backups:schedules:list --project nikah-prod
functions/node_modules/.bin/firebase firestore:backups:list --project nikah-prod
```

To restore, create a new database from a backup (it never overwrites the live one), check it,
then point the app at it or copy the needed documents back:

```sh
functions/node_modules/.bin/firebase firestore:databases:restore \
  --backup projects/nikah-prod/locations/asia-south1/backups/<id> --database restored --project nikah-prod
```

Storage (photos and documents) is not part of these backups.

The app signing key is `~/.android/debug.keystore`. A copy and its fingerprints are in
`~/Documents/Nikah-signing-key-backup`; keep another copy off this computer. Without that key,
installed copies cannot be updated.

## Crash reports

Release builds send crashes to Firebase Crashlytics (Console → Crashlytics). Debug and test builds
send nothing.

## Rollback

Firestore and Storage rules: redeploy the previous commit. Functions: redeploy the previous
commit. The app: halt the staged rollout. Keep schema changes additive, so old apps keep working.

## Sharing the app before Google Play

Testers install from Firebase App Distribution. Anyone who signs up through the public invite link
(created in the Console under App Distribution → Testers & Groups → Invite links) joins the
**Early users** group (`early-users`), so send every new build to that group:

```sh
flutter build apk --release --dart-define=BACKEND=firebase \
  --dart-define=PRIVACY_URL=https://nikah-landing.web.app/privacy \
  --dart-define=TERMS_URL=https://nikah-landing.web.app/terms \
  --dart-define=SUPPORT_EMAIL=myqalbapp@gmail.com --dart-define=APP_LINK=https://nikah-landing.web.app
functions/node_modules/.bin/firebase appdistribution:distribute build/app/outputs/flutter-apk/app-release.apk \
  --app 1:725810090240:android:5ecf3ce9997f6729d923e5 --groups early-users --release-notes "..." --project nikah-prod
```

These test builds allow screenshots, so testers can capture problems. Store builds from
`tool/build_release.sh` block them (`--dart-define=BLOCK_SCREENSHOTS=true`); add that flag to a
tester build too once screenshots should be blocked again.

The same APK can also be downloaded by anyone from `https://nikah-prod.web.app/download/nikah.apk`:
copy it to `public/download/nikah.apk` (kept out of git) and run
`firebase deploy --only hosting:public`.

**Shared profile links.** Sharing a profile adds `https://nikah-prod.web.app/p/<id>`. That page
(`public/p.html`, rewritten from `/p/**`) shows nothing about the member: its *Open in MyQalb*
button opens the app when installed, and the download otherwise. Tapping the link itself opens the
app directly only once `public/.well-known/assetlinks.json` holds the app's signing fingerprint.

Raise the build number in `pubspec.yaml` and `AppConfig.build` first, so phones install it as an update. The app is still
signed with the debug key; create a release key before publishing on Google Play.
