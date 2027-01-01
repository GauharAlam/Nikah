# 13. The Team page

The people who run MyQalb check profiles, reports, questions and messages on their phone, in the same app members use.

> **Live since build 19** (29 December 2026). The [admin website](../ADMIN_GUIDE.md) stays, and has everything else.

```mermaid
flowchart TD
  A[An admin adds an email and a role on the admin website] --> B[That person signs in to the app with that email]
  B --> C{Do they have a profile of their own?}
  C -->|no| D[The app opens on the Team page]
  C -->|yes| E[The app opens on Today. Team is a row on Me]
  D --> L[Fingerprint or PIN]
  E --> L
  L --> W[Everything that waits, in one list]
```

---

## Who sees it

There is one sign-in for everyone. The app asks the server which role the person has, and opens the right thing.

| Who | What they get |
|---|---|
| A member | Nothing of this. The pages do not open, also not from a link |
| Reviewer | Reports, profiles with their ID, and community questions |
| Admin, owner | The same, and the chats members started with the team |
| Scholar, lawyer, advisor | Their own pages, see [06](06-ask-a-scholar.md#for-the-person-who-answers). With a role too, *Team* is a row on *My page* |

**To add someone:** admin website → *Team* → their email and the role. They install the app and sign in with that same
email. Nothing else.

- **Someone new** has the role before the first page opens, so they never see the steps of a member. *Team settings* has
  *Make my own profile*, if they ever want one.
- **Someone who is a member already** gets it while the app is open. The app asks once for each proved email.
- **A role that is taken away** closes the page at once. The server checks the role on every call, whatever the app shows.
  They may have to sign in again to use the app as a member.

## The lock

Every page with a member on it opens only after the fingerprint or PIN of the phone, also from a notification. Nothing is
loaded before.

- It stays open while the pages are used, and closes after two minutes away from them, or when they sign out.
- A phone without a screen lock cannot open the pages. It says to set one first.
- *Team settings* has no member on it, so it opens without the lock.

## The list

**Look at these first** has reports about money or a second marriage, and profiles that are hidden until someone checks
them. **Then these** has the rest. In each group the longest wait is first. The buttons on top show one kind only.

Under the list are the members who are hidden now, so nobody is forgotten there.

It loads again after every decision, when a notification for the team comes, and when it is pulled down.

## What can be done

| Page | What is on it | What can be done |
|---|---|---|
| **Reported member** | The reason, their words, how many reported, and if the profile is hidden | Hide the profile, close it with *The report is right* or *Nothing is wrong*, open the profile. Closing the report of a hidden member with *Nothing is wrong* asks if the profile should be shown again |
| **Profile** | Photos, every answer, and what to look at twice. Numbers, links and handles are marked in the text | *Approve*, *Ask for changes* (also for single photos), *Reject*, hide, show again |
| **ID and live photo** | The profile photo, the live photo and the ID next to each other, with the name, the date of birth, and when and where the live photo was taken | *Both match*, or *Ask for a new one* for one of them. Other documents that wait are under it |
| **Chat** (admins) | The chat of a member with the team | Answer, or *Done* without an answer. Three ready answers are put in the box, to read before sending |
| **Question** | The question, without who asked | Send it to the right experts, with another topic if needed, or decline it with a reason |

**Rules**
- Who reported someone is never shown. Neither are the email and the number of a member.
- Nobody sees or decides about their own profile, or a report about them. The owner can check their own profile.
- A decision counts for exactly what was on screen. If the member sent something newer, it is refused and the page loads
  the new one.
- An ID that did not open cannot be approved.
- Two people can work at once. What someone else finished says *This is done*.
- The ready sentences are the same as on the website, and the member reads them in their own language.
- The audit log has the same lines as for the website, also that an ID was opened.

**Only on the website,** where a wrong tap is harder: suspend, delete, credits, Premium, payments, roles, settings,
announcements, bans, earlier uploads of a document, answers of experts to read, and legal records.

## Notifications for the team

| What happened | Who gets it | Can be turned off |
|---|---|---|
| A new report | Everyone on the team | No. Someone may be in trouble |
| A new profile, changes to a live one, or a new document | Everyone on the team | Yes |
| A new community question | Everyone on the team | Yes |
| A member wrote to the team | Admins | Yes |

- They never have a name, a photo or the words of anyone. A tap opens that very piece of work, after the lock.
- Nobody is told about themselves.
- A new document from someone whose profile already waits brings no second notification.
- A second message from a member who already waits for an answer brings none either.
- The switches are in *Team settings*, at the top right of the list. They count for the person, on all their phones.

## How it works

`teamInbox` gives the whole list in one call, and `teamProfile` one member. Every decision is the same function the
website calls, so there is one set of rules. The app keeps nothing of this on the phone.

A role lives in the sign-in (`reviewer`, `admin`). An email nobody has proved yet waits in `staffInvites`, and is taken up by
`expertJoin` in the app or `adminSession` on the website. `accounts/{uid}.staff` tells an open app at once that the role
changed.

**To know when changing this code.** The router draws its pages again after every change of the store, so a page that
closes in the moment the list changes would come back. `leave` in `TeamBusy` waits one frame. Use it for every new
decision.

**Code**

| Part | File |
|---|---|
| Pages | [screens/team](../../lib/screens/team) |
| The lock page, and pieces the pages share | [team_parts.dart](../../lib/screens/team/team_parts.dart) |
| State, and loading the list | [team_controller.dart](../../lib/features/team/team_controller.dart) |
| The lock | [team_lock.dart](../../lib/services/team_lock.dart) |
| Shape of the data | [team_work.dart](../../lib/models/team_work.dart) |
| Who may open what | `guardRoute` in [app_router.dart](../../lib/app_router.dart) |
| Server: the list and one member | [team.ts](../../functions/src/team.ts) |
| Server: roles and invitations | [staff.ts](../../functions/src/staff.ts) |
| Server: telling the team | `tellTeam` in [shared.ts](../../functions/src/shared.ts) |
| What to look at twice | `thingsToCheck` in [rules.ts](../../functions/src/rules.ts) |
