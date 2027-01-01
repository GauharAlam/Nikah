# 9. Safety and privacy

How MyQalb protects people from scams, fake profiles and unwanted attention, and what a member can control.

---

## Report

**Where.** The menu on a full profile, and the top of a chat.

**Reasons:** asked for money; pushed investment or crypto; asked to leave the app quickly; fake profile;
already married; inappropriate photos or messages; harassment. The member can add up to 500 letters.

**Rules**
- The reported person is **never** told who reported them. Our team does not see it either: the ID staff see
  does not name the reporter.
- One member can report another once. 10 reports a day at most.
- When `reportHoldThreshold` (3) **different** members have an open report about someone, their profile is
  hidden by itself until our team looks. They are told "Our team is taking a look", not why.

**Code.** [report_sheet.dart](../../lib/widgets/report_sheet.dart), `reportProfile` in
[safety.ts](../../functions/src/safety.ts). What staff do next is in [ADMIN_GUIDE.md](../ADMIN_GUIDE.md) and
[SAFETY_ESCALATION.md](../SAFETY_ESCALATION.md).

## Block

Blocking works both ways and at once. The two never see each other again, anywhere in the app.

- Open proposals and contact requests between them are closed, and the credit comes back.
- The match closes.
- The other person is not told, and cannot find out: to them it looks like any conversation somebody ended.
- Someone without an approved profile can block only people they have a match, a proposal or a contact request with.
- It can be undone in Settings → Blocked members, but a closed match stays closed.

**Code.** `blockProfile` and `unblockProfile` in `safety.ts`,
[account_screens.dart](../../lib/screens/account_screens.dart).

## Safety Centre

A page with warning signs, safe habits, and what to do after losing money: call the Indian cybercrime
helpline **1930**.

**Code.** [safety_center_screen.dart](../../lib/screens/safety_center_screen.dart). The warning inside chats is
in [04-proposals-and-chat.md](04-proposals-and-chat.md).

## Risk score

The server gives an account 0 to 100 points, so the team knows where to look first. **It never acts by
itself.**

| Sign | Points |
|---|---|
| Each upheld report | 25, up to 40 |
| Each open report | 12, up to 30 |
| Very many messages in a day | 15 |
| Blocked by 3 members or more | 4 each, up to 20 |
| A rejected document | 10 |
| Profile on hold | 10 |
| More than 150 messages today | 10 |
| Used every proposal today | 5 |
| Account less than 3 days old, with any other sign | 10 |

60 or more is high. 30 or more is medium. Only staff see it.

**Code.** `riskScore` in [rules.ts](../../functions/src/rules.ts).

## Privacy switches

*Mask my profile* and *Show my caste* are on the Me tab, under *What others see*. The rest are in Settings & Privacy.

| Switch | What it does |
|---|---|
| Mask my profile | Others see a blurred photo until you match. The details still show |
| Pause my profile | Hides the member from everyone and keeps everything |
| Allow contact requests | Off means nobody can ask for the number |
| App lock | Asks for the phone's own fingerprint, face or passcode when the app opens |
| Nearby discovery | Can be found by home city. Never GPS. Off at the start |
| Show my caste | Off hides it everywhere |
| Show when I am online | Off hides Live |
| Allow sharing with families | Off stops others from sharing this profile with their family |
| Browse privately | Visits are not shown, and the member cannot see their own visitors |
| Show Arabic lines | Only changes how pages look |

**Code.** [settings_screen.dart](../../lib/screens/settings_screen.dart),
[profile_screen.dart](../../lib/screens/profile_screen.dart), `updatePrivacy` in `safety.ts`,
[app_lock.dart](../../lib/services/app_lock.dart).

The photo switch is enforced by the server: it sends no photo link at all. Hiding is never only on the screen.

## What other members can see

| | Before a match | After a match | Never |
|---|---|---|---|
| First name, age, city, education, work | Yes | Yes | |
| Photos | Yes, unless set to "after match" | Yes | |
| Full name, employer, family details | No | Yes | |
| Phone number and email | No | Only after a contact request is accepted | |
| ID and other documents | | | Never |
| Partner preferences | | | Never |

`redactCard` in [discovery.ts](../../functions/src/discovery.ts) and [cards.ts](../../functions/src/cards.ts)
decide this.

## Screenshots

The store build blocks screenshots and screen recording (`BLOCK_SCREENSHOTS=true`). Test builds allow them, so
bugs can be shown.

**Code.** [privacy_shield.dart](../../lib/services/privacy_shield.dart) and the Android
[MainActivity.kt](../../android/app/src/main/kotlin/com/gauharalam/nikah/MainActivity.kt).

## Other protections

- Notifications never show a name or the words of a message.
- Documents open for staff through a link that works for 5 minutes, and every look is logged.
- Photo links for members stop working after 60 minutes.
- A photo on a profile never holds the place where it was taken. The server makes a clean copy without it.
- Photos seen are kept on the phone for 14 days, only inside the app, and are deleted at sign-out.
- Android does not copy the app's data to Google Drive or to a new phone.
- Somebody our team hides or suspends cannot write in a chat from that moment.
- Banned phone numbers and emails cannot send a profile.
- Staff never read chats. The one exception, the owner's locked legal record, is in
  [ADMIN_GUIDE.md](../ADMIN_GUIDE.md).

Technical details are in [FIREBASE_SECURITY.md](../FIREBASE_SECURITY.md).
