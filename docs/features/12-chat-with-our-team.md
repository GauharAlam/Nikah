# 12. Chat with our team

A member writes to the MyQalb team inside the app, and an admin answers on the admin website, or on the
[Team page](13-for-our-team.md) of the app (build 19).

> **Live since build 17** (20 December 2026).

```mermaid
flowchart LR
  A[Member writes in the app] --> B[Waiting, longest wait first]
  B --> C[An admin answers on the website]
  C --> D[Member gets a notification and reads it]
  B --> E[No answer needed: taken off the list]
```

## For the member

**Where** (from build 18)
- The headset at the top of the **Me** tab, next to the gear.
- *Help*, further down the Me tab.
- The review status page.

When there is a new reply, its number shows on the headset, on the row under *Help*, and on **Me** in the bottom bar, so
it is seen from every tab. Build 17 has a card in Community instead of the headset, and no number in the bottom bar.

**Rules**
- Everyone who is signed in can write, also before they have a profile. That is when many people need help.
- Up to 2,000 letters a message, and 50 messages a day.
- Phone numbers and links are allowed here, because the team may need them. In a chat between members they are not.
- Five buttons start the message: my profile, payment, adding my wali, report someone, something is not working.
- The page says *We answer as soon as we can*. It promises no time, so do not add one unless the team can keep it.
- It also says that we never ask for a password, an OTP or a UPI PIN.
- If a message fails, the words come back into the box.

## For our team

**Where.** Admin website → *Chat with members* (`/support`), or Team → *Chats* in the app. **Admins only**, not reviewers.
Admins get a notification when someone starts to wait, not for every line they write.

- The person who has waited longest comes first. The menu and the dashboard show how many wait.
- The member sees *MyQalb team*, never who answered.
- *No answer needed* takes someone off the list, for example after a "thank you".
- The page looks for new messages once a minute while it is open.
- Opening a conversation, answering, and *No answer needed* are written in the audit log. The words are not.

**Privacy.** This does not change the rule that staff never read chats **between members**. Here the member writes to
the team on purpose.

**When an account is deleted,** the whole conversation is deleted. It is also in the member's data export.

## How it works

The app reads `support/{uid}` directly, so a reply shows at once. It cannot write there: messages go through
`supportSend`. The only thing a member can change is their own unread number, back to zero.

**Code**

| Part | File |
|---|---|
| The page in the app | [support_screen.dart](../../lib/screens/support_screen.dart) |
| App state | [support_controller.dart](../../lib/features/support/support_controller.dart) |
| Server | [support.ts](../../functions/src/support.ts) |
| The page for the team | [Support.tsx](../../admin/src/pages/Support.tsx), and [team_chat_screen.dart](../../lib/screens/team/team_chat_screen.dart) in the app |
| Longest message, messages a day | `SUPPORT_…` in [rules.ts](../../functions/src/rules.ts), and `supportTextMax` in [support.dart](../../lib/models/support.dart) |
