# 6. Community: ask a scholar or a legal expert

Members ask about nikah, married life, deen and marriage law. Only people the owner has added can answer: **scholars**,
and **legal experts** (advocates). Every answer carries its references.

> **Live since build 13** (13 December 2026). It needs at least one scholar before anyone gets an answer. The new look,
> the pages of scholars, and legal experts are **not live yet**; they go out with build 17.

```mermaid
flowchart TD
  A[Member asks] -->|review| B{Our team checks the question}
  B -->|not suitable| X[Declined, with a reason]
  B -->|fine| C[Goes to scholars of that madhab, or to the legal experts - open]
  C --> D[One of them takes it]
  D --> E[Writes the answer with references]
  E --> F{Are they trusted?}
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

**Where.** The **Community** tab at the bottom. It was called Scholars in build 14, and was a card inside Journey in
build 13. Someone without a profile sees what it is and a button to make one.

**How the tab looks**, from the top
1. **Have a question?** A green card with the three steps (you ask, our team checks, a scholar answers), the *Ask a
   question* button, and *How it works*, which explains the steps in full.
2. **My questions** and **Saved answers**, each on its own page.
3. **Our scholars**, side by side. A tap opens their page.
4. **Legal experts**, the same way. It shows only when there is at least one.
5. **Chat with our team.** See [12-chat-with-our-team.md](12-chat-with-our-team.md).
6. **Questions and answers**: search, a madhab menu, and the topics. A tap on a chosen topic clears it. Each card has
   the topic, the question, the start of the answer, who gave it, **Helpful** and **Save**.

**Saved** answers are kept only on the phone (`bk_qa_saved` in the phone's storage), not on the server. A new phone
starts with none.

**The page of a scholar**
- Their name, title and madhab, a few words about them, languages, city, how many questions they answered, and their
  latest public answers. Where they studied shows only if they agreed.
- *Verified* is explained: our team checked who they are and where they studied.
- There is no photo. The first letter of the name stands in the Nikah arch.
- Nobody can choose a scholar by name. Any scholar of that madhab may answer.

**The page of a legal expert**
- The same, with their **enrolment number** and **bar council** instead, so anyone can check them.
- It has **no** count of answers, rating, fee, phone number or hire button, and the experts are never put in an order
  of merit. Advocates in India may not advertise (Bar Council of India, Rule 36). Do not add these.

**Reading one answer**
- Who gave it (a tap opens their page) and the references.
- **Helpful** (one per member), **Save** and **Report**.

There are no member posts, stories or polls. Only scholars and legal experts answer, and the team checks every question
first.

**Asking**, in numbered steps on one page
1. **Who should answer:** a scholar or a legal expert. This step shows only when there is a legal expert.
2. **What it is about.** For a scholar: before nikah, nikah, married life, family, divorce, or basics, and then the
   madhab: Hanafi (chosen at the start), Shafi'i, Maliki or Hanbali. The app remembers it. For a legal expert: marriage
   registration, nikahnama and mahr, maintenance, or divorce law.
3. **The question**, 20 to 1,000 letters.
4. **Who can read the answer:** everyone, without your name, or only me.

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

**An older app** (build 16 and before) does not know legal answers, so the server never sends it any.

**Code.** [community_screen.dart](../../lib/screens/community_screen.dart) (the tab),
[expert_screen.dart](../../lib/screens/expert_screen.dart) (a scholar or legal expert),
[qa_screens.dart](../../lib/screens/qa_screens.dart) (question, ask, my questions, saved),
[qa_parts.dart](../../lib/widgets/qa_parts.dart) (the cards), [qa.dart](../../lib/models/qa.dart).

## For the scholar or legal expert

They sign in to the admin website and see **only** their own desk, nothing else.

1. They see open questions of their own madhab, or legal questions, oldest first. They never see who asked.
2. They take one. For 3 days no other scholar can take it. *Leave it for someone else* gives it back.
3. They write the answer, 40 to 6,000 letters.
4. They add 1 to 10 references. Each has a kind (Quran, Hadith, book, fatwa; for a legal expert also an Act or judgment), the source, and where in it.
5. A **trusted** scholar's answer is published at once. A new scholar's answer waits for an admin.

**Code.** [ScholarDesk.tsx](../../admin/src/pages/ScholarDesk.tsx).

## For our team

| Who | Can do |
|---|---|
| Reviewer | Let a new question through (and correct its topic or who answers), or decline it with a reason |
| Admin | Also publish or send back an answer, take one down, and add common questions |
| Owner | Also add scholars and legal experts, change them, trust them, and switch them off |

**To add a scholar or legal expert**
1. They open the admin website and sign in with Google once. It will say they are not on the team yet. Later they
   can set a password too, from *Your account*.
2. The owner opens *Scholars & legal experts*, chooses which of the two, types their Google email, and chooses the
   title, the name members see, and the madhab. The email must be verified, which Google sign-in does by itself.
3. **A legal expert** needs an enrolment number and a bar council. Check the number on the council's own list first.
4. *About*, languages and city are read by members. For an advocate, write no praise, no results and no office address.
5. *Where they studied ifta* stays with the owner, unless *They agree to show this on their page* is ticked.
6. They sign out and in again.
7. Leave **Trusted** off at first. Turn it on when you are happy with their answers.

To stop a scholar, untick **Can answer**. They lose access, and their old answers stay. If a scholar deletes their
account, their email and everything on their page are deleted, and their answers stay under their name.

**Paid per answer** is only a note for the owner. The app does not pay anyone.

**Before launch:** use *Add a common question* on the Questions page, so members find answers on day one.

**Code.** [Questions.tsx](../../admin/src/pages/Questions.tsx),
[Scholars.tsx](../../admin/src/pages/Scholars.tsx).

## What the app tells members

- Under each answer: "This is the answer of the scholar named above, in the … madhab. For your own
  situation, please speak to a local mufti."
- Under a legal expert's answer: "This is general information, not legal advice. For your own case, please speak to a
  lawyer."
- On the ask page: "Scholars here answer general questions. For your own talaq or khula case, please meet a
  local mufti or Darul Qaza."

## How to change it

| To change | Where |
|---|---|
| Topics, madhabs, titles, lengths, questions a week | `QA_…` and `LEGAL_…` in [rules.ts](../../functions/src/rules.ts), and the same lists in [qa.ts](../../admin/src/qa.ts) and [qa.dart](../../lib/models/qa.dart). Change all three |
| The 3 days a scholar can hold a question | `CLAIM_DAYS` in [qa.ts](../../functions/src/qa.ts) |
| Any server step | [qa.ts](../../functions/src/qa.ts). Its first comment explains the whole flow |

**Known limit.** The list searches the newest 500 answers and shows 100. That is fine for now. When there are
thousands of answers, it needs a real search.
