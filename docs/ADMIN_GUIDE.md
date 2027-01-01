# Admin website guide

How our team uses the admin website, page by page. Address: **https://nikah-prod-admin.web.app**

From build 19 the everyday work (reports, profiles, IDs, questions, and chats for admins) can also be done **in the app**, on
the phone: see [13-for-our-team.md](features/13-for-our-team.md). Everything else is only here.

To run or deploy it, see [admin/README.md](../admin/README.md). To handle a report, see also
[SAFETY_ESCALATION.md](SAFETY_ESCALATION.md).

---

## How it is safe

- The website has **no power of its own**. Every button calls a server function. The server checks the
  person's role and then writes the action in the audit log.
- Staff sign in with **Google**, or with **email and password**. They are signed out when the browser closes.
- **Nobody can register.** An admin adds people on the Team page. The role is given only after the person proves
  the email is theirs.
- Members can have a password too, for the app. It gives nothing here: without a role the website says *Not on the team yet*.
- **Staff never read chats.** The only exception is a legal record, which only the owner can make.
- Nobody can act on their own account. The only exception: the owner can review their own profile and
  documents, and the log says so.

## Who can do what

| Role | Who it is | Can do |
|---|---|---|
| **Reviewer** | Checks profiles | Dashboard, reviews, documents, reports, hold and release, members (look), fraud list, new questions |
| **Admin** | Runs the app | All of the above, plus suspend, delete, credits, bans, payments, team, announcements, products, settings, audit log, publishing scholars' answers |
| **Owner** | Their email is in `ADMIN_EMAILS` | All of the above, plus scholars, legal records and legal holds |
| **Scholar** | Answers questions | Only the scholar desk. Sees no member |

**To add a reviewer or an admin:** Team → type their email → choose the role → **Add to the team**.

- If they have signed in with Google before, they have the role at once. On the website they sign out and in again. The app
  (build 19) opens the Team page by itself.
- If the email is new, they are **invited**. We email them a link to choose a password. They can use the link, or
  sign in with Google with the same email. Then the role is theirs. An invitation lasts 14 days.
- Or they only install the app (build 19) and sign in with that email. The Team page opens. They never need the website.

**Passwords**

- *Forgot password?* on the sign-in page emails a link. It also works for someone who only used Google before.
- *Your account* (top right) → **Set a password** or **Change password**. At least 10 characters.

**On a phone** every list becomes cards, one under the other. Nothing needs a sideways scroll.

**At the top of every page:** find a member by name, email or phone; change between light and dark; and your account,
with your role and *Sign out*.

**To add an owner:** put the email in `functions/.env.nikah-prod` as `ADMIN_EMAILS=...` (git ignores this
file), then deploy the functions.

---

## Every day

### Dashboard `/`

The first page. It shows:

- **The banner**: how many things wait, and a button to the first one. Reports come before routine work.
- **Needs a decision**: how many profiles, documents and reports wait. Tap one to open it.
  Red words mean something has waited more than a day.
- **Last 14 days**: three tabs, sign-ups, approved profiles and reports. Each says this week's number and how it compares
  with last week. Tap one to see it large. Put the mouse on the line to see a day, or use the arrow keys. The
  dashed end is today, which is not over yet.
- **Members**: everyone who signed up, as stars. The colour says where the profile is: approved, waiting, asked to
  change, rejected, or not submitted yet. One star is one member. With more than 100 members, one star is 1%.
- **Right now**: live in discovery, open matches, proposals waiting, purchases in the last 30 days, suspended, and
  deletions that are still running.
- **How far members get**: of everyone who signed up in 7, 30 or 90 days, how many sent a profile, went
  live, looked at others, proposed, matched and shared numbers. It is drawn as a river that gets narrower, and it
  names the biggest drop. Use it to see where people stop. It counts from December 2026, when the history started.

### Profile reviews `/review`

New profiles and edits that wait.

1. Pick one from the list. A tag says what it is, for example *Live · not checked*.
2. Read the profile. Automatic **checks** mark things to look at, such as a phone number in the text, or an
   age that does not fit. They only advise. **A bride under 18 or a groom under 21 cannot be approved.** When someone is
   only just old enough, compare the date of birth with the ID.
3. Look at the photos. Mark any photo that must be changed.
4. Decide:
   - **Approve**: live and checked.
   - **Ask for changes**: hidden. Write what to fix. The member sees your message.
   - **Reject**: hidden. Write the reason.

If the member sent a newer version while you were reading, the website refuses your decision and loads the
new one.

### Documents `/documents`

IDs, education and work proofs. Open the file (the link works for 5 minutes, and opening it is logged), then
**Approve**, ask for a **New upload**, or **Reject**. An approved ID **and** education proof give the Verified badge.

**Earlier uploads.** After you ask for a new file and the member sends it, the old one stays under it, with what you wrote.
Open both and compare. An admin can press **Approve this one** on the old file, for example when it was fine after all.
On the member's page an admin can also press **Approve anyway** on a file that was turned down, without waiting for a new
one. An approval cannot be taken back here, so look first.

