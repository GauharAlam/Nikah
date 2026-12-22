# 6. Community: questions, answers and experts

Members ask about nikah, married life, deen, marriage law and getting along. Only people the owner has added can answer:
**scholars**, **legal experts** (advocates; the app says *Lawyers*), and **relationship advisors** (counsellors and
psychologists). Answers of scholars and legal experts carry their references.

> **Live since build 13** (13 December 2026). It needs at least one scholar before anyone gets an answer. The new look,
> the pages of scholars, and legal experts are live since build 17 (20 December 2026).
>
> **Live since build 18** (23 December 2026): the simple tab with *Questions* and *Experts*, relationship advisors, and the new page of an
> expert. In build 17 the tab has a large green card to ask, and the scholars side by side.

```mermaid
flowchart TD
  A[Member asks] -->|review| B{Our team checks the question}
  B -->|not suitable| X[Declined, with a reason]
  B -->|fine| C[Goes to scholars of that madhab, to the legal experts, or to the relationship advisors - open]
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

**How the tab looks.** Two sides, chosen at the top. It opens on *Questions*.

*Questions*
- A search box, then the questions and answers, newest first. Each card has the topic, the question, the start of the
  answer, who gave it, **Helpful** and **Save**.
- The **pencil** at the bottom right asks a question.
- The small sliders in the search box open the filters: topic and madhab. What is chosen shows under the search box, with
  a cross to take it away. Topics of law and relationships are offered only when somebody is there to answer them.

*Experts*
- Three kinds, kept apart: **Scholars**, **Lawyers** and **Relationship advisors**. Each has its own list, in order of
  name: name, *verified* mark, what they are, city and languages. A tap opens their page.
- A kind with nobody yet says so.

The three dots at the top open **My questions**, **Saved answers** and **How it works**.

The chat with our team is not here from build 18. It is in the Me tab, so nobody mistakes it for a scholar
([12](12-chat-with-our-team.md)).

**Saved** answers are kept only on the phone (`bk_qa_saved` in the phone's storage), not on the server. A new phone
starts with none.

**The page of an expert** (from build 18), from the top
1. A cover, the first letter of their name in a circle (there are no photos), their name, what they are, where they
   work now, city and languages, and the button to ask.
2. What our team checked before they could answer.
3. **About**: a few words.
4. **Experience**: what they do and where, with the years. The newest first.
5. **Education**: what they studied, where, and the year they finished. The highest first.
6. **Details**: questions answered, and since when they are on Nikah.
7. Their latest public answers.

Experience and education show only if they agreed. A part with nothing in it is not shown. Build 17 shows only the places
of study, as *Studied at*. Nobody can choose an expert by name: anyone of that madhab, or of that kind, may answer.

**The page of a lawyer is different**
- *Details* has their **enrolment number** and **bar council**, so anyone can check them.
- It has **no** experience, count of answers, rating, fee, phone number or hire button, and the experts are never put in
  an order of merit. Advocates in India may not advertise (Bar Council of India, Rule 36). Do not add these.

**Reading one answer**
- Who gave it (a tap opens their page) and the references.
- **Helpful** (one per member), **Save** and **Report**.

There are no member posts, stories or polls. Only the experts answer, and the team checks every question
first.

**Asking**, in numbered steps on one page
1. **Who should answer:** a scholar, a lawyer or a relationship advisor. Only kinds with somebody there are offered, so
   with scholars alone this step does not show.
2. **What it is about.** For a scholar: before nikah, nikah, married life, family, divorce, or basics, and then the
   madhab: Hanafi (chosen at the start), Shafi'i, Maliki or Hanbali. The app remembers it. For a legal expert: marriage
   registration, nikahnama and mahr, maintenance, or divorce law. For a relationship advisor: choosing a partner, talking
   to each other, newly married, or disagreements at home.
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

**An older app** never gets what it cannot name. Build 16 and before get no legal answers. Build 17 and before get no
relationship advisors and none of their answers.

**Code.** [community_screen.dart](../../lib/screens/community_screen.dart) (the tab),
[expert_screen.dart](../../lib/screens/expert_screen.dart) (the page of an expert),
[qa_screens.dart](../../lib/screens/qa_screens.dart) (question, ask, my questions, saved),
[qa_parts.dart](../../lib/widgets/qa_parts.dart) (the cards), [qa.dart](../../lib/models/qa.dart).

## For the person who answers

They sign in to the admin website and see **only** their own desk, nothing else.

1. They see open questions of their own madhab, legal questions, or questions for relationship advisors, oldest first. They never see who asked.
2. They take one. For 3 days no other scholar can take it. *Leave it for someone else* gives it back.
3. They write the answer, 40 to 6,000 letters.
4. They add 1 to 10 references. A relationship advisor may leave them out. Each has a kind (Quran, Hadith, book, fatwa; for a legal expert also an Act or judgment), the source, and where in it.
5. A **trusted** scholar's answer is published at once. A new scholar's answer waits for an admin.

**Code.** [ScholarDesk.tsx](../../admin/src/pages/ScholarDesk.tsx).

## For our team

| Who | Can do |
|---|---|
| Reviewer | Let a new question through (and correct its topic or who answers), or decline it with a reason |
| Admin | Also publish or send back an answer, take one down, and add common questions |
| Owner | Also add the experts, change them, trust them, and switch them off |

**To add an expert**
1. They open the admin website and sign in with Google once. It will say they are not on the team yet. Later they
   can set a password too, from *Your account*.
2. The owner opens *Scholars & experts*, chooses which of the three, types their Google email, and chooses the
   title, the name members see, and the madhab. The email must be verified, which Google sign-in does by itself.
3. **A legal expert** needs an enrolment number and a bar council. Check the number on the council's own list first.
4. **A relationship advisor** needs at least one study, such as *MA Psychology*, because anyone may call themselves an
   advisor. See the degree or certificate first.
5. *About*, languages and city are read by members. For an advocate, write no praise, no results and no office address.
6. **Studies**: up to 6 rows, each with what (such as *Ifta (Mufti course)*), where, and the year if known.
   **Work**: up to 6 rows, each with what (such as *Imam*), where, and the years. No end year means they are still there. An
   advocate has no work rows.
   Check them first: the page says our team did. Members see them only when *They agree to
   show their studies and work on their page* is ticked.
7. They sign out and in again.
8. Leave **Trusted** off at first. Turn it on when you are happy with their answers.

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
- Under a relationship advisor's answer: "This is general guidance, not counselling or treatment. If you feel unsafe at
  home, call the women's helpline 181 or the police at 112."
- On the ask page: "Scholars here answer general questions. For your own talaq or khula case, please meet a
  local mufti or Darul Qaza."

## How to change it

| To change | Where |
|---|---|
| Topics, madhabs, titles, lengths, questions a week | `QA_…`, `LEGAL_…` and `ADVISOR_…` in [rules.ts](../../functions/src/rules.ts), and the same lists in [qa.ts](../../admin/src/qa.ts) and [qa.dart](../../lib/models/qa.dart). Change all three |
| The 3 days a scholar can hold a question | `CLAIM_DAYS` in [qa.ts](../../functions/src/qa.ts) |
| Any server step | [qa.ts](../../functions/src/qa.ts). Its first comment explains the whole flow |

**Known limit.** The list searches the newest 500 answers and shows 100. That is fine for now. When there are
thousands of answers, it needs a real search.
