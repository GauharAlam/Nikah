# Open items

What is not done, not deployed, or known to be wrong. When you finish one, delete it from here and write it in
[CHANGELOG.md](../CHANGELOG.md).

Last checked: 29 December 2026.

---

## 1. Built, but not live yet

**The live photo** (for build 19). Try it on a real phone first: camera, location, and the buttons that open the phone's
settings. The server must go live before the app. From that moment, someone on build 18 or older cannot send a new profile
until they update; the message tells them so. If build 19 is late, turn *Live photo required* off in Settings until it is
out. The privacy text for it needs the lawyer, and location must be in the Play data-safety form.

Build 18 was released on 23 December 2026: Firestore and Storage rules, all functions, the admin website, the
landing and public websites, and the app to the *Early users* testers and the public download link. It was opened on an
Android emulator, but the new pages were not yet tried on a real phone with the live server.

**To do now, for email and password** (steps 2 to 7 in [DEPLOYMENT.md](DEPLOYMENT.md#email-and-password)). Rules, functions and
the app are live. Email/Password still has to be turned on in the Firebase Console. Until then *Continue with email* does
not work. The setting *Email and password required* stays off until the last step. Not yet tried with real emails.

**To do now, for the experts:** open each scholar on the admin website, write their studies and work, and tick that they
agree to show them. Until then their page shows neither. Lawyers and relationship advisors show *Nobody here yet* until
one is added.

**With build 19, for the pages of experts:** functions, rules, the admin website and the app go out together. Then add one expert
with a second Google email of your own, and try it on a real phone: sign in, take a question, answer it, and see that the
notification comes. Not yet tried on a real phone. Send invites only when build 19 can be downloaded, because build 18 does not
have these pages.

**With build 19, for the Team page** ([13](features/13-for-our-team.md)): functions, rules, the admin website and the app go out
together. The new notifications open pages that only build 19 has: on build 18 a tap in the list says *Page not found*, so
everyone on the team updates first. Then try it on a real phone with a second email of your own as a reviewer: the lock, one
ID, one report, and a tap on a notification while the app is closed. Not yet tried on a real phone.

**With build 19, the new colours.** The app is teal and gold, and so are its logo and icon. The websites are still green, with
green pictures of the app. Change them together with build 19, not before, or the site shows an app nobody can download:

1. The codes at the top of [landing/styles.css](../landing/styles.css) and in [public/site.css](../public/site.css), from
   [DESIGN.md](DESIGN.md#the-names).
2. `python3 tool/brand/render_brand.py --sites`, for the logo of the landing and admin websites.
3. `python3 tool/landing/make_screens.py`, for the pictures of the app.
4. `node landing/check.cjs`, then look at every page. The brand colour of the admin website can stay or follow; its other colours
   say which job a page is for, and stay.

**The security and cost check of 29 December 2026** is in the code, and not live. Until it is deployed, the live server still
has every hole it closes, see *Not released yet* in the [CHANGELOG](../CHANGELOG.md). Deploy it in this order:

1. `firestore:indexes`. This also turns on the deleting of old counters (`rateLimits`).
2. `firestore:rules`. From then on, a draft opens only for its owner. The admin website and the app already ask the server.
3. `functions`, all of them, because the libraries changed. The tool asks whether to delete the five functions below. **Say
   yes.** `everyMorning` does their work, and while they stay, they cost money and send the same notices.

   ```text
   expireProposals  expireContactRequests  remindPendingProposals  nudgeUnfinishedProfiles  sendWeeklyDigest
   ```

4. A day later, look at `config/upkeep` in the database: `photosClean` must be true. Then no old photo holds a place any more.
5. The app with build 19. Older builds keep working.

Then open one profile with photos, and send one message, on a real phone.

**To do soon:** raise the minimum build (admin website → Settings), once people have had a few days to update. Until
then:
- On build 17, a member can tap the journey steps but cannot say yes or no. Someone who set partner states on build 18
  and later saves preferences on build 17 loses the states.
- On build 16, a message with a number or link only says "Not sent", and the privacy, terms and support links open
  example.com.
- On build 15, a family member's chat messages look like messages from the match.

A pair that talked before build 18 gets the first tick of the journey with their next message. Uploads of a document that
were replaced before build 18 are not listed.

**When something waits here, the order matters:** indexes → functions → websites → app. If the app goes first, the new
pages show errors.

**Before adding a legal expert:** ask a lawyer to check the page against the Bar Council rules on advertising. The page now
also lists their education.

**Before adding a relationship advisor:** see their degree or certificate, and speak to them once.

**Who answers members:** the chat with our team needs an admin who looks at it every day.

**To do now:** the *Community* tab is open, but has no scholar and no answers until you add them. Add at least one
scholar (admin website → Scholars & experts), and a few common questions (Community questions → Add a common question).

**Wali in chats:** the privacy policy
needs a line, checked by a lawyer: a family member can read and write in a chat when the member allows it, and
both people are told.

## 2. Before the Play Store

| # | Item | Who |
|---|---|---|
| 1 | Play Console account | You |
| 2 | A release key, and a backup of it somewhere safe. Today the app is signed with a debug key | You |
| 3 | A lawyer checks the privacy policy and terms. Fill every "To be confirmed": legal name and address, grievance officer, how long data is kept, liability, governing law. Then remove the draft notice | You and a lawyer |
| 4 | The privacy policy must say that messages can be kept for a legal case | Lawyer |
| 5 | See that no test profile is left: Admin → Members → Test profiles. The 100 were deleted on 18 December | You |
| 6 | Products, prices, licence testers, and Google's notification topic, for payments | You. Steps are in [DEPLOYMENT.md](DEPLOYMENT.md) |
| 7 | A first real payment, a renewal and a refund | You |
| 8 | Put the app's signing fingerprint in `public/.well-known/assetlinks.json`, so shared links open the app directly | Developer |
| 9 | A support email that is not personal | You |
| 10 | Confirm the name and the app ID. The ID can never change after release | You |
| 11 | The Data safety form. The answers are in [DEPLOYMENT.md](DEPLOYMENT.md) | You |
| 12 | A try on real phones from start to end: SMS sign-in, profile, approval, proposal, chat, push | You |

## 3. Words that are not true today

New profiles go live **at once** and are checked **after**, because `reviewBeforeLive` is off. But some texts still say
the old thing. **Decision, 13 December 2026: keep the texts as they are for now.** Before the Play Store, change the texts or
turn the setting on (admin website → Settings → Review before profiles go live). With the setting on, all of them
become true. The landing website was corrected on 28 December 2026.

| Where | What it says | The truth now |
|---|---|---|
| [welcome_screen.dart](../lib/screens/welcome_screen.dart), page 2 | "Every profile is ID checked by our team before it goes live" | Checked after it goes live |
| [landing_front_screen.dart](../lib/screens/landing_front_screen.dart), the small pill | "Every profile is ID checked" | True only after a reviewer has looked |
| [public/index.html](../public/index.html) | "Every profile is checked by our team before anyone can see it" | Same |
| Terms: [landing](../landing/src/pages/terms.html) and [public](../public/terms.html) | "checked by our team before other members see it" | True for edits, not for a new profile. A lawyer must see this one |

## 4. Small bugs

None known. The six found on 13 December 2026 are fixed, see [CHANGELOG.md](../CHANGELOG.md).

## 5. Content that needs a person

- **A wrong gender.** After a profile is sent, the member cannot change it; Edit Biodata has *Write to our team*
  for it. The admin website has no way to change it yet, so today it is changed by hand in the database (the
  `gender` field in `drafts/{uid}` and `profiles/{uid}`), after checking the member has no matches or chats.
  A proper tool on the admin website is still to build.

- **Hindi and Hinglish** were written by AI. A native speaker should read them, first of all the texts about consent,
  deleting, payment and safety.
- **The twelve questions** and the journey texts: a scholar should read them.
- **University logos**: only 9 of 273 have one. Some institutions may not allow their logo, see
  [UNIVERSITY_LOGOS.md](UNIVERSITY_LOGOS.md).
- **Biodata PDF in Hindi**: the PDF tool cannot print Hindi letters, so it is in English.

## 6. Safety and security

| Item | Why |
|---|---|
| 2-step verification for every staff Google account, and a strong password for anyone who uses one | The admin website has no other second lock. A password has no second step at all, so admins and the owner should use Google |
| App Check is off | It blocks fake apps from calling our server. Turn it on after the Play release |
| Limit the API key of Firebase in the Google Cloud Console: the Android key to our app ID and its fingerprint, the browser key to our website addresses | The key is not a secret, but without a limit anyone can use it to ask for SMS codes on our bill |
| Look again that SMS codes go only to India (Firebase Console → Authentication → Settings → SMS region policy) | Fake sign-ins from other countries are the most common way to get a big SMS bill |
| No limit on how many photos or documents one person can upload | Storage rules cannot count files. Each is under 10 MB, but a script could fill the storage and cost money. App Check and a budget alert are the answer |
| The email a member types is not checked | Someone could type another person's. It is shared only by a member without a number, after both agree. Either send a link to check it, or always share the Google address |
| Check that **Anonymous** is off in Firebase Console → Authentication → Sign-in method | With it on, anyone could make accounts without a number or a Google account. Email and password was off on 14 December. Switch it on with build 18, see section 1 |
| Photos and documents have no backup | Only the database has a daily backup. *Soft delete* on the storage bucket brings a deleted file back for 7 days; see in the Google Cloud Console that it is on |
| 7 moderate warnings in `npm audit` | All are in tools used only on our computer. What runs on the server has none |
| Add both website addresses to Firebase's authorized domains, if not done | Google sign-in on the website is refused without it |

## 7. Money

- The bill was ₹131 for 1 to 20 December 2026, ₹96 of it for functions: about ₹3 to ₹4 every day, and more on days when
  all functions were deployed. `keepWarm` was turned off on 20 December. Look at the daily cost on 23 December.
  Some screens may now take a few seconds to open after a quiet time.
- Deploy only the functions that changed (`--only functions:name`), and several changes together. A full deploy builds every
  function again and costs about ₹3.
- Google gives 3 scheduled jobs free. From the next deploy we have 3, not 7. That saves about ₹35 a month.
- Also from the next deploy: smaller photos, photos kept on the phone for 14 days, and far fewer reads for the evening and Sunday
  notifications, visitors, Community and opening profiles. Reads and photo downloads are what grows with the number of members.
- Every SMS code costs money. Google sign-in is free.
- Set a **budget alert** in Google Cloud (Billing → Budgets & alerts), for example at ₹500 a month. Not done. It only sends an
  email; it stops nothing. (Old function builds are already deleted after 1 day.)

## 8. For later, when there are many members

| Item | When |
|---|---|
| The list on Today is put in order 60 profiles at a time, not across everyone | After a few thousand members |
| The profile of the day and the weekly note go through every active member one by one | Tens of thousands |
| Community shows the newest 120 answers, and a search or a filter looks at the newest 500 | Thousands of answers |
| Admin name search matches only the start of a name | When staff need more |
| Tests and deploys by themselves (CI/CD) | Planned by you |
| The legal pages exist twice, in `landing/` and `public/` | Any time. Remove the `public/` ones |

## 9. Decided, so do not build it now

- iPhone app: not planned.
- "Type your own university": put off.
- Wali portal and guardian chat: demo only.
- The app gives no religious ruling of its own. Only scholars answer, with references.
