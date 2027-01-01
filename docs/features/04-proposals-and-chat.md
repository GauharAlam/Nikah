# 4. Proposals and chat

How two people go from a first proposal to a conversation.

```mermaid
flowchart TD
  A[A sends a proposal] --> B{What does B do?}
  B -->|accepts| M[Match]
  B -->|declines| X[Final. A cannot ask again]
  B -->|no answer in 30 days| Y[Expired]
  A -->|changes their mind| Z[Withdrawn]
  C[B also sends one to A] --> M
  M --> R{Does A have room for a chat?}
  R -->|yes| O[Chat opens]
  R -->|no, 4 chats already| W[Waits up to 7 days for room]
  W -->|A makes room| O
  W -->|no room in time| L[Match lapses]
  O -->|either person| E[Conversation ends, with a kind note]
  O -->|no message for 30 days| E
```

---

## Proposals

**What it is.** One person asks another if they are open to nikah. Nothing personal is shared yet.

**Rules**

| Rule | Default | Setting |
|---|---|---|
| Proposals a day (free members) | 5 | `proposalsPerDay` |
| Proposals waiting at one time (free members) | 15 | `pendingLimit` |
| Days before a proposal expires | 30 | `proposalExpiryDays` |

- Only to a live profile of the other gender, and never to someone blocked.
- Sending the same proposal twice does nothing the second time.
- **A decline is final.** The same person cannot send another one.
- If both people send one, they match at once.
- Only the sender can withdraw. Only the receiver can accept or decline.
- After a withdrawal, both people show in each other's Today again, and the sender may propose
  again. Only **Not for me** hides a profile.
- Premium has no daily or waiting limit. Two small products raise them for free members.
- A person with no room for a new chat must make room before sending or accepting.

- The person who was declined is told "One of your proposals was answered", never why.

**The Proposals tab** has two lists, Received and Sent. The dark teal card at the top shows how many
proposals are left today, as a ring that empties, and the contact credits, which open the wallet when tapped. Contact requests are answered here too.

A tap on the person on any card opens their full profile (from build 18; before that only the small arrow in Sent did), so a
member can read it first. *Accept* and *Decline* are on that page too. Opening a profile answers nothing, but it counts as a
visit, as anywhere else.

**Code**

| Part | File |
|---|---|
| Server | [proposals.ts](../../functions/src/proposals.ts) |
| Allowed changes | `canTransition`, `actorAllowed` in [rules.ts](../../functions/src/rules.ts) |
| Screen | [proposals_screen.dart](../../lib/screens/proposals_screen.dart) |
| App state | [connections_controller.dart](../../lib/features/proposals/connections_controller.dart), [proposal.dart](../../lib/models/proposal.dart) |

## Match

A match opens when a proposal is accepted, when both sent one, or when contact details are shared and
both have room. It opens a chat, shares the full name, employer and family details with each other,
and starts the nikah journey.

## The limit of 4 conversations

**Why.** So people talk seriously to a few, not lightly to many.

- The limit is `activeChatLimit` (4). **Premium does not change it.**
- If the person who proposed is full when the other accepts, the match waits `chatWaitDays` (7) for
  them to make room. If they do not, it lapses and both are told.
- A chat with no message for `chatIdleDays` (30) closes by itself. If the two shared numbers, it stays
  open, because they probably moved to the phone. It also stays open once both said yes at the end of their journey.
- When a chat closes, the oldest waiting match opens by itself.

When someone is full, a sheet shows who they are talking to, who is waiting for room, and a button to
end one conversation.

**Code.** `openMatch`, `chatSlots` and `openWaitingChats` in [shared.ts](../../functions/src/shared.ts),
`tidyChats` in [chats.ts](../../functions/src/chats.ts) (runs once a day),
[chat_limit_sheet.dart](../../lib/widgets/chat_limit_sheet.dart).

## Ending a conversation

