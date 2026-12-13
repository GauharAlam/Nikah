# 6. Ask a scholar

Members ask about nikah, married life and deen. Only scholars that the owner has added can answer, and
every answer carries its references.

> **Live since build 13** (13 December 2026). It needs at least one scholar before anyone gets an answer.

```mermaid
flowchart TD
  A[Member asks] -->|review| B{Our team checks the question}
  B -->|not suitable| X[Declined, with a reason]
  B -->|fine| C[Goes to scholars of that madhab - open]
  C --> D[A scholar takes it]
  D --> E[Writes the answer with references]
  E --> F{Is the scholar trusted?}
  F -->|yes| P[Published]
  F -->|no - answered| G{An admin reads it}
  G -->|publish| P
  G -->|send back with a note| C
  P -->|if something is wrong| R[Taken down]
```

The words on the arrows (`review`, `open`, `answered`, `published`, `declined`, `removed`) are the `status`
saved in the database.

---

## For the member

**Where.** The **Scholars** tab at the bottom (build 14; in build 13 it was a card inside Journey). Someone without a
profile sees what it is and a button to make one.

**Reading**
- A list of answered questions, newest first, with a search box.
- Filters by madhab and by topic.
- Each answer shows the scholar's title, name and madhab, and the references.
- A **Helpful** button (one per member) and a **Report** button.

**Asking**
1. Choose a topic: before nikah, nikah, married life, family, divorce, or basics.
2. Choose a madhab: Hanafi (chosen at the start), Shafi'i, Maliki or Hanbali. A scholar of that madhab
   answers. The app remembers the choice.
3. Write the question, 20 to 1,000 letters.
4. Choose who can read the answer: **everyone, without your name**, or **only me**.

**Rules**
- Only approved members can ask.
- Two questions in 7 days.
- No phone number, link or email in the question.
- The member gets a notification when the answer is ready or the question is declined.
- *My questions* shows each of their own questions and where it is.

**Privacy.** A question is never shown with a name. Not to members, not to the scholar, and not to our team
on the admin website. Who asked is kept apart, in `qaOwners`, which only the server reads. Asking is also **not**
written in the member's history (`events`), because staff can read that, and the same time in both places would show
who asked. Do not add it there.

**When an account is deleted,** a published public answer stays, because it never had a name. Everything
else the member asked is deleted.

**Code.** [qa_screens.dart](../../lib/screens/qa_screens.dart) (list, question, ask, my questions),
[qa.dart](../../lib/models/qa.dart).

## For the scholar

A scholar signs in to the admin website and sees **only** their own desk, nothing else.

1. They see open questions of their own madhab, oldest first. They never see who asked.
2. They take one. For 3 days no other scholar can take it. *Leave it for another scholar* gives it back.
3. They write the answer, 40 to 6,000 letters.
4. They add 1 to 10 references. Each has a kind (Quran, Hadith, book, fatwa), the source, and where in it.
5. A **trusted** scholar's answer is published at once. A new scholar's answer waits for an admin.

**Code.** [ScholarDesk.tsx](../../admin/src/pages/ScholarDesk.tsx).

## For our team

| Who | Can do |
|---|---|
| Reviewer | Let a new question through (and correct its topic or madhab), or decline it with a reason |
| Admin | Also publish or send back an answer, take one down, and add common questions |
| Owner | Also add scholars, change them, trust them, and switch them off |

**To add a scholar**
1. They open the admin website and sign in with Google once. It will say they have no access.
2. The owner opens Scholars, types their Google email, and chooses the title, the name members see, and the
   madhab. The email must be verified, which Google sign-in does by itself.
3. *Where they studied ifta* is only for the owner's records. Members never see it.
4. They sign out and in again.
5. Leave **Trusted** off at first. Turn it on when you are happy with their answers.

To stop a scholar, untick **Can answer**. They lose access, and their old answers stay. If a scholar deletes their
account, their email and institution are deleted, and their answers stay under their name.

**Paid per answer** is only a note for the owner. The app does not pay anyone.

**Before launch:** use *Add a common question* on the Questions page, so members find answers on day one.

**Code.** [Questions.tsx](../../admin/src/pages/Questions.tsx),
[Scholars.tsx](../../admin/src/pages/Scholars.tsx).

## What the app tells members

- Under each answer: "This is the answer of the scholar named above, in the … madhab. For your own
  situation, please speak to a local mufti."
- On the ask page: "Scholars here answer general questions. For your own talaq or khula case, please meet a
  local mufti or Darul Qaza."

## How to change it

| To change | Where |
|---|---|
| Topics, madhabs, titles, lengths, questions a week | `QA_…` in [rules.ts](../../functions/src/rules.ts), and the same lists in [qa.ts](../../admin/src/qa.ts) and [qa.dart](../../lib/models/qa.dart). Change all three |
| The 3 days a scholar can hold a question | `CLAIM_DAYS` in [qa.ts](../../functions/src/qa.ts) |
| Any server step | [qa.ts](../../functions/src/qa.ts). Its first comment explains the whole flow |

**Known limit.** The list searches the newest 500 answers and shows 100. That is fine for now. When there are
thousands of answers, it needs a real search.
