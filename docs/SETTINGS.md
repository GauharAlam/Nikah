# Admin settings

Every limit and switch an admin can change on the admin website → Settings. A change works for everyone at
once, with no new app, and is written in the audit log.

> **The table shows the values in the code.** The live app can have different ones. For the real numbers, open
> the admin website → Settings.

---

## Updates and maintenance

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `maintenance` | off | on, off | On: everyone sees "MyQalb will be back shortly" |
| `minAppBuild` | 0 | 0 to 1,000,000 | Older builds must update. 0 lets every build in |

## Features

| Name in code | Default | What it does |
|---|---|---|
| `featureNearby` | on | Finding people from the same home city |
| `featureInvites` | on | Refer and earn |
| `featureProfileOfDay` | on | The evening suggestion |
| `featureWeeklyDigest` | on | The Sunday notification about new members |

Off hides it in the app, and the server refuses it too.

## Who can join

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `minAge` | 18 | 18 to 40 | The youngest age. A bride is never below 18 and a groom never below 21, so a number up to 21 only changes brides |
| `graduatesOnly` | on | on, off | Needs a degree, or studying for one |
| `firstMarriageOnly` | off | on, off | On refuses divorced and widowed people |
| `minPhotos` | 1 | 0 to 6 | Photos needed to send a profile |
| `requireIdProof` | on | on, off | A government ID must be uploaded |
| `requireLivePhoto` | on | on, off | A live photo must be taken in the app before a profile is sent. Build 18 and older cannot take one |
| `requirePhone` | off | on, off | A checked phone number is needed. Every SMS costs money |
| `requirePassword` | off | on, off | On: every member sets an email and a password once. Turn it on only after *Email/Password* is on in Firebase ([steps](DEPLOYMENT.md#email-and-password)) |
| `reviewBeforeLive` | off | on, off | On: nobody is shown until our team approves. Off: live at once, checked after |
| `relaxedMatching` | on | on, off | On: people outside a partner preference are shown too, after those who fit. Off: both must fit |

## Daily limits (free members)

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `proposalsPerDay` | 5 | 1 to 100 | Proposals in a day |
| `decisionsPerDay` | 10 | 1 to 500 | "Not for me" in a day. This one is for everyone |
| `pendingLimit` | 15 | 1 to 200 | Proposals that can wait for an answer at once |
| `monthlyContactCredits` | 30 | 0 to 500 | Contact credits each month for a free member |
| `premiumMonthlyContactCredits` | 60 | 0 to 1000 | Contact credits each month for a Premium member, in place of the free amount. Never less than the free amount |

## Conversations (Premium too)

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `activeChatLimit` | 4 | 1 to 20 | Conversations at one time |
| `chatIdleDays` | 30 | 7 to 365 | A chat with no message this long closes |
| `chatWaitDays` | 7 | 1 to 30 | How long a new match waits for room |
| `requireWali` | off | on, off | On: in a new chat nobody writes or shares numbers until the woman's wali has joined ([rules](features/04-proposals-and-chat.md#her-wali-in-a-new-chat)). **Before you turn it on:** try an SMS code on a real phone, because a wali joins with one. Off again: chats that wait open at once |

## Free plan

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `freeProfileLimit` | 15 | 0 to 1,000 | Profiles a free member can open |
| `freeProfileWindow` | total | day, month, total | When that number starts again |

## Timing

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `proposalExpiryDays` | 30 | 1 to 365 | A proposal with no answer ends |
| `contactExpiryDays` | 14 | 1 to 365 | A contact request with no answer ends, and the credit comes back |
| `hideDays` | 7 | 1 to 365 | How long "Not for me" lasts |
| `staleDays` | 45 | 7 to 3,650 | People not active this long are not shown |

## Safety

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `reportHoldThreshold` | 3 | 1 to 50 | Open reports from different people before a profile is hidden |
| `suspiciousMessagesPerDay` | 300 | 10 to 10,000 | More messages than this makes a report for our team |

## Agents

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `agentPoints` | 50 | 0 to 1,000 | Points for the agent, once a profile they brought has been live for 7 days and our team checked it |
| `agentWaitingMax` | 20 | 1 to 200 | How many people of one agent may wait for a yes at one time. There is no limit on profiles in all |

## Invites

| Name in code | Default | Allowed | What it does |
|---|---|---|---|
| `inviteRewardCredits` | 2 | 0 to 50 | Credits for each approved friend |
| `inviteRewardCap` | 10 | 0 to 1,000 | The most a member can earn |
| `inviteFriendCredits` | 2 | 0 to 50 | Credits for the friend |

---

## How it works

1. The values are in one database document, `config/app`.
2. The server reads it with `limits()`. A value that is missing uses the default from the code.
3. The app gets the same values from the server.
4. `config/status` holds only the first two, because the app needs them before sign-in.

## How to add a new setting

1. [rules.ts](../functions/src/rules.ts): add it to `Limits`, `DEFAULT_LIMITS` and `LIMIT_RULES`.
2. Use it in the server function.
3. [Settings.tsx](../admin/src/pages/Settings.tsx): add it to `GROUPS`, with a simple explanation.
4. If the app shows it: read it in `firebase_backend.dart` and add it to the limits in `backend.dart`.
5. Add it to this page.
6. Deploy the functions and the admin website.

## Settings that are not here

Some choices are fixed in the code, because they should not change often: 2 questions a week to a scholar,
10 reports a day, 15 profiles for someone looking around, the family code's 7 days, and the fit score's
points. Find them in `rules.ts`.

Build choices (links, screenshots, which backend) are in [SETUP.md](SETUP.md).