### Reports `/reports`

What members reported. The page shows the reason and the details, and how serious it is (High, Check,
Normal). **It never shows who reported.**

| Button | What it does |
|---|---|
| Dismiss | The report is closed. Nothing happens to the member |
| Uphold | The report is right. It counts in their risk score |
| Hold profile | Hides them from everyone while you look |
| Release hold | Shows them again |

Three different people reporting someone hides the profile by itself. Everyone on the team who uses the app gets a
notification for each new report.

### Fraud & risk `/risk`

Members with the most warning signs, highest first. *How the score is made* explains the points, and shows every
member on the list as a star on a line from 0 to 100: low, medium or high. It only says where to look. It never does
anything to a member.

### Community questions `/questions`

New questions, answers to read, and answers that members reported. The full flow is in
[06-ask-a-scholar.md](features/06-ask-a-scholar.md).

### Chat with members `/support`, `/support/:uid`

**Admins only.** Members who wrote to the team from the app, the longest wait first. Open one, read it, and answer. The
member sees *MyQalb team*, never your name, and gets a notification. *No answer needed* takes it off the list. Never ask
for a password, an OTP or a UPI PIN. See [12-chat-with-our-team.md](features/12-chat-with-our-team.md).

### Questions for you `/desk`

Only for scholars, legal experts and relationship advisors. They see the open questions of their madhab, the legal
questions, or the relationship questions, take one, and write the answer with its references.
A scholar who is not also a reviewer sees this page and nothing else. From build 19 they can do the same in the app, on the
phone, and most will not need the website.

---

## Members

### Members `/members`

- Search by email, phone, account ID or name. A 10-digit number is taken as Indian. A name is matched from
  its first letters.
- Choose 25, 50 or 100 on a page.
- **Test profiles** shows the fake profiles we made for testing.
- Tick members, or *Select all*, to do one thing for up to 100 at once: hold, suspend, lift, delete, or give
  credits. If one fails, the others still happen, and you see the result. To delete, you type
  `DELETE <count>`.

### A member's page `/members/:uid`

| Part | What is there |
|---|---|
| Account | Sign-in details, joined, last sign-in |
| Profile and photos | The live profile and the draft. Remove one photo, or clear one text (About me, work, employer, family background, location) |
| Documents | Status and files |
| Activity | Credits, proposals, blocks, and chats **without their words**. Close a chat for safety |
| History | Everything that happened to this member, 50 at a time |
| Actions (admins) | Suspend, lift, give credits (−100 to 100) or Premium (up to 366 days), delete |
| Legal (owner) | Legal record and legal hold |

When you remove a photo or text, the member is told why. When you close a chat, both are told that our team
closed it, and not who asked.

**Suspend and ban.** Suspend stops sign-in and hides the profile. It can be lifted. A box lets you also ban
the number and email, so they cannot join again.

**Delete** is final. You type the account ID. It runs the same steps as when a member deletes their own
account.

---

## For admins

| Page | What it is for |
|---|---|
| Payments `/payments` | Every purchase. Empty until Google Play is ready |
| Team `/team` | What each role can do, who works here, and who is invited. Send an invitation again, or take it back. Removing a role ends their session at once |
| Bans `/bans` | Banned numbers and emails, shown only as a hint. Lift a ban here |
| Announcements `/announcements` | Write to everyone, or to women or men, one city, or Premium. **Count first, then send.** Title up to 60 letters, message up to 300, at most 2 a day. Members who turned off suggestions get no push, but still see it in the app |
| Products and universities `/catalog` | What each product gives, show or hide it, add one. A hidden product that someone already paid for is still given. Add or hide a university. A new one shows its short form until a new build brings its logo |
| Settings `/settings` | Every limit and switch, see [SETTINGS.md](SETTINGS.md) |
| Audit log `/audit` | Every staff action: who, what, when. Green is a yes, such as approve. Red is a no, such as suspend or reject. Amber is a wait, such as a hold |

### Agents `/agents`

People who arrange marriages and bring others to MyQalb. What they can do in the app is in [14](features/14-agents.md). Only admins
see this page.

> Add the first agent only after build 20 of the app is out. On an older app they would start as a member, and then their number
> can not be an agent any more.

**To add an agent:** call them first. Write the mobile number they sign in with, the name people see, their city, and a private note
if you want one. Press *Add agent*. A message for them appears: send it on WhatsApp. They sign in to the app with that same number
and their page opens.

| Button | What it does |
|---|---|
| Change | The name, city or note. The number stays. For a new number, switch the old one off and add the new one |
| Show the message | The message again, for someone who has not signed in yet |
| Take the invite back | Before they signed in |
| Switch off, Switch on | Closes their page at once, or opens it again. Nothing is lost |
| People | Everyone they brought who said yes, with a link to each. Look here now and then: many profiles that are not live, or look alike, mean you should call the agent |
| Delete | Only after switching off. Their page, points and list go. The people keep their profiles |

