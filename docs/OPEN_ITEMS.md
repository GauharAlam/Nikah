# Open items

What is not done, not deployed, or known to be wrong. When you finish one, delete it from here and write it in
[CHANGELOG.md](../CHANGELOG.md).

Last checked: 2 January 2027.

---

## 1. Built, but not live yet

**Everything except the app went live on 2 January 2027:** the index, all functions, and the admin, landing and public websites.
Only the app waits, as build 20. People still have build 19.

**Date of birth when the account is made** (bride 18, groom 21). The server and the websites have the rule now. Build 19 does not
ask for the date at the start, but a groom under 21 cannot send a profile any more. To do:
- Look on the admin website for grooms under 21 who are live already. They stay live but cannot change their profile. Decide
  with the lawyer whether to hide them.
- The lawyer should check the two ages and the new lines in the terms and the privacy page.
- Later, set *Oldest app build allowed* to 20. Only then does the server refuse an account with no date of birth.

**The name MyQalb.** Live on all websites and in the notifications since 2 January 2027. Only the app on the phone still says
Nikah, until build 20. Then:
- Change the name in the Firebase and Google consoles, and finish the domain: [steps](DEPLOYMENT.md#our-own-domain).
- Decide the app id before the first Play Store release. It is still `com.gauharalam.nikah`.
- Check that nobody else has registered the name as a trademark, or uses a logo like ours.

**The form for agents.** The *Agents* page is live. The Google Form is still to be made, and its links pasted there:
[steps](ADMIN_GUIDE.md#agents-agents). The lawyer should see the form with
the privacy page, because it asks for a second person's name and number.

**Agents** ([14](features/14-agents.md)): the server and the admin page are live, the app is built. Before the first agent is added:
- Build 20 must be out. An agent or an added person on an older app starts as a normal member.
- The lawyer checks the privacy policy. It needs a line about agents: a second person writes someone's name, age, city and number, and
  it is deleted after 14 days without a yes.
- Phone sign-in must work for real numbers, and every sign-in costs one SMS. Look at the price in
  the Firebase Console.
- Decide what points are worth, and tell the agents. The app names no money.
- Try it with two phones, then with 3 to 5 agents you know.

**Build 19 was released on 29 December 2026:** indexes, rules, all functions, the admin, landing and public websites, and the app to the
*Early users* testers and the public download link. The five old jobs are deleted. It was opened on an Android emulator up to the
first page. **Nothing of it was tried on a real phone with the live server yet.** Try these first:

1. **Live photo:** camera, location, and the buttons that open the phone's settings. Someone on build 18 or older cannot send a new
   profile until they update; the message tells them so. If the live photo makes trouble, turn *Live photo required* off in Settings.
   The privacy text for it needs the lawyer, and location must be in the Play data-safety form.
2. **One profile with photos, and one message**, to see that the new rules let members through.
3. **Pages of experts:** add one expert with a second Google email of your own. Sign in, take a question, answer it, and see that the
   notification comes. Then send invites.
4. **Team page** ([13](features/13-for-our-team.md)): with a second email of your own as a reviewer, try the lock, one ID, one report, and
   a tap on a notification while the app is closed. Everyone on the team updates first: on build 18 a tap on a team
   notification in the list says *Page not found*.
5. **Google Meet:** the button on an agreed video meeting.

**From 30 December 2026,** look at `config/upkeep` in the database: `photosClean` must be true. Then no old photo holds a place any more.

**To do now, for email and password** (steps 2 to 7 in [DEPLOYMENT.md](DEPLOYMENT.md#email-and-password)). Rules, functions and
the app are live. Email/Password still has to be turned on in the Firebase Console. Until then *Continue with email* does
not work. The setting *Email and password required* stays off until the last step. Not yet tried with real emails.

**To do now, for the experts:** open each scholar on the admin website, write their studies and work, and tick that they
agree to show them. Until then their page shows neither. Lawyers and relationship advisors show *Nobody here yet* until
one is added.

**To do soon:** raise the minimum build (admin website → Settings), once people have had a few days to update. Until
then:
- On build 18, a new profile cannot be sent, because it has no live photo. The app is still green.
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
| 9 | Confirm the name and the app ID. The ID can never change after release | You |
| 10 | The Data safety form. The answers are in [DEPLOYMENT.md](DEPLOYMENT.md) | You |
| 11 | A try on real phones from start to end: SMS sign-in, profile, approval, proposal, chat, push | You |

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
- The **budget alert** in Google Cloud is on (Billing → Budgets & alerts). It only sends an email; it stops nothing.
  (Old function builds are already deleted after 1 day.)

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
