# 11. Settings and account

The **Me** tab, the settings page, and leaving MyQalb.

---

## The Me tab

At the top right is the gear for Settings & Privacy. Then, from top to bottom: the member's card with
their **round photo** (initials until they have one), name, city, a gold **Premium** mark for Premium
members, and whether the team checked them; profile strength; membership; then groups of rows. The Me
tab in the bottom bar shows the same round photo, with a number when our team has replied.

At the top right are the headset (the chat with our team) and the gear (Settings).

| Row | Opens |
|---|---|
| Credit wallet | Credits left, the history of every credit, and Buy more ([08](08-premium-and-credits.md#credit-wallet)) |
| Edit Biodata | The full form ([02](02-profile-and-review.md)) |
| Deen and values | Prayer, Quran, lifestyle |
| Partner preferences | Who they hope to meet ([03](03-finding-people.md)) |
| Verification | Documents and the badge |
| Contact details | Their number, how it is shared, and the "How to use MyQalb" help |
| Biodata PDF | A designed page to send to families ([02](02-profile-and-review.md#biodata-pdf)) |
| *What others see*: **Mask my profile**, **Show my caste** | Nothing: two switches, changed right there ([02](02-profile-and-review.md#photos)) |
| Family Circle | [07](07-family.md) |
| Refer and earn | [08](08-premium-and-credits.md) |
| Safety Centre, Saved profiles | [09](09-safety-and-privacy.md), [03](03-finding-people.md) |
| Chat with our team | See [12-chat-with-our-team.md](12-chat-with-our-team.md) |
| How to use the app | Goes to Today and shows the first tips again ([03](03-finding-people.md#first-tips)) |
| The family member I help, or *I have a family code* | See [07-family.md](07-family.md) |
| About & Help | Questions and answers, email support, privacy policy, terms, who made the university logos |
| Sign out | Goes back to the sign-in screen |

**One way into each page.** Notifications open only from the bell at the top right of Today
([10](10-notifications.md)). *Mask my profile* and *Show my caste* are on the Me tab, as members look for them there; the other
privacy switches open only from the gear. Edit Biodata, Partner preferences,
Safety Centre and About are only on the Me tab, not again in Settings. The one exception is the chat with our team: the
headset at the top is quick to find, and the row under *Help* is where many people look.

**Code.** [profile_screen.dart](../../lib/screens/profile_screen.dart),
[about_screen.dart](../../lib/screens/about_screen.dart), the round photo is
[own_avatar.dart](../../lib/widgets/own_avatar.dart) and the Premium mark
[premium_badge.dart](../../lib/widgets/premium_badge.dart).

## Settings & Privacy

From top to bottom:

| Group | What is there |
|---|---|
| Notifications | One switch for each category ([10](10-notifications.md)) |
| Privacy & modesty | Arabic lines, and the switches in [09-safety-and-privacy.md](09-safety-and-privacy.md), except the photo mask and the caste, which are on the Me tab |
| Account | Language, email and password ([01](01-start-and-sign-in.md#email-and-password)), blocked members, download my data, Delete Account |

**Code.** [settings_screen.dart](../../lib/screens/settings_screen.dart).

The last line shows the version, such as "v1.0.0+12". It comes from `AppConfig.version`, and a test checks that it
matches `pubspec.yaml`. The About page shows the same.

## Adding or changing a phone number

A member who joined with Google can add a number from the first step of the profile form. It is checked with
an SMS code before it is saved. After that, both Google and the number open the same account. Without a
number, only the email is shared when they accept a contact request.

**Code.** [phone_signin_screen.dart](../../lib/screens/phone_signin_screen.dart), route `/profile/phone`.

## Download my data

Makes a file (JSON) with everything we hold about the member, and opens the phone's share menu. 3 times a day
at most.

It has: the account, the profile, what they agreed to, document status (not the files), proposals, saved
profiles, their own messages, their questions to scholars, and their history. **Other members are never
named** in it.

**Code.** `exportMyData` in [account.ts](../../functions/src/account.ts).

## Delete account

**In the app:** Settings → Delete Account. **On the web:** the delete page of our website, for people who no
longer have the app.

**How it works**
1. The person must have signed in within the last 10 minutes. If not, the app asks them to sign in again.
2. They are signed out, and their profile is hidden at once.
3. The server deletes in small steps, and remembers each finished step: profile hidden → proposals, contacts
   → chats → family → visits and lists → reports → questions → history → payments → profile → photos and
   documents → sign-in.
4. If a step fails, `retryDeletions` runs every hour and continues from where it stopped.

**What is kept, and why**

| Kept | Why |
|---|---|
| Payment records, with a code instead of the name | The law needs them |
| Reports other members made about them | Safety |
| Answered public questions to scholars | They never had a name |
| The answers of an expert, with their name | Members rely on knowing who answered. Everything else on their page goes |
| A chat under a legal hold | Only when the owner put the account under one |

Instead of deleting, a member can pause the profile.

**Code.** [account_screens.dart](../../lib/screens/account_screens.dart), `STEPS` and `processDeletion` in
[account.ts](../../functions/src/account.ts), the web page
[delete-account.html](../../landing/src/pages/delete-account.html).

> **If you add a new collection with personal data, add it to `STEPS` and to `exportMyData`.** This is easy to
> forget and important.

## What is saved on the phone

Only small things: the language, if the welcome pages were seen, the last filters, the pledge, the app lock
switch, a shared link that waits, and the last madhab chosen. All keys start with `bk_`. Everything else is
on the server.
