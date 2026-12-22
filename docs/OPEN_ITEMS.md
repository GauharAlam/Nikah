# Open items

What is not done, not deployed, or known to be wrong. When you finish one, delete it from here and write it in
[CHANGELOG.md](../CHANGELOG.md).

Last checked: 20 December 2026.

---

## 1. Built, but not live yet

Nothing. Build 17 was released on 20 December 2026: Firestore rules, functions, the admin website, and the app to the
*Early users* testers and the public download link. It was opened on an Android emulator, but the new pages were not yet
tried on a real phone with the live server.

**To do with build 18:** email and password, for members and staff. The order matters, and one step is in the Firebase
Console: see [DEPLOYMENT.md](DEPLOYMENT.md#email-and-password). It needs **all** functions and the rules deployed. The setting
*Email and password required* stays off until the last step. Not yet tried with real emails or on a real phone.

**To do soon:** raise the minimum build to 17 (admin website → Settings), once people have had a few days to update. Until
then, on build 16 a message with a number or link only says "Not sent", and the privacy, terms and support links open
example.com. On build 15, a family member's chat messages look like messages from the match.

**Waiting for the next release (build 18):** two addresses (permanent and current), partner states, and four new
professions, what a scholar studied, and relaxed matching. Order: **rules and functions, then the admin website, then the app.** If the app goes first, saving a
profile with a current address is refused. Functions to deploy: `updatePartnerPrefs`, `submitProfile`, `reviewProfile`
and the other functions that publish a profile, `fetchIntroductions`, `countIntroductions`, `getProfiles` and the
other functions that send cards, and the profile of the day. Someone who sets partner states on build 18 and later saves
preferences on build 17 loses the states, as build 17 does not send them.
For the scholars, the new Community tab and the relationship advisors also deploy every function in `qa.ts` (all `qa…`,
`scholar…`, `adminQa…` and `adminScholar…`), and the functions that
delete an account (`requestAccountDeletion`, `retryDeletions`, `resumeDeletion`, `adminDeleteMember`). Then open each scholar on
the admin website, write their studies and work, and tick that they agree to show them. Until then their page shows neither. Lawyers and
relationship advisors show *Nobody here yet* until one is added.

For the earlier uploads of a document deploy `submitDocument`, `reviewDocument`, `getDocumentUrl`, `listReviewQueue`,
`adminListDocuments` and `adminGetMember`, then the admin website. The app needs nothing. Uploads replaced before that are not
listed.

For the new journey steps deploy the rules and **all** functions before the app: opening, closing and deleting a match changed
too.
A pair that talked before this gets the first tick with their next message.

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
| 5 | Remove the 100 test profiles (`test-f-…`, `test-m-…`). Admin → Members → Test profiles → delete | You |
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
turn the setting on (admin website → Settings → Review before profiles go live). With the setting on, all but the last row
become true.

| Where | What it says | The truth now |
|---|---|---|
| [welcome_screen.dart](../lib/screens/welcome_screen.dart), page 2 | "Every profile is ID checked by our team before it goes live" | Checked after it goes live |
| [landing_front_screen.dart](../lib/screens/landing_front_screen.dart), the small pill | "Every profile is ID checked" | True only after a reviewer has looked |
| [public/index.html](../public/index.html) | "Every profile is checked by our team before anyone can see it" | Same |
| [landing how-it-works.html](../landing/src/pages/how-it-works.html), the review step | "Nothing goes live until it passes" | It goes live first |
| Terms: [landing](../landing/src/pages/terms.html) and [public](../public/terms.html) | "checked by our team before other members see it" | True for edits, not for a new profile. A lawyer must see this one |
| Privacy policy: [public](../public/privacy.html) | Signing in uses a phone number or a Google email | From build 18 also an email and a password. Add it before build 18 goes out |
| Privacy policy: [public](../public/privacy.html) | Nothing about the journey | From build 18 the app keeps a member's istikhara and their yes or no about a match, privately. Add it before build 18 goes out |
| [landing index.html](../landing/src/pages/index.html) | "every member signs in with a verified phone number" | Google sign-in works too, and the number is optional |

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
| A suspended or held member can still write in chats they have open, for up to one hour | Their token lives that long. The list, profiles, proposals and contact requests stop at once |
| No limit on how many photos or documents one person can upload | Storage rules cannot count files. Each is under 10 MB, but a script could fill the storage and cost money. App Check and a budget alert are the answer |
| The email a member types is not checked | Someone could type another person's. It is shared only by a member without a number, after both agree. Either send a link to check it, or always share the Google address |
| Check that **Anonymous** is off in Firebase Console → Authentication → Sign-in method | With it on, anyone could make accounts without a number or a Google account. Email and password was off on 14 December. Switch it on with build 18, see section 1 |
| Photos and documents have no backup | Only the database has a daily backup |
| Add both website addresses to Firebase's authorized domains, if not done | Google sign-in on the website is refused without it |

## 7. Money

- The bill was ₹131 for 1 to 20 December 2026, ₹96 of it for functions: about ₹3 to ₹4 every day, and more on days when
  all functions were deployed. `keepWarm` was turned off on 20 December. Look at the daily cost on 23 December.
  Some screens may now take a few seconds to open after a quiet time.
- Deploy only the functions that changed (`--only functions:name`), and several changes together. A full deploy builds every
  function again and costs about ₹3.
- Google gives 3 scheduled jobs free. We have 7. Joining them into 2 could save up to about ₹35 a month.
- Every SMS code costs money. Google sign-in is free.
- Set a **budget alert** in Google Cloud. Not done. (Old function builds are already deleted after 1 day.)

## 8. For later, when there are many members

| Item | When |
|---|---|
| The list on Today is put in order 60 profiles at a time, not across everyone | After a few thousand members |
| The profile of the day and the weekly job go through every active member one by one | Tens of thousands |
| Search in Community looks at the newest 500 answers | Thousands of answers |
| Admin name search matches only the start of a name | When staff need more |
| Tests and deploys by themselves (CI/CD) | Planned by you |
| The legal pages exist twice, in `landing/` and `public/` | Any time. Remove the `public/` ones |

## 9. Decided, so do not build it now

- iPhone app: not planned.
- "Type your own university": put off.
- Wali portal and guardian chat: demo only.
- The app gives no religious ruling of its own. Only scholars answer, with references.
