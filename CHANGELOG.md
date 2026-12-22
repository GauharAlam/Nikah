# Changelog

What changed in each build, newest first. The build is the number after `+` in the version.

**When you make a new build:** rename *Not released yet* to the new build and date, and start a new empty one.

---

## Not released yet

**App** (for the next build, 18)
- **A new way to make your profile.** Three parts: first *About you* (basics, address, deen and family, studies and
  work, about you and photos), then *Your future partner*, then *Finish* (verification and one last look). Short
  choices are pills you tap, every step is a set of cards that slide in, a small page marks each finished part, and the
  Next button names the next step. The review is grouped by part, and Edit brings you back to it. A profile started on
  an older build carries on near where it was. Edit Biodata asks in the same order.
- **Bride and groom in plain words.** The first screen says *Ladki* and *Ladka* under *A bride* and *A groom*, and a
  line says whose profile it makes and who you will see. Step 1 says *Male · Ladka (groom)* and *Female · Ladki
  (bride)*. It can be changed until you submit; the review shows it once more. After that, Edit Biodata shows it
  locked, with a button that writes to our team with the words ready.
- **Fixed:** the round knob of a switch that is on (such as *Same as permanent address* and the partner switches) was
  green on green and could not be seen. It is white now.
- **Two addresses.** *Permanent address* (where the family home is) and *Current address* (where you live now, for
  work or study), each as city, state and country. The current one is the permanent one until you turn off *Same as
  permanent address*. Both are in step 2 and in Edit Biodata. Others see the city and state only, never a house
  address. On a profile: *Permanent address*, and *Current address* when it is another city.
- **Partner from which states.** In partner preferences, choose one or more states, such as Delhi and Bihar. People
  whose permanent or current address is in one of them come first; others are still shown. *Only show these states*
  makes it strict.
- **More professions:** HR / Human Resources, Manager / Management, Operations / Administration, and Product / Project
  Manager.
- **Fixed:** a list to choose several from no longer runs off a small screen.

**Admin website** (not live yet)
- A member's page shows both addresses and the partner states.

**Server** (not live yet)
- New draft fields `currentState` and `currentCountry`, and partner preferences `partnerStates` (up to 10) and
  `partnerStatesStrict`. Today and the profile of the day put people from the chosen states first.

## 1.0.0+17 · 20 December 2026

**App**
- **A new Community page.** One clear card to ask, with the three steps and *How it works*. The scholars are shown, and
  each has a page: who they are, languages, what our team checked, and their latest answers. Saved answers have their own
  page, and asking is now in numbered steps.
- **Legal experts.** Advocates can answer questions on Indian marriage law. This part shows only once one is added.
- **Chat with our team.** Write to us from Community, Me or the review page. A reply comes as a notification.
- **Your wali in every chat, if you want.** A new chat first asks: add my wali, or continue without. You must choose, and
  you can change it later with the family icon.
- **Easier for a wali to connect.** The invitation has the steps and the download link. *I have a family code* is now on
  the first page and in Me, a number can be confirmed there, and +91 is added by itself.
- **Chats are text only.** Phone numbers, links, emails and social media names cannot be sent. The reason shows at once.
- **A livelier chat.** Two ticks turn blue when your message is read, bubbles spring in, emoji alone are large, and the
  list of chats has a new look.
- **A tab opens on its main page.** Coming back to Journey shows Journey, not the Activity page left open before. The
  same in Me and Community. Only a question you are writing is kept.
- **Notifications have the Nikah logo.** On the phone, the logo and the brand green in place of a plain square. The
  list has a new look: what is new first, and an icon and label for each kind. Times are now in the chosen language.
- **Fixed:** the privacy, terms, support and app links. Build 16 was made without them, so they opened example.com.

**Admin website**
- **Chat with members.** Read and answer people who write to the team, the longest wait first.
- **Legal experts** beside scholars, and the page members see: about, languages, city, enrolment.

**Server**
- New functions for the pages of scholars and the chat with our team. The rules refuse numbers and links in a chat.

**Admin website** (live since 19 December 2026)
- **A new look**, in light and dark. Each kind of work has its own colour, every page its own icon. A clearer dashboard,
  member page, reports, team and settings, and it works on a phone.
- **Sign in with email and password**, beside Google. Forgot password, and set or change your password.
- **Invite people by email** on the Team page. They get their role when they prove the email is theirs. The page says
  what each role can do.