Either person can end it at any time. It cannot be undone. The other sees a short, kind note ("closed
with respect") and **never** the reason. After that nobody can write.

The closed chat says why it closed: you ended it, they ended it, it was quiet too long, it could not
start in time, or our team closed it.

**Code.** `unmatch` in [safety.ts](../../functions/src/safety.ts), the closing texts (`ChatEnd`) in
[chat_screen.dart](../../lib/screens/chat_screen.dart).

## Chat

**What it is.** Text messages between two matched people.

- **Only text.** No photos, no phone numbers and no links (nor emails or social media names). See below.
- Up to 2,000 letters. A message cannot be edited or deleted.
- **Ticks.** A clock while it is sent, one tick when sent, and two **blue** ticks once the other person has read it. The
  second tick is drawn and turns blue as it happens. The list of chats shows the same ticks.
- A message that was not sent turns red and shows "Not sent" with a "Tap to retry" button.

**How it looks.**
- At the top: their photo in a teal ring, their name, a gold crown if they are Premium, and a line
  under the name. That line says "Active now" (with a softly pulsing dot) or "Active today" only when
  the server says so; otherwise "Your match on MyQalb". We never make up an online status. Tapping
  the name opens their profile.
- Behind the messages: a soft teal wash with a faint pattern of eight-point stars.
- Your messages are teal bubbles, theirs are white. Messages one after another from the same person,
  within 5 minutes, sit close together, and only the last has a tail.
- "Today", "Yesterday" or the date sits between days.
- New messages spring up from their own corner; older ones are simply there when the chat opens. The send button
  grows and turns teal once there is text, its paper plane flies off when you send, and the box gets a gold border while
  you type. Phones set to reduce motion get no animation.
- One to three emoji alone are shown large, without a bubble.
- When you read older messages, a round button takes you back to the newest.
- Before the first message, a card says "Say salam to {name}".
- The **list of chats** has a teal ring around the photo and a number for unread messages, and a dot only for someone
  who is active now.
- **Personality.** If the other person took the personality quiz, their type follows the line under
  their name. Under the header, when both took it, a strip says "86% personality fit · Sara is a
  Lively Spirit"; tapping it shows both types and two short notes. If you have not taken it, the strip
  invites you to (it can be closed for that visit). If only they have not, nothing shows. See
  [Personality quiz](02-profile-and-review.md#personality-quiz).
- The reply-idea row sizes itself to the text, so the words are never cut off, even with large
  text turned on in the phone settings.
- The notification says only "You have a new message", never the words or the sender.
- **Our staff never read chats.** They can see that a chat exists and how many messages it has, not the
  words. The only exception is a locked legal record made by the owner, see
  [ADMIN_GUIDE.md](../ADMIN_GUIDE.md).
- More than 300 messages a day from one account creates a report for the team.

**How it works.** The app writes the message straight to Firestore. The security rules allow it only
for the two people in an open match. Then `onMessageCreated` updates the unread number and sends the
notification.

**Code.** [chat_screen.dart](../../lib/screens/chat_screen.dart),
[chat_screen_parts.dart](../../lib/screens/chat_screen_parts.dart),
[chat_tab_screen.dart](../../lib/screens/chat_tab_screen.dart) (the list),
[chat_composer.dart](../../lib/widgets/chat_composer.dart) (the box),
[chat_ticks.dart](../../lib/widgets/chat_ticks.dart),
[chat_controller.dart](../../lib/features/messaging/chat_controller.dart),
[messaging.ts](../../functions/src/messaging.ts).

### Your wali in this chat

This is for men, and for chats where [her wali is not needed](#her-wali-in-a-new-chat).

**Every such chat asks once, before the first message: do you want your wali in this chat?** Choosing is compulsory. Adding
is the member's choice, so there are two buttons: *Add my wali* and *Continue without a wali*. Until one is chosen the
box to write in is not there.

- *Add my wali* opens a sheet: let in someone already in Family Circle, or invite a new person. Closing the sheet without
  doing either is not a choice, and the question stays.
- The family icon at the top of the chat opens the same sheet later, to add someone or take it back.
- **The permission covers all of the member's open chats,** not only this one, and the sheet says so.
- The choice is remembered on the phone for each chat. A new phone asks again.
- The server does not ask. Someone on an older app can write without the question.

What a wali can do in a chat is in [07-family.md](07-family.md#chats-only-if-the-member-allows-it).
**Code.** `_WaliChoice` in [chat_screen_parts.dart](../../lib/screens/chat_screen_parts.dart) and
[wali_sheet.dart](../../lib/widgets/wali_sheet.dart).

### Her wali in a new chat

With the admin setting `requireWali` on (it is **off** at first, see [SETTINGS.md](../SETTINGS.md)), a new chat needs the
woman's wali. Until then **nobody** writes: not her, not him, and not his family.

```mermaid
flowchart LR
  A[A match opens] --> B{Is her wali<br/>already in her chats?}
  B -- Yes --> C[Both can write]
  B -- No --> D[The chat waits.<br/>She sees Add my wali, he sees why]
  D --> E[Her wali enters the code] --> C
  C -- She takes away the last one --> D
```

- **An invitation is not enough.** Her wali has to join, with *Read and write in my chats*.
- **Only a man of her family counts:** father, brother, uncle or guardian (*Guardian* is also for a grandfather). Her mother,
  sister, aunt or *Other* can be in her chats, but the chat still waits. The relation is what she chose in the invitation;
  nobody checks it.
- When the wali joins, the chat opens by itself and he gets a notification.
- She sees the waiting chat under *Needs your attention* on Journey too.
- **Only new chats.** The rule is written on a chat when it opens. Chats from before the setting was on never change.
- **Not for a profile her family runs**, because then the family writes itself.
- A waiting chat takes one of the four places, and closes after `chatIdleDays` like any quiet chat.
- **Numbers wait too.** While the chat waits, nobody can ask for a number or say yes to an older request. No credit is used. A
  Google Meet link in the note of a meeting waits as well.
- The server and the security rules check it. In an app older than build 19 the message shows "Not sent"; the notification still
  tells her to add her wali.
- Turning the setting off opens every chat that waits.

**Code.** `waliTerms` and `openMatch` in [shared.ts](../../functions/src/shared.ts), `syncWali` in
[family.ts](../../functions/src/family.ts), `waliReady` in [firestore.rules](../../firebase/firestore.rules). On the match:
`waliFor` (whose wali) and `waliIn` (is one in it). Who counts: `WALI_RELATIONSHIPS` in
[rules.ts](../../functions/src/rules.ts) and `waliRelationships` in [backend.dart](../../lib/data/backend.dart). In the app: `_WaliNeeded` in
[chat_screen_parts.dart](../../lib/screens/chat_screen_parts.dart).

### No numbers, no links

A phone number, link, email or social media name cannot be sent. The reason shows above the box while the person types,
and the send button waits. To share a number, there is the [contact request](#contact-request).

- It is checked three times: in the app, in the security rules, and on the server for a family member's message. So an
  old app cannot get round it; its message shows "Not sent".
- Numbers written with spaces or dashes, in Hindi or Arabic digits, or said in words ("nau aath saat…"), are found too. Ages, heights, dates and salaries
  are fine.
- **It cannot stop everything.** Someone can split a number over several messages or hide it in a clever way. The
  [scam warning](#scam-warning) and reports are for that.

**Code.** [chat_text.dart](../../lib/services/chat_text.dart), `chatTextProblem` in
[rules.ts](../../functions/src/rules.ts) and `onlyText` in [firestore.rules](../../firebase/firestore.rules). All three
must say the same; `test/fixtures/chat_text_cases.json` tests the app and the server with the same list.

## Reply ideas

Up to 4 short replies above the keyboard. Tapping one puts it in the box; **nothing is sent by
itself**.

They are made **on the phone** by fixed rules, from the words in the other person's last message. No AI
and no server sees the chat. After 10 messages, the ideas start to bring in the families. Every idea
is written by us and has a Hindi and a Hinglish version.

**Code.** [reply_suggestions.dart](../../lib/services/reply_suggestions.dart).

## Scam warning

A red banner in the chat when the other person writes about:

- money, UPI or bank details
- investment or crypto
- pressure, or asking for an OTP

It looks at the other person's messages among the last 30, on the phone, and nothing is sent anywhere.
It only warns; it never blocks a message. The report button is at the top of the chat.

**Code.** [scam_detector.dart](../../lib/services/scam_detector.dart).

## Contact request

**What it is.** A way to ask for someone's phone number and email, **only after a proposal is
accepted** and the chat is open. The button "Ask for their number" shows only then.

**How it works**
1. The asker spends **1 credit**. Monthly credits are used first, then bought credits.
2. The other person sees the request in the Proposals tab and in the notification list.
3. If they accept, **both** get each other's number, or the email of someone who has no number. A chat opens too if both have room.
4. If they decline, or do not answer in `contactExpiryDays` (14), the credit comes back.

**Rules**
- Proposal first. Without an accepted proposal and an open chat, the server refuses the request.
  This includes a chat still waiting for a free place, so numbers never get round the chat limit.
- In a chat that waits for [her wali](#her-wali-in-a-new-chat), numbers wait as well.
- Numbers are shared only while the chat is open. If it ended before the answer, accepting is refused;
  declining still works, and the credit comes back when the request ends.
- Members pay only for a yes.
- A decline is final.
- A member can turn off contact requests in Settings.
- If the answer is yes but the person has no number, only the email is shared.
- Asking again while a request waits costs nothing.
- A block closes the request and gives the credit back.
- Shared details are kept in their own record, `contactShares`. When the conversation ends, the record is deleted.

**Code.** [contacts.ts](../../functions/src/contacts.ts),
[contact_details_screen.dart](../../lib/screens/contact_details_screen.dart).

## How to change something here

| To change | Do this |
|---|---|
| A limit or a number of days | Admin website → Settings. No new build |
| The kind note | `unmatch` in `safety.ts`, and the same words for the push in `localizePush` (`rules.ts`) |
| The reply ideas or scam words | The two service files above. A new build is needed |
| What counts as a number or link | The three places above, and the shared list of cases |
| Who may write a message | [firestore.rules](../../firebase/firestore.rules), then test and deploy |
