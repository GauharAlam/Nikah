# 1. Start and sign in

Everything a person sees from opening the app for the first time until they have a profile.

```mermaid
flowchart TD
  A[Open the app] --> B[Welcome animation]
  B --> C{Signed in?}
  C -->|no| D[Two welcome pages, once per phone]
  D --> N[New, or coming back?]
  N --> E[Google, phone number or email]
  C -->|yes| P{Email and password set?}
  E --> P
  P -->|no| Q[Set them, once]
  Q --> F
  P -->|yes| F{Where are they?}
  F -->|scholar, lawyer or advisor| X[Their questions]
  F -->|our team, no own profile| T[Team page]
  F -->|an agent| Y[The people they bring]
  F -->|an agent added them| Z[Yes or no] --> G
  F -->|new| G[Quick start]
  G --> H[Congratulations screen]
  H -->|Create now| I[Full profile form]
  H -->|Later| J[Look around]
  F -->|profile not finished| J
  F -->|waiting or sent back| K[Review status]
  F -->|approved| L[Pledge once, then Today]
```

**Someone the owner added as an expert** goes to their own pages, never to quick start. The app asks the server once
(`expertJoin`) right after sign-in, before any page opens. See
[06](06-ask-a-scholar.md#for-the-person-who-answers).

**Someone on our team** without a profile of their own goes to the Team page in the same way. With a profile the app opens on
Today as always, and *Team* is a row on the Me tab. Nobody chooses how to sign in: the server knows who they are. See
[13](13-for-our-team.md).

**An agent**, added by our team with a mobile number, goes to their own page in the same way. **Someone an agent added** first says yes or
no to that agent, before an email and password or quick start. Both must sign in with that number. See [14](14-agents.md).

`guardRoute` in [app_router.dart](../../lib/app_router.dart) makes all of these decisions. If a
person lands on a wrong screen, look there first.

---

## Welcome animation

**What it is.** The logo rises and the name appears each time the app starts.

**Rules**
- It lasts about 3.6 seconds. A tap skips it.
- It does not play if the phone asks for less motion.
- It stays until the app knows if the person is signed in, so a blank loading screen never shows.

**Code.** [app_intro.dart](../../lib/widgets/app_intro.dart). Tests turn it off with
`NikahApp(intro: false)`.

## Welcome pages

**What it is.** Two pages shown once on a new phone: what MyQalb is for, then why it is safe
(serious, verified, private, family). They have a Skip button and a language button.

**Code.** `WelcomePages` in [welcome_screen.dart](../../lib/screens/welcome_screen.dart). The phone
remembers that they were seen (`welcomeSeen` in the store).

## Sign in

**What it is.** The first real screen asks one thing: *Create account* or *Sign in*. It also has the language button
and links to the terms and the privacy policy.

Both buttons open the same page, with the same order: *Continue with Google*, *Continue with phone number*, *Continue
with email*. The email and password fields open only after *Continue with email* is tapped. *Sign in* also has *Forgot
password?*. A link at the bottom changes from one to the other, and keeps what was typed.

**A wrong button does no harm.** Google and a phone number open the old account if there is one, from either page. For an
email that already has an account, *Create account* says so.

**How phone sign-in works**
1. The person types their number. India (+91) is already chosen, and needs 10 digits.
2. Firebase sends a 6-digit SMS code.
3. The person types the code. They can ask for a new one after 30 seconds.

Google is listed first because it is free. Every SMS code costs money.

**Code**

| Part | File |
|---|---|
| First screen | [landing_front_screen.dart](../../lib/screens/landing_front_screen.dart) |
| Create account, and Sign in | [email_signin_screen.dart](../../lib/screens/email_signin_screen.dart) |
| Phone number and code | [phone_signin_screen.dart](../../lib/screens/phone_signin_screen.dart) |
| Google's logo | [google_logo.dart](../../lib/widgets/google_logo.dart) |
| Firebase calls | [firebase_backend.dart](../../lib/data/firebase_backend.dart) |
| Session state | [session_controller.dart](../../lib/features/session/session_controller.dart) |

**Demo build.** The code is always `123456`. A release build never has this.

## Email and password

**What it is.** The email is the username. The password has at least 10 characters. Passwords are kept by Firebase; we
never see or store them.

**Joining with an email**
1. The person types an email and a password.
2. We email a link. The page *Check your email* waits, and checks again when they come back to the app.
3. Until the link is opened, the account can do nothing: anyone can type any address.

**Everyone sets them once.** With the admin setting `requirePassword` on, nothing else opens until the account has both.
This is for old members too.

| They joined with | What they do |
|---|---|
| Email | Nothing more |
| Google | Choose a password. Google has already proved the email |
| Phone number | Type an email and a password, then open the link we send |

After that, every way they have used opens the **same** account. The page has *Chat with our team* and *Use another account*, so
nobody is stuck.

**Why the link comes first.** If a phone member mistypes their email and it is a stranger's, that stranger could sign in with
Google and land in the member's account. So the address goes on the account only after the link is opened. Until then it
sits on a separate, empty account (`startLoginEmail`), which is deleted when the proof is used.

**Forgot password?** on the sign-in page emails a link. It also works for someone who only used Google. It never says if
an email has an account.

**Later changes.** *Settings → Email and password* sends a link to change the password. The email itself cannot be changed
in the app.

**Turning it on.** `requirePassword` is off at first. Follow the steps in
[DEPLOYMENT.md](../DEPLOYMENT.md#email-and-password). If it is turned on before Firebase allows passwords, nobody can pass
the page. Build 17 and older do not know the setting and carry on as before.

**Code**

| Part | File |
|---|---|
| The page everyone passes once | [login_details_screen.dart](../../lib/screens/login_details_screen.dart) |
| What is still missing | `loginStep` in [remote_app_store.dart](../../lib/providers/remote_app_store.dart), used by `guardRoute` |
| Proving an email, setting a password | `startLoginEmail`, `setLoginPassword` in [account.ts](../../functions/src/account.ts) |
| Refusing an email nobody proved | `isUnprovedPassword` in [rules.ts](../../functions/src/rules.ts), and both rules files |

## Finding an old account

**The problem it solves.** A person joins with their phone number, gives their email, and later
signs in with Google. That would make a second, empty account.

**How it works**
1. Quick start calls `findMyAccount`. It looks for an older account with the same email.
2. If there is one, a card says "You already have an account" and shows a hint, such as
   `+91•••••••542` or `s•••@gmail.com`. It never shows the full number or email.
3. If the person agrees, `leaveEmptyAccount` removes the new empty account, and they sign in to the
   old one. Google is then added to the old account, so both ways work from then on.

**Rules**
- Only a proved email counts, by Google or by our link. A typed email is never enough.
- Only an empty account can be removed this way: no quick start, no profile, not under review.

**Code.** [quick_start_screen.dart](../../lib/screens/quick_start_screen.dart),
[account.ts](../../functions/src/account.ts).

## Quick start

**What it is.** One short page after the first sign-in, so a person can look around in a minute.

**It asks for**
- the name of the person who wants to marry
- an email (needed; saved in small letters)
- a mobile number (optional, unless the admin setting `requirePhone` is on)
- who they are looking for: a bride or a groom
- who the profile is for: myself or a family member
- the date of birth of the person getting married

Looking for a bride means the profile is for a man, and the other way round. The answers are saved in
`drafts/{uid}` with `quickStart: true`, and the full form starts already filled with them.

### Old enough to marry

**A bride must be 18 or over, and a groom 21 or over**, the ages for marriage in India. We never ask "are you 18?", as anyone
can say yes. The app works the age out from the date of birth.

- Someone younger sees a red message with the two ages, *Log out* and *Delete Account*. They see no profiles, and nothing
  they typed is saved. They can correct a wrong date.
- The calendar shows recent years too. Hiding them would tell a person which year to choose.
- An account from before this question gives the date once, the next time the app opens, and then goes on to Today.
  Members who are already live are not asked.
- The server checks too: `previewIntroductions` shows nobody to someone too young, and a profile with such a date cannot be
  sent or approved. A date that is missing is only refused once *Oldest app build allowed* is 20 or more, because older apps
  do not ask for it.
- A person can still type a false date. Only the team can see that, on the ID. The team page and the admin website mark a
  bride of 18 to 20 and a groom of 21 to 23 as *very young*.
- The setting `minAge` can raise both ages, never lower them.

**Code.** [marriage_age.dart](../../lib/models/marriage_age.dart), `oldEnough` in
[app_store.dart](../../lib/providers/app_store.dart), `_draftRoute` in [app_router.dart](../../lib/app_router.dart), and
`minAgeFor`, `ageProblem` and `lookAroundProblem` in [rules.ts](../../functions/src/rules.ts).

**For a wali.** At the bottom, *I have a family code* opens the family page, so a father who came only to help does not
have to fill this in. See [07-family.md](07-family.md#family-circle).

**Code.** [quick_start_screen.dart](../../lib/screens/quick_start_screen.dart).

## Congratulations screen

Shown once after quick start, with confetti. Two buttons: *Yes, create now* (the full form) and
*Later, let me look around first*.

**Code.** [registered_screen.dart](../../lib/screens/registered_screen.dart), route
`/quick-start/done`.

## Looking around before a profile

**What it is.** A person without a profile can open the tabs and see real people, with limits.

**Rules**
- Only for someone [old enough to marry](#old-enough-to-marry).
- Up to 15 profiles of the side they are looking for.
- **No photos, ever.** The server does not send them.
- Nothing is recorded. It does not count as a view or a visit.
- At most 30 calls an hour per person.
- Any real action (proposal, photos, full profile, search, filters, save, chat) opens a sheet:
  "Create your profile to continue".
- If they tried to send a proposal, the app remembers it and offers it again when their profile is
  live.

**Code**

| Part | File |
|---|---|
| The list of profiles | `previewIntroductions` in [discovery.ts](../../functions/src/discovery.ts) |
| "Is this person looking around?" | `isExplorer` in [app_store.dart](../../lib/providers/app_store.dart) |
| The sheet | [create_profile_gate.dart](../../lib/widgets/create_profile_gate.dart) |
| The "Complete your profile" page | [start_profile_screen.dart](../../lib/screens/start_profile_screen.dart) |

The limit of 15 is `PREVIEW_LIMIT` in [rules.ts](../../functions/src/rules.ts).

## Opening a shared profile link

**What it is.** A member can share a profile. The link looks like
`https://nikah-prod.web.app/p/<id>`.

**How it works**
1. The web page shows **nothing** about the member. It only has *Open in MyQalb* and a download button.
2. In the app, the link is remembered until the person has an approved profile.
3. Then the profile opens. If they had to wait, it is also put in Saved profiles.

**Code**

| Part | File |
|---|---|
| The web page | [p.html](../../public/p.html) |
| The Android link | [AndroidManifest.xml](../../android/app/src/main/AndroidManifest.xml) |
| Keeping the link | `sharedProfileId` and `guardRoute` in [app_router.dart](../../lib/app_router.dart) |
| Opening it later | `_openShared` in [home_shell.dart](../../lib/screens/home_shell.dart) |

**Not finished.** Tapping the link opens the web page first, not the app. To open the app directly,
the app's signing fingerprint must be in `public/.well-known/assetlinks.json`. See
[OPEN_ITEMS.md](../OPEN_ITEMS.md).

## Update screen and maintenance screen

**What it is.** The team can stop old versions of the app, or pause the whole app, from the admin
website.

| Admin setting | What the member sees |
|---|---|
| `minAppBuild` | "Please update MyQalb" if their build number is lower |
| `maintenance` | "MyQalb will be back shortly" |

**How it works.** The app reads `config/status`, which anyone can read, even before sign-in. The app
underneath stays as it was and comes back when the screen is lifted. If the document is missing or
cannot be read, the app opens normally, so a mistake can never lock everyone out.

**Code.** [status_gate.dart](../../lib/widgets/status_gate.dart). The build number is
`AppConfig.build` in [app_config.dart](../../lib/config/app_config.dart) and must match the number
after `+` in `pubspec.yaml`. A test checks this.

## Moving around the app

**Five tabs** on a frosted bar at the bottom: **Today, Proposals, Journey, Community, Me**.

- A gold pill sits behind the open tab. Tapping another tab makes it **glide** there (for example right to left,
  from Me to Today) instead of jumping. On the way it stretches a little and turns see-through, like glass; it is
  solid gold again when it lands. The tab it lands on grows slightly and its label turns bold. Phones set to
  reduce motion get no glide. Only the bar moves; the page changes at once.
- **A tab always opens on its main page.** If you leave Journey while Activity is open, then tap Journey again, you see
  Journey, not Activity. The same goes for Premium and Wallet in Me, and for questions in Community. The old page goes
  at once, with no closing animation.
- **One exception: Ask a question.** If you go to another tab while writing a question, it is still there when you
  come back. Tapping Community once more, or back, leaves it.
- The number on Proposals is how many proposals wait for an answer.
- The number on Journey is how many new visitors there are.
- Back on any tab goes to Today. Back on Today asks "Press back again to exit", so the app never
  closes by accident.

Scholars, lawyers and advisors have three tabs on the same bar: **Questions, My answers, My page**.

**Code.** [home_shell.dart](../../lib/screens/home_shell.dart), [expert_shell.dart](../../lib/screens/expert/expert_shell.dart), and
the bar in [glass_tab_bar.dart](../../lib/widgets/glass_tab_bar.dart). The pages inside a tab use
[tab_page.dart](../../lib/widgets/tab_page.dart), so they can close without an animation. Pages add space at the bottom with
`tabBarInset()` so the bar never hides the last item.

## Languages

English, Hindi and Hinglish. The language button is on the welcome pages, the sign-in screen and in
Settings. Notifications are also sent in the chosen language.

**Code.** All words are in [app_strings.dart](../../lib/l10n/app_strings.dart), as
`'English text': ['Hindi', 'Hinglish']`. Screens use `tr('English text')`. A test fails if a text has
no translation.
