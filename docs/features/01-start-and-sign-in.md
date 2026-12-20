# 1. Start and sign in

Everything a person sees from opening the app for the first time until they have a profile.

```mermaid
flowchart TD
  A[Open the app] --> B[Welcome animation]
  B --> C{Signed in?}
  C -->|no| D[Two welcome pages, once per phone]
  D --> E[Sign in: Google or phone number]
  C -->|yes| F{Where are they?}
  E --> F
  F -->|new| G[Quick start]
  G --> H[Congratulations screen]
  H -->|Create now| I[Full profile form]
  H -->|Later| J[Look around]
  F -->|profile not finished| J
  F -->|waiting or sent back| K[Review status]
  F -->|approved| L[Pledge once, then Today]
```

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

**What it is.** Two pages shown once on a new phone: what Nikah is for, then why it is safe
(serious, verified, private, family). They have a Skip button and a language button.

**Code.** `WelcomePages` in [welcome_screen.dart](../../lib/screens/welcome_screen.dart). The phone
remembers that they were seen (`welcomeSeen` in the store).

## Sign in

**What it is.** The first real screen. It has three buttons: *Continue with Google*, *Join with
phone number*, and *Already have an account? Sign in*. It also has a "How it works" sheet, the
language button, and links to the terms and the privacy policy.

**How phone sign-in works**
1. The person types their number. India (+91) is already chosen, and needs 10 digits.
2. Firebase sends a 6-digit SMS code.
3. The person types the code. They can ask for a new one after 30 seconds.

Google is listed first because it is free. Every SMS code costs money.

**Code**

| Part | File |
|---|---|
| Sign-in screen | [landing_front_screen.dart](../../lib/screens/landing_front_screen.dart) |
| Phone number and code | [phone_signin_screen.dart](../../lib/screens/phone_signin_screen.dart) |
| Firebase calls | [firebase_backend.dart](../../lib/data/firebase_backend.dart) |
| Session state | [session_controller.dart](../../lib/features/session/session_controller.dart) |

**Demo build.** The code is always `123456`. A release build never has this.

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
- Only an email proved by Google counts. A typed email is never enough.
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

Looking for a bride means the profile is for a man, and the other way round. The answers are saved in
`drafts/{uid}` with `quickStart: true`, and the full form starts already filled with them.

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
1. The web page shows **nothing** about the member. It only has *Open in Nikah* and a download button.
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
| `minAppBuild` | "Please update Nikah" if their build number is lower |
| `maintenance` | "Nikah will be back shortly" |

**How it works.** The app reads `config/status`, which anyone can read, even before sign-in. The app
underneath stays as it was and comes back when the screen is lifted. If the document is missing or
cannot be read, the app opens normally, so a mistake can never lock everyone out.

**Code.** [status_gate.dart](../../lib/widgets/status_gate.dart). The build number is
`AppConfig.build` in [app_config.dart](../../lib/config/app_config.dart) and must match the number
after `+` in `pubspec.yaml`. A test checks this.

## Moving around the app

**Five tabs** on a frosted bar at the bottom: **Today, Proposals, Journey, Community, Me**.

- A green pill sits behind the open tab. Tapping another tab makes it **glide** there (for example right to left,
  from Me to Today) instead of jumping. On the way it stretches a little and turns see-through, like glass; it is
  solid green again when it lands. The tab it lands on grows slightly and its label turns bold. Phones set to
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

**Code.** [home_shell.dart](../../lib/screens/home_shell.dart). The pages inside a tab use
[tab_page.dart](../../lib/widgets/tab_page.dart), so they can close without an animation. Pages add space at the bottom with
`tabBarInset()` so the bar never hides the last item.

## Languages

English, Hindi and Hinglish. The language button is on the welcome pages, the sign-in screen and in
Settings. Notifications are also sent in the chosen language.

**Code.** All words are in [app_strings.dart](../../lib/l10n/app_strings.dart), as
`'English text': ['Hindi', 'Hinglish']`. Screens use `tr('English text')`. A test fails if a text has
no translation.