- Find a member from any page. A button for light, dark or same as the computer. A preview of an announcement on a
  phone.

**Server** (live since 19 December 2026)
- A password sign-in without a staff role is refused everywhere, in functions and rules.
- `keepWarm` is off since 20 December, to lower the bill. Some screens may open slower after a quiet time.

## 1.0.0+16 · 19 December 2026

**New**
- **A wali in the chat, only if you allow it.** Family Circle has a new permission, *Read and write in my chats*,
  off at the start. The family member then sees your open chats on their family page and can write in them.
- Both people are always told: a line in the chat when it starts or ends, a notification to the other person, a
  notice at the top of the chat naming who can read it, and a gold bubble with the name and relationship on every
  family message. Either person can end the chat.

- **Brothers and sisters.** The single *Siblings* question is now two: total number of brothers and total number
  of sisters. Older answers still show until changed.
- **Interests and lifestyle** (optional): up to 8 interests, smoking and fitness. In step 2, Edit Biodata, the
  profile page and the Biodata PDF.
- **Non-smokers only** filter.

**Changed**
- The Family Circle text no longer says family can never see chats. It says they see them only if you allow it.
- About & Help: *Can my family see my chats?* now says only a trusted guardian or wali you allow, and the other
  person is told.
- **Personality quiz** is no longer on the Me tab. It is offered in chat, after both accept a proposal, and the fit
  on a profile shows only once you are matched.
- **Community:** the pencil button is gone. *Ask anonymously* did the same thing.

**Fixed**
- The Filters count ("3 profiles match") could be bigger than what Today showed, because the phone counted every
  profile it had ever loaded. The server now counts, by Today's own rules.

**Server:** new functions `familyChats`, `familyMessages`, `familySendMessage`, `chatFamily` and
`countIntroductions`; `fetchIntroductions` now shares its rules with the count; the new profile fields are checked on
submit and published; the database rules allow the new draft fields; the admin website shows them. Deploy functions,
Firestore rules and the admin website before this build goes out.

## 1.0.0+15 · 18 December 2026

