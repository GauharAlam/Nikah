# 5. The nikah journey and meetings

What happens between a match and a decision. This is the third tab, **Journey**.

---

## The Journey tab

The home for everyone the member is talking to. From top to bottom:

1. **Needs your attention.** New messages, a contact request, someone waiting for room, or a match who
   has answered the Important Questions before you. Each has one button.
2. **Counts.** Talking, Numbers shared, Need you.
3. **Activity.** Who visited the member's profile. Notifications are not repeated here; they have one home, the bell at
   the top right of Today. Builds before 18 also had a *Timeline* here, which was the same list as the bell.
4. **The matches.** Each card shows the five steps, which are done, what to do next, and two
   buttons: Message and Journey.
5. **Pending** and **Closed** lists.

The chat icon at the top opens the plain list of conversations. A green number on it (from build 18) says how many messages
are not read yet, in all open chats together. It goes down as chats are opened, and is gone when all are read. Messages in
a closed chat, or from someone blocked, are not counted.

**Code**

| Part | File |
|---|---|
| Journey tab | [matches_hub_screen.dart](../../lib/screens/matches_hub_screen.dart) |
| Activity | [activities_screen.dart](../../lib/screens/activities_screen.dart) |
| List of conversations | [chat_tab_screen.dart](../../lib/screens/chat_tab_screen.dart) |

## The five steps

**What it is.** A simple guide from talking to a decision (new in build 18). One step is open at a time, and it shows one
clear button: what to do next. When a step is done, the next one opens.

| Step | How it is done | Who can see it |
|---|---|---|
| 1. Getting to know each other | By itself, once both have written a message. A guardian's message does not count | Both |
| 2. Important Questions | By itself, once you save an answer | Both see *that* the other answered. The answers show after you give yours |
| 3. Families talk | By itself, once the time of an agreed meeting has passed. If they talked outside the app: *Our families have already spoken* | A meeting: both. The button: it ticks only your own step |
| 4. Istikhara | You tap *I have done istikhara* | Only you |
| 5. Decision | *Yes, I want to go ahead* or *No* | Only you, until **both** say yes |

**Rules**
- It is only a guide. No step blocks anything, and any step can be opened in any order.
- **One yes is never shown to the other.** They get no message and see no change, so nobody feels pressed. A no is not
  shown either. The server's reply is the same in every case.
- **When both say yes,** both see a page of good news with the next things to do: plan a family meeting, or open the
  chat. The one who said yes first gets a notification.
- *Yes* asks once more before it is saved, because it may reveal itself at once. Until both have said yes, the answer
  can be changed. After that it cannot; the conversation can still be ended.
- After *No*, the app offers to end the conversation. It uses the usual kind note, never a reason. Nothing ends by itself.
- When a conversation ends, both private notes are deleted. An old yes never counts if the two match again.
- A pair who both said yes keep their chat, also when it is quiet for 30 days.
- The app cannot know that a meeting really took place. It only knows that the agreed time has passed. Cancelling the
  meeting takes the tick away.
- An istikhara or a family talk marked by mistake can be undone.

**Where it is kept**

| What | Where |
|---|---|
| Both have written, who answered, the first agreed meeting, both said yes | `matches/{pairId}`: `talkedAt`, `answered`, `meetingAt`, `agreedAt`. Written by the server |
| "Our families have already spoken" | `matches/{pairId}.journey.{uid}`, written by the member |
| Istikhara and the decision | `accounts/{uid}/journeys/{other}`. Only the owner can read it, and `saveJourney` writes it |

**Older builds.** Until build 17 each person tapped their own step, and the other could see it. Both ways work side by
side: a step tapped there counts here for *Families talk* only. Both need build 18 to say yes.

**Code.** [journey_screen.dart](../../lib/screens/journey_screen.dart),
[journey_questions_screen.dart](../../lib/screens/journey_questions_screen.dart),
[nikah_journey.dart](../../lib/models/nikah_journey.dart), [journey.ts](../../functions/src/journey.ts). Tests:
[journey.emulator.test.ts](../../functions/test/journey.emulator.test.ts).

## The twelve questions

| Topic | Questions |
|---|---|
| Deen | 2 |
| Character | 1 |
| Money | 2 |
| Mahr and nikah | 2 |
| Children | 1 |
| Family | 2 |
| Work | 1 |
| Health | 1 |

**Rules**
- **You see their answers only after you give yours.** This keeps the answers honest. The security rules
  enforce it, not only the screen.
- Answer only what you want to share. One answer is enough to see theirs.
- Each answer can have up to 500 letters, and you can change it later.

Answers are in `matches/{pairId}/answers/{uid}`, one document for each person. Both people and nobody else
in the app can read them.

An answer cannot hold a phone number, link, email or social media name, the same as in the chat.

**To add or change a question,** edit the list `journeyQuestions` in `nikah_journey.dart` and add the Hindi
and Hinglish text in `app_strings.dart`. Do not change the `id` of an old question, or its saved answers
are lost. The server allows up to 40.

**Still needed.** A scholar should check the wording. See [OPEN_ITEMS.md](../OPEN_ITEMS.md).

## Planning a meeting

**What it is.** Agreeing on a time to meet: a video call, a voice call, or in person. **It only agrees the
time.** The app does not host the call or share an address. The two people settle that in their chat.

**Rules**
- Only inside an open match.
- The time must be in the future, up to 90 days ahead. A note can have up to 300 letters, and no
  phone number, link, email or social media name, the same as in the chat.
- **One exception: a video call may have one Google Meet link** in its note. It shows nobody's number. Zoom and all other links are
  refused, and so is anything added behind the link. Once the time is agreed, the button *Open Google Meet* is on it.
- In a chat that waits for [her wali](04-proposals-and-chat.md#her-wali-in-a-new-chat), a time can be agreed, but the link waits too.
- At most 3 unanswered times at once.
- Only the person who was asked can accept, decline or suggest another time.
- The person who suggested it can withdraw it. After it is agreed, either one can cancel.
- For meeting in person, the app suggests a public or family place, and bringing a relative.

**Code.** [schedule_meeting_screen.dart](../../lib/screens/schedule_meeting_screen.dart),
[meeting.dart](../../lib/models/meeting.dart), [meetings.ts](../../functions/src/meetings.ts). The rules are
`meetingProblem`, `meetingNoteProblem` and `meetingTransition` in [rules.ts](../../functions/src/rules.ts).

## The states of a match

| State | Meaning | Can they write? |
|---|---|---|
| `active` | The chat is open | Yes |
| `waiting` | One of them is full and must make room, for up to 7 days | No |
| `closed` | Someone ended it, one blocked the other, it was quiet for 30 days, or our team closed it | No |
| `lapsed` | There was no room in time, so the chat never opened | No |

Until 29 December 2026 a block had a state of its own, `blocked`. It told the other person, so it is gone.

How these change is in [04-proposals-and-chat.md](04-proposals-and-chat.md).