How many points a profile gives, and how many people may wait at one time, are in Settings → Agents.

**To find new agents, send the form:** write their WhatsApp number, or leave it empty and WhatsApp asks whom to send it to. Press *Send on
WhatsApp*. You can change the message first. The number is not saved.

**To read the answers:** press *Read the answers*. They are in a Google Sheet, not on our server. Only Google accounts you share
the sheet with can open it, so share it with nobody who does not need it. Call the person before you agree to anything. See
their ID on a video call and do not ask for a copy of it in the form.

**To make the form, once:**

1. Open [script.google.com](https://script.google.com) with the Google account of MyQalb, not a personal one. Choose *New project*.
2. Delete what is there, paste all of [agent_form.gs](../tool/agents/agent_form.gs), and save.
3. Press *Run*. Google asks for permission, because the script makes a form and a sheet. It may say the app is not verified: it
   is your own script, so choose *Advanced* and go on.
4. The *Execution log* shows three links. Paste the first two on the *Agents* page and press *Save links*. Running it again
   makes no second form. It shows the same links.
5. **Open the form link in a private window.** It must open without signing in. If it asks for an account, open the third link, go
   to the sharing settings of the form, and let *anyone with the link* answer.
6. Send one answer yourself, see it in the sheet, and delete it.

To change a question later, use the third link. The link people open stays the same.

**To stop the app for repairs:** Settings → Maintenance mode. Everyone sees "back shortly" until you turn it
off. Nothing is lost.

**To force an update:** Settings → Oldest app build allowed. Write the build number, for example 12. Older
apps show an update screen. Do this only after the new version is easy to get.

---

## For the owner

### Scholars & experts `/scholars`

Add, change, trust or switch off a scholar, an advocate or a relationship advisor, and write the page members see about
them: about, studies, work, city and languages. See the degree or certificate of an advisor first. Check an
advocate's enrolment number on the bar council's own list first.

**Only their email is needed.** *Add … and copy the invite* saves the page and copies a message for WhatsApp. They install the
app, sign in with Google with that email, and their own pages open. The list says *Invited, not signed in yet* until then, and
*Copy invite* copies the message again. See [06-ask-a-scholar.md](features/06-ask-a-scholar.md).

**To change one:** *Change*, edit, *Save*. If something is missing, the reason is in red beside *Save*. A year must be written in full and
cannot be in the future: leave it empty for someone who is still studying. The email cannot be changed: another email makes another
person. Add them with the new email and switch the old one off.

**To take one away:**

1. *Switch off* in the list. Their page is hidden and they cannot answer. *Switch on* brings them back. Someone who has not signed in
   yet has *Take the invite back*, and is gone at once.
2. *Delete* now shows beside their name. Type `DELETE`. Their page, email, studies and work are deleted for good. Answers that members
   can already read stay, with the name they were given under. If an account in the app is theirs, it stays.

### Legal records `/legal`

For a real legal case only: a police request, a court, or a lawyer's notice.

1. Open the member → Legal card.
2. Write the **case reference** (for example an FIR number) and the reason.
3. **Make legal record** copies one whole chat, with the messages and both members' names, emails and
   numbers. It is kept where only the server can read it, with a fingerprint that shows if anything changed.
4. The Legal records page lists them. You can open, print or download one.
5. **Delete the record when the case is over.**

**Legal hold**: if this member, or someone they chatted with, deletes their account, those chats are first
copied into legal records.

Making, opening and deleting a record are all in the audit log.

> The privacy policy must tell members that messages can be kept for legal reasons, before this is used for
> real. See [OPEN_ITEMS.md](OPEN_ITEMS.md).

---

## If something goes wrong

| Problem | What to do |
|---|---|
| "Reviewers only" or "Admins only" | The role was just added. Sign out and in again |
| Google sign-in is refused | The website address must be in Firebase → Authentication → Settings → Authorized domains |
| A list does not load, and says "index" | The Firestore indexes are not deployed |
| A button does nothing | Look for the red message at the top. The reason is there |
| A new page says the function is not found | The functions were not deployed after the last change |

## Where the code is

| Part | File |
|---|---|
| Pages | [admin/src/pages/](../admin/src/pages/) |
| Menu, routes, who sees which page | [App.tsx](../admin/src/App.tsx) |
| Sign-in and role | [session.tsx](../admin/src/session.tsx) |
| All server calls | [api.ts](../admin/src/api.ts) |
| Colours and layout | [styles.css](../admin/src/styles.css) |
| Automatic checks on a profile | [checks.ts](../admin/src/checks.ts) |
| Server | [admin.ts](../functions/src/admin.ts), [review.ts](../functions/src/review.ts), [legal.ts](../functions/src/legal.ts), [qa.ts](../functions/src/qa.ts) |