**New**
- **School of thought** (Hanafi, Shafi'i, Maliki, Hanbali, Salafi, None). Required on the profile, shown on it, and in
  the biodata PDF.
- **Mask my profile** (Settings): others see a blurred photo until you match. The blur is made on the server.
- **Credit wallet** (Me → Credit wallet): credits left this month and bought, and the history of every credit.
  Premium members get 60 contact credits a month instead of 30.
- **Personality quiz** (Me → Personality quiz): eight questions, four results. The result shows on the profile and in
  chat, with how well two people fit.
- A gold **Premium** mark that everyone sees, on the Today card, the full profile and the Me card.

**Better**
- The **Scholars** tab is now **Community**, with a new look: big tiles (Questions, Ask anonymously, Experts, My
  questions, Saved), trending topics, madhab pills, answers shown as cards with a thumbs-up, references and Save, and a
  pencil button to ask. Answers can be saved on the phone.
- The green pill in the tab bar glides to the tab you tap, see-through on the way, instead of jumping.
- A new chat look: green bubbles grouped by person, day labels, ticks, a welcome card, and gentle animation. Reply
  ideas are never cut off.
- Making a profile: *Your future partner* has its own page (step 3 of 7).
- Your round photo on the Me card and on the Me tab.
- The notification bell is at the top right of Today. Activity no longer has a second list of notifications.
- "Ask for their number" shows only after a proposal is accepted.
- A withdrawn proposal no longer hides the profile; the ✕ hides it.

**Fixed**
- Notifications opened twice, or a push for the page already open, no longer pile up pages that Back must close.
- Applying filters no longer makes the page load again and again.
- Pages that were in two places (in Me and in Settings) are now in one.

## Server update · 14 December 2026

A security check of the whole app. Only the server and the database rules changed, so the app stays build 14.

**Safety**
- One profile with the wrong kind of value can no longer stop the Today list for everyone, or the team's review list.
- A profile the team took down waits for the team when it is sent again. Before, it went live at once.
- A held, rejected or suspended profile does not come back by pausing and resuming, by an approved edit, or by
  releasing a hold. Pausing also stays, if an edit is approved meanwhile.
- A member taken down cannot use the list, open profiles or send requests with an old sign-in.
- A legal hold moved to its own place, where the member cannot read it. Nor can they read how many members reported
  them.
- A match partner can no longer break the other person's chat list, or fill the shared answers with other things.
- A phone number, link or handle is looked for in every field members can read, not only in the long texts.
- Every text in a profile has a longest length, and a date of birth must be a real one.
- Someone without a profile can block only people they are connected with.
- When a number is shared, the email is no longer sent with it.
- At most 20 documents can be sent for checking in a day.

**Fixed**
- The Verified badge stays after an edit is approved, and counts documents checked before the profile was live.
- An approved edit no longer makes an old profile "New" again.
- A degree such as B.Com, or years such as 2018 - 2022, no longer hold a profile back.

## 1.0.0+14 · 13 December 2026

**Better**
- *Ask a scholar* has its own tab at the bottom, **Scholars**. It was a card inside Journey.

## 1.0.0+13 · 13 December 2026

**New**
- **Ask a scholar.** Members ask about nikah and deen. Scholars answer with references. Four madhabs.
- Admin website: pages for questions, the scholar's own desk, and the list of scholars.

**Better**
- The full profile page is calmer, with more space.
- New look for the Deen & Practice page and the Verification page.
- The landing and admin websites now have the app's green colours and logo.
- All documents rewritten in simple English, with a guide for every feature.

**Fixed**
- The admin dashboard no longer moves sideways on a phone.
- Settings and About show the real version. They always said 1.0.0+1.
- Filters: the *Contact Sharing* row is gone. It did nothing.
- Me tab: *Privacy & modesty* now says what is inside, not "Photo blur is OFF".
- The old pages in `public/` show the real support address.
- The web folder has our name, text and green colours.
- Safety, before *Ask a scholar* opened: staff cannot work out who asked a question, another member cannot mark or
  report a private answer, the limit of two questions a week holds when many are sent at once, and a deleted scholar
  leaves no contact details.
- A staff or scholar role can be given only to a verified email.
- Admin → Reports no longer tells staff to ask the reporter for screenshots. They cannot see who reported.

## 1.0.0+12 · 10 December 2026

- Icons beside the facts on a profile, on every screen.

## 1.0.0+11 · 10 December 2026

- Share a profile with a link. It opens the app, and the web page shows nothing about the person.
- A notification leaves the list one day after it was seen.
- Activity moved inside the Journey tab. The app now has four tabs.

## 1.0.0+10 · 7 December 2026

- A better way to choose who is shown: fit, how active, how complete, and fairness.
- Every member has a history, for support and safety.
- Admin website: do one thing for many members, ban numbers and emails, force an update, pause the app, switch features on
  and off, announcements, remove a photo or text, close a chat, see how far members get, edit products and universities,
  legal records.
- At most four conversations at one time.
- Refer and earn. Profiles in sections. All towns of India. Logos of nine universities.
- Signing in with Google or with a number now finds the same account.

## 1.0.0+9 · 6 December 2026

- Test builds allow screenshots. Store builds still block them.

## 1.0.0+8 · 6 December 2026

- **New green look.** Today shows one profile on the full screen.
- Live sign for people who are online.
- Welcome pages, a congratulations screen, and a phone number that is optional.
- The form saves by itself. Photos show how far the upload is.
- Reply ideas in chat.

## 1.0.0+7 · 1 December 2026

- The tab bar looks like frosted glass.
- The app starts faster, because the server stays awake.
- Admin website: every member in a list, page by page, and loading shapes instead of text.

## 1.0.0+6 · 1 December 2026

- The back button no longer closes the app from a tab.

## 1.0.0+5 · 29 November 2026

- Sign up in a minute, look around first, and go live at once. The team checks after.
- Profiles with warning signs wait for a person.
- Crash reports, and a daily backup of the database.

## 1.0.0+4 · 17 November 2026

- A clearer and faster admin website.

## 1.0.0+3 · 15 November 2026

- Our own look and five tabs, a welcome animation, and who visited your profile.
- Partner preferences that work both ways, and a list in order of fit.
- Premium page with a three-month plan.
- Profile of the day, reminders, and a weekly message.
- The admin website and the landing website, with draft legal pages.

## 1.0.0+1 · October to November 2026

- First version. Firebase backend, six-step profile, review by a person, proposals, chat, contact requests, Family Circle,
  reports and blocks, privacy switches, data export, account deletion, checked purchases, meetings, and Hindi and Hinglish.

---

Older day-by-day notes are in [docs/history/](docs/history/).
