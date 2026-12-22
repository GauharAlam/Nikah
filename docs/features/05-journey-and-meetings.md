# 5. The nikah journey and meetings

What happens between a match and a decision. This is the third tab, **Journey**.

---

## The Journey tab

The home for everyone the member is talking to. From top to bottom:

1. **Needs your attention.** New messages, a contact request, someone waiting for room, or a match who
   has moved to the next step. Each has one button.
2. **Counts.** Talking, Numbers shared, Need you.
3. **Activity.** Who visited the member's profile. Notifications are not repeated here; they have one home, the bell at
   the top right of Today. Builds before 18 also had a *Timeline* here, which was the same list as the bell.
4. **The matches.** Each card shows the step you are on, the step they are on, the next step, and two
   buttons: Message and Journey.
5. **Pending** and **Closed** lists.

The chat icon at the top opens the plain list of conversations.

**Code**

| Part | File |
|---|---|
| Journey tab | [matches_hub_screen.dart](../../lib/screens/matches_hub_screen.dart) |
| Activity | [activities_screen.dart](../../lib/screens/activities_screen.dart) |
| List of conversations | [chat_tab_screen.dart](../../lib/screens/chat_tab_screen.dart) |

## The five steps

**What it is.** A simple guide from talking to a decision.

| Step | What the app says |
|---|---|
| 1. Getting to know each other | Talk respectfully and keep early chats on the app |
| 2. Important Questions | Answer the questions, then compare |
| 3. Families have spoken | Bring your families into the conversation |
| 4. Istikhara | Take the time you need. Ask a scholar you trust if unsure |
| 5. Decision | Decide together, with your families |

**Rules**
- **Each person sets their own step.** A small people icon shows how far the other one is.
- It is only a guide. No step blocks anything.

**Code.** [journey_screen.dart](../../lib/screens/journey_screen.dart),
[nikah_journey.dart](../../lib/models/nikah_journey.dart). The step is kept in
`matches/{pairId}.journey.{uid}`.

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

**To add or change a question,** edit the list `journeyQuestions` in `nikah_journey.dart` and add the Hindi
and Hinglish text in `app_strings.dart`. Do not change the `id` of an old question, or its saved answers
are lost. The server allows up to 40.

**Still needed.** A scholar should check the wording. See [OPEN_ITEMS.md](../OPEN_ITEMS.md).

## Planning a meeting

**What it is.** Agreeing on a time to meet: a video call, a voice call, or in person. **It only agrees the
time.** The app does not host the call or share an address. The two people settle that in their chat.

**Rules**
- Only inside an open match.
- The time must be in the future, up to 90 days ahead. A note can have up to 300 letters.
- At most 3 unanswered times at once.
- Only the person who was asked can accept, decline or suggest another time.
- The person who suggested it can withdraw it. After it is agreed, either one can cancel.
- For meeting in person, the app suggests a public or family place, and bringing a relative.

**Code.** [schedule_meeting_screen.dart](../../lib/screens/schedule_meeting_screen.dart),
[meeting.dart](../../lib/models/meeting.dart), [meetings.ts](../../functions/src/meetings.ts). The rules are
`meetingProblem` and `meetingTransition` in [rules.ts](../../functions/src/rules.ts).

## The states of a match

| State | Meaning | Can they write? |
|---|---|---|
| `active` | The chat is open | Yes |
| `waiting` | One of them is full and must make room, for up to 7 days | No |
| `closed` | Someone ended it, it was quiet for 30 days, or our team closed it | No |
| `lapsed` | There was no room in time, so the chat never opened | No |
| `blocked` | One blocked the other | No |

How these change is in [04-proposals-and-chat.md](04-proposals-and-chat.md).
