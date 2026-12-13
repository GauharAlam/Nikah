# Open items

What is not done, not deployed, or known to be wrong. When you finish one, delete it from here and write it in
[CHANGELOG.md](../CHANGELOG.md).

Last checked: 13 December 2026.

---

## 1. Built, but not live yet

These are on the branch `feature/trust-and-nikah-journey` and are **not deployed**:

| What | What it needs |
|---|---|
| Ask a scholar (app, server, admin website) | Deploy the indexes, then the functions, then the admin website. Then a new app build |
| Calmer profile page, new Deen & Practice and Verification pages | A new app build (build 13) |
| Landing website in green | `npx --prefix functions firebase deploy --only hosting:landing` |
| Admin website in green, and the phone-width fix | `npx --prefix functions firebase deploy --only hosting:admin` |

**Order matters:** indexes → functions → websites → app. If the app goes first, the new pages show errors.

Before *Ask a scholar* opens: add at least one scholar, and a few common questions with answers.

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
| [landing index.html](../landing/src/pages/index.html) | "every member signs in with a verified phone number" | Google sign-in works too, and the number is optional |

## 4. Small bugs

None known. The six found on 13 December 2026 are fixed, see [CHANGELOG.md](../CHANGELOG.md).

## 5. Content that needs a person

- **Hindi and Hinglish** were written by AI. A native speaker should read them, first of all the texts about consent,
  deleting, payment and safety.
- **The twelve questions** and the journey texts: a scholar should read them.
- **University logos**: only 9 of 273 have one. Some institutions may not allow their logo, see
  [UNIVERSITY_LOGOS.md](UNIVERSITY_LOGOS.md).
- **Biodata PDF in Hindi**: the PDF tool cannot print Hindi letters, so it is in English.

## 6. Safety and security

| Item | Why |
|---|---|
| 2-step verification for every staff Google account | The admin website has no other second lock |
| App Check is off | It blocks fake apps from calling our server. Turn it on after the Play release |
| A suspended member can stay signed in for up to one hour | Their token lives that long |
| Photos and documents have no backup | Only the database has a daily backup |
| Add both website addresses to Firebase's authorized domains, if not done | Google sign-in on the website is refused without it |

## 7. Money

- `keepWarm` wakes 25 functions every 5 minutes. It makes the app fast and costs a little each month.
- Every SMS code costs money. Google sign-in is free.
- Set a **budget alert** in Google Cloud, and a cleaning rule for old builds in Artifact Registry. Neither is done.

## 8. For later, when there are many members

| Item | When |
|---|---|
| The list on Today is put in order 60 profiles at a time, not across everyone | After a few thousand members |
| The profile of the day and the weekly job go through every active member one by one | Tens of thousands |
| Search in Ask a scholar looks at the newest 500 answers | Thousands of answers |
| Admin name search matches only the start of a name | When staff need more |
| Tests and deploys by themselves (CI/CD) | Planned by you |
| The legal pages exist twice, in `landing/` and `public/` | Any time. Remove the `public/` ones |

## 9. Decided, so do not build it now

- iPhone app: not planned.
- "Type your own university": put off.
- Wali portal and guardian chat: demo only.
- The app gives no religious ruling of its own. Only scholars answer, with references.
