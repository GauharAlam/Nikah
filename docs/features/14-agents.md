# 14. Agents

People who already arrange marriages (a khala, a bua, a matchmaker) bring others to MyQalb. An agent writes a few details about
someone and sends them a link. That person signs in, says yes, and does the rest alone.

> **The server and the admin page are live. The app is not:** it waits for build 20. **Do not add an agent before that build is out:** on an older app they would
> start as a member, and their number could not become an agent any more.

```mermaid
flowchart TD
  A[An admin adds the agent's mobile number] --> B[The agent signs in with that number: their own page opens]
  B --> C[They add a person: name, age, city, number]
  C --> D[They send the link on WhatsApp]
  D --> E[The person signs in with their own number]
  E --> F{Yes or no?}
  F -->|yes| G[Quick start, already filled in. Then the full form]
  F -->|no| H[What the agent wrote is deleted. They go on alone]
  G --> I[Our team checks the profile, as always]
  I --> J[Live for 7 days: the agent gets points]
```

---

## Who does what

| | The agent | The person |
|---|---|---|
| Adds the first details | Yes | Can change all of them |
| Photos, family, work, live photo, ID | No | Yes |
| Proposals and chats | Never sees or answers them | Yes |
| Sees how far the profile is | Yes, unless the person says no | Yes |
| Sees how many proposals and matches there are | Only if the person allows it | Yes |

Nobody is asked "are you an agent?" in the app, and there is no button to become one. The server knows it from the number.

## Adding an agent

Admin website → [Agents](../ADMIN_GUIDE.md#agents-agents). The number must be new to MyQalb. One number is one thing: a member,
an expert, someone on our team, or an agent.

- The agent must choose *Continue with phone number*. Google does not open their page, until they add that number there.
- They are not asked for an email and a password. They can set one on *My page*.
- **Switched off**, their page closes at once. Nothing is deleted, and they can be switched on again.
- **Deleted**, their page, points and list go. The people they brought keep their profiles.

## The agent's page

**People** has the points, how many are waiting, in progress and live, and everyone they added. A tap on a number shows only
those. A tap on a person shows the steps, and what can be done: send the link again, remind them, or take them off the list.

**My page** has how it works, the chat with our team, the language, and the account.

**To add a person** they write the name, bride or groom, age, city and mobile number, and tick two things: the person has a degree
or studies for one (only while *Graduates only* is on), and the person agreed. Then WhatsApp opens with the message ready. Nothing
is sent by itself.

**Rules**
- There is no limit on how many people they bring. Only 20 may wait for a yes at one time (`agentWaitingMax`), and 30 can be added in
  a day.
- A yes must come within 14 days. Then what the agent wrote is deleted.
- Two agents cannot add the same number. The first one has it, until the 14 days are over or they take it back.
- Someone who said no cannot be added again for 90 days.

## The person who was added

Right after the first sign-in they see who added them, what was written, and what that agent would see. There are two buttons: *Yes,
go on* and *No, I will make my own profile*. Nothing else opens before they choose. Someone who signs in with Google is asked once
they verify their number. Someone with a live profile is never asked.

After a yes they can change what the agent sees: Settings → *What my agent sees*.

| Choice | The agent sees |
|---|---|
| Only my step (at first) | If the profile is being filled in, checked, live, or not live |
| My step and my numbers | Also how many proposals were sent and received, and how many matches |
| Nothing | Only the name and city the agent wrote |

## What an agent never learns

- The number, once it is added. Only the last four digits stay, to tell two people apart.
- Who a person likes, whom they wrote to, their photos, ID and chats.
- That a number is a member already. It is accepted like any other, and nothing more happens.
- Why somebody cannot be added. A refused, a banned and another agent's number all say *This person cannot be added now.*
- Why a profile is not live. It only says that it is not.

## Points

An agent gets 50 points (`agentPoints`) for a profile once it has been live for 7 days **and** our team checked it. Each profile counts
once. The job of the morning gives them, and the agent is told. Points have no value in rupees yet, and the app says nothing about
money.

## Code

| What | Where |
|---|---|
| Every function of agents | [agents.ts](../../functions/src/agents.ts) |
| The checks, and the steps | `parseAgent`, `parseAgentPerson`, `agentStep`, `agentEarned` in [rules.ts](../../functions/src/rules.ts) |
| Who is an agent, and who was added, at sign-in | `expertJoin` in [qa.ts](../../functions/src/qa.ts) |
| The pages of an agent | [lib/screens/agent/](../../lib/screens/agent/) |
| The question to the person, and what the agent sees | [added_by_screen.dart](../../lib/screens/added_by_screen.dart), [agent_share_screen.dart](../../lib/screens/agent_share_screen.dart) |
| The words of the WhatsApp message | `agentInvite` in [agent_parts.dart](../../lib/screens/agent/agent_parts.dart) |
| Who may open which page | `guardRoute` in [app_router.dart](../../lib/app_router.dart) |
| The admin page | [Agents.tsx](../../admin/src/pages/Agents.tsx) |
| Tests | `functions/test/agents.emulator.test.ts`, `test/widget/agent_desk_test.dart` |
