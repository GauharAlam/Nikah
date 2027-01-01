# 10. Notifications

What messages the app sends, when, and how to change them.

---

## Two places

| | Where | What it says |
|---|---|---|
| **Push** | On the phone, even when the app is closed | General words only. Never a name, never the words of a message |
| **List** | Inside the app, the bell at the top right of the Today tab, with the unread count | A little more, with a tap to open the right page |

**Rules**
- Turning a category off stops the push. The list inside the app still has it.
- A notification leaves the list one day after it was seen. The database then deletes it by itself.
- Both use the member's language (English, Hindi or Hinglish).
- A tap can only open pages on a fixed list, so a bad link can never open something else.
- A page opens only once. Tapping the bell several times, tapping a notification twice, or a push for
  the page that is already open never stacks copies, so one Back always returns to where you were
  (`AppNav` in [app_router.dart](../../lib/app_router.dart)). A notification for a main tab switches to
  that tab instead of opening on top.
- A tap that also starts the app opens the page once the app knows who is signed in (from build 19). Before, the app only
  opened on its first page.

## How it looks

**On the phone.** The MyQalb logo in the status bar, on a teal circle in the notification. In the phone's settings
the app's notifications are called *MyQalb updates*. The push itself is drawn by Android, so its shape and font follow
the phone.

**In the list**
- At the top, the logo and how many are new, or *You are all caught up*.
- Two groups: **New**, with a teal dot, and **Earlier**. The new ones stay in New while the page is open.
- Each kind has its own icon on a rounded square, a label (Proposal, Match, Message, Meeting, Visitor, Contact, Family,
  Payment, Review, Scholar, Question, Agent, Team) and the time. One from our team says *From MyQalb* and wears the logo.
- An arrow shows on those that open a page.

## Categories

A member can turn each one off in Settings:

| Category | What it covers |
|---|---|
| Proposals | New proposal, an answer, a reminder |
| Matches | New match, chat opened or closed, meetings, a yes from both at the end of the journey |
| Messages | New message |
| Contacts | Contact request and its answer |
| Family | Family Circle |
| Visitors | Someone opened your profile |
| Suggestions | Profile of the day, weekly news, announcements from our team |
| Questions | Only for scholars, lawyers and advisors, on *My page*: a new question for them, and news about their answers |
| Profiles, chats and questions to check | Only for our team, in *Team settings*: something waits for them. See [13](13-for-our-team.md#notifications-for-the-team) |

Some cannot be turned off because they matter: review result, documents, payments, the answer from a scholar or
another expert, a reply from our team, news for an agent (somebody said yes, points came), a new report (for our team), and the reminder to finish a profile.

## When the app sends by itself

All times are India time.

| When | What | Only if | Job |
|---|---|---|---|
| 11 AM daily | "A proposal is waiting for your answer" | It closes within 2 days | `everyMorning` |
| 11 AM daily | "Finish your profile" | The person started but did not finish | `everyMorning` |
| 11 AM on Sunday | "New members match your preferences" | Someone new fits | `everyMorning` |
| 7 PM daily | "Your profile of the day is ready" | There is a fit of 60 or more | `sendProfileOfDay` |

Everything of the morning is one job, because Google gives only three jobs free.

The profile of the day and the weekly one have switches in the admin Settings (`featureProfileOfDay`,
`featureWeeklyDigest`).

The morning job also closes old proposals, old contact requests and quiet chats, and sends the notice for them. All
jobs are listed in [SERVER_FUNCTIONS.md](../SERVER_FUNCTIONS.md).

## Announcements from our team

An admin can write to all members, or to some by gender, city or plan. The website shows how many people will
get it before it is sent. At most 2 a day. See [ADMIN_GUIDE.md](../ADMIN_GUIDE.md).

## How it works

1. A server function calls `notify(...)`. This writes one document in `accounts/{uid}/notifications`.
2. `onNotificationCreated` sees the new document, checks the category, and sends the push.
3. Chat messages do not make a document. `onMessageCreated` sends the push directly, and the number shows on
   the chat.

The app asks for permission to send notifications only after sign-in. Each phone's token belongs to whoever is
signed in on it now, so the last person never gets the next person's news.

**Code**

| Part | File |
|---|---|
| The list screen | [notifications_screen.dart](../../lib/screens/notifications_screen.dart) |
| App state | [notifications_controller.dart](../../lib/features/notifications/notifications_controller.dart) |
| Which pages a tap may open | `safeDeepLink` in [app_router.dart](../../lib/app_router.dart) |
| Icon, colour and name on the phone | `AndroidManifest.xml`, `MainActivity.kt`, and `ic_notification` from [render_brand.py](../../tool/brand/render_brand.py) |
| Icon and label in the list | `_look` in the list screen, `NotificationType.fromServer` in [notification_item.dart](../../lib/models/notification_item.dart) |
| Sending the push | [messaging.ts](../../functions/src/messaging.ts) |
| Words and translations | `PUSH_TEXT` in [rules.ts](../../functions/src/rules.ts), and the same words in [app_strings.dart](../../lib/l10n/app_strings.dart) |
| Daily jobs | [jobs.ts](../../functions/src/jobs.ts) for the morning, [suggestions.ts](../../functions/src/suggestions.ts) for what is sent |

## To add a new notification

1. Call `notify(tx, uid, 'type', 'Title', 'Body', '/page')` on the server.
2. If the type is new, add it to `NOTIFICATION_CATEGORIES` in `rules.ts` and to `NotificationType.fromServer`. Without
   the second it shows as *From MyQalb*.
3. Add the title and body to `PUSH_TEXT`, with the Hindi and Hinglish words, and to `app_strings.dart`.
4. If the page is new, add it to `safeDeepLink`.
