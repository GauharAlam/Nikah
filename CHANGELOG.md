# Changelog

What changed in each build, newest first. The build is the number after `+` in the version.

**When you make a new build:** rename *Not released yet* to the new build and date, and start a new empty one.

---

## Not released yet

*Live already, since 2 January 2027:* the server, the database index and all three websites. What is under **App** waits for
build 20. Until then the app on the phone is still called Nikah, but its notifications say MyQalb.

**Everywhere**
- **The app is now MyQalb.** The name on the phone, every page, notification and message, the admin website, the landing and public
  websites, the legal pages and the docs. In Hindi and Hinglish too. *Nikah* stays where it means marriage, as in *Nikah
  Journey*.
- **A new logo.** The Arabic word *qalb*, heart, written in the shape of a heart, in the teal and gold of the app. It is the app's icon, and on
  the first page, the landing website and the admin website. Browser tabs and the phone's status bar show only the heart.
- **A support email of its own:** `myqalbapp@gmail.com`, in place of a personal one. In the app, on both websites and in the legal
  pages.
- **The admin website is teal and gold,** like the app and the logo. It was green. The colours of the other jobs stay.

**Admin website**
- **A new look on every page.** A dark teal menu with a gold star pattern, a coloured top on each page with its icon in a star,
  new titles, buttons, tags, forms and windows. In light and dark.
- **The dashboard is new.** The plain bars are gone. The last 14 days are one large line with three tabs, members are
  stars in the colour of their state, and how far members get is a river that gets narrower.
- **Fraud & risk** shows everyone on the list as stars on a line from 0 to 100, and a member's page shows the score as a ring.
- **Announcements** show the message on a phone's lock screen before it is sent.
- **The audit log has colours:** green for a yes, red for a no, amber for a wait.
- **On a phone** lists are cards with words beside the numbers. On a small laptop no button is cut off any more.

**Landing website**
- **A home page that moves.** The logo is written by hand at the top, and the phone rises below it. A biodata
  is copied from phone to phone, then goes back safely into the app. The phone turns as the story of Sara and Yusuf goes on.
  Each yes draws half of a heart, and two make the logo. The arches of the old logo are gone. People who ask their phone for
  less motion see the same page, still.
- A refresh on Inside the app, How it works, Family, Safety or FAQ opens the home page.
- The preview picture of a shared link comes from `myqalbapp.com`.

**App**
- **Agents.** Someone who arranges marriages signs in with the number our team added, and gets a page of their own. They add a person
  with a few details and send the link on WhatsApp. They see how far each one is, and their points. Never chats, numbers, IDs, or whom
  someone likes.
- **Added by an agent?** The person sees who added them and says yes or no before anything else. After a yes the first page is
  already filled in. Settings → *What my agent sees* changes it later.
- **Date of birth when the account is made.** A bride must be 18 or over and a groom 21 or over. Someone younger is stopped there,
  sees no profiles, and nothing is saved. The date fills the profile by itself. Accounts without one are asked once.
- The profile form refuses a groom under 21 too. Before, it was 18 for both.
- **A beautiful Biodata PDF.** The Bismillah, the name on dark teal with a star pattern, and the answers in clear groups, in place
  of one plain list. What is printed is the same: no photo, and the phone number only when the member says so.
- **Fixed:** someone without a profile could not open *Delete Account* from Settings; it went back to Today.
- **Fixed:** in the Biodata PDF, the lines of *About* ran into each other, and an answer typed in Hindi left an empty row.

**Server, admin website and legal pages**
- **A page for agents.** *Agents* on the admin website sends a Google Form on WhatsApp to people who arrange marriages, and opens the
  sheet with their answers. A script makes the form.
- **Agents on the admin website.** Add one by mobile number, switch them off, delete them, and see whom they brought. Two new settings: the
  points for a profile, and how many people may wait for a yes at one time.
- Nobody too young to marry sees profiles, can send one, or can be approved. This also stops an edit by a groom who is
  live and under 21; he stays live until the team decides.
- The team page and the admin website mark a groom under 21, and anyone only just old enough.
- The terms and the privacy page say the two ages.

---

## Server and admin website · 29 December 2026

- **Deleting an expert.** *Scholars & experts* has *Delete* for someone who is switched off. Their page, email and details go. Answers
  members can read stay, with their name, and a question they had taken goes back to the others.
- *Switch off*, *Switch on* and *Take the invite back* are in the list itself.
- **Fixed:** *Save* did nothing when a study or work was not complete, and the reason was far up the page. It is now beside the button.

---

## 1.0.0+19 · 29 December 2026

**App**
- **New colours: teal and gold.** Dark teal in place of green, gold for what shines on it, and a warm red for proposals and hearts.
  The logo, the app icon and the websites too.
- **One class for every colour.** `AppTheme` is the only file with colour codes, and pages, buttons and fields take their colours
  from it by themselves. A new test stops a page from having a code of its own, and checks that every text is easy to read.
- **First tips.** After a profile goes live, a new member sees what each button does, on the page itself: three tips on
  Today, one on the first proposal, and one on the first match. *Skip* turns them off. *How to use the app* on the Me tab
  shows them again. Members from before do not get them. The sheet after approval is shorter and only shows the limits.
- **Her wali in a new chat.** With the new setting on, a woman's new chat opens only once her wali has joined. She sees *Add
  my wali*, he sees why it waits, and it opens by itself. Only a father, brother, uncle or guardian counts. Numbers wait for
  him too. Chats from before do not change.
- **Live photo for verification.** A photo taken in the app with the camera, never from the gallery. Location and automatic
  date and time must be on first. A notice says it is not shown on the profile, is only for verification (KYC), and is
  recorded with its date, time and place. It is on the photos step, in Edit Biodata and on the Verification page. **A
  new profile cannot be sent without it.** Members who are already live are not stopped. Documents are sent as before.
- **Pages for scholars, lawyers and relationship advisors.** They sign in with the email the owner added and their own pages open:
  *Questions*, *My answers* and *My page*. They take a question, write the answer with references, see it as members will, and
  send it. They get a notification for a new question and for news about their answers. They make no profile and see no
  members. An expert who is also a member can go between the two.
- **The Team page.** Reviewers, admins and the owner do the everyday work on the phone: reports, profiles with their ID and live
  photo, community questions, and for admins the chats members started with us. Everything that waits is in one list, the urgent
  first. The fingerprint or PIN of the phone is asked before.
- **The app opens by role.** Someone added to the team by email signs in and is on the Team page, without the steps of a
  member. Someone with a profile of their own keeps the app as it is, with one more row on Me.
- **Fixed:** a notification that also started the app only opened the first page. It now opens what it is about.
- The small review page from the first builds is gone. The Team page takes its place.
- Father, mother and the other relations in Family Circle are now in Hindi and Hinglish too.
- **A meeting note and the answers to the Important Questions refuse numbers, links and emails,** the same as the chat. They were a
  way around it. For a video call, the note may have one Google Meet link, and *Open Google Meet* is on the agreed time.
- Photos of members are kept on the phone for 14 days, so pages open faster and use less data. An ID or live photo is never kept.
  Signing out deletes them.
- Android no longer copies the app's data to Google Drive or to a new phone.

**Security check before the launch, 29 December 2026**
- **Photos no longer give away a home.** A photo from a phone can hold the place it was taken, and members got the file as it
  was. Now they get a new, clean picture. The photos from before are cleaned by themselves in the days after.
- **A block tells nobody.** The blocked person could see it in the match and in the copy of their data. It now looks like any
  conversation that ended.
- **Somebody held or suspended cannot write to anybody from that moment.** Before, open chats worked for up to an hour more.
- A draft, with its number and email, opens only for its owner. Before, a reviewer could read every draft past the audit log.
- A member could read which person of our team had decided about them. That is now only in the audit log.
- At most 300 calls in 10 minutes from one account to one function.
- When our team removed a photo, its blurred copy stayed. A masked profile then showed no photo at all. Both go now.
- A visit is checked before anything is written about it. The address for Apple payments answers nothing while they are off.
- New versions of the server libraries. The check for known holes finds none in what runs on the server (13 before).
- **Fixed:** a paid subscription could fail to be confirmed, because Google moved the order number to another place.

**Cost**
- Three jobs run by themselves, not seven. More than three cost money every month. `everyMorning` does the work of five.
- The evening and Sunday notifications read every profile once, not up to 180 to 500 for each member.
- Visitors, Community and opening profiles read much less from the database. Old counters are deleted by themselves.
- Photos are smaller: 1440 pixels at most.

**Server**
- `submitDocument` takes a `live-photo` with its time and place, refuses one older than 30 minutes, and records the consent.
  It is never on a public profile.
- `expertJoin`, and `expertInvites` for an expert who has not signed in yet. An expert who is switched off loses access at once
  without being signed out.
- **Fixed:** when a question went from one expert to another, the second could be sent the first one's draft and the note from
  our team. Now both are deleted.
- `teamInbox` and `teamProfile` for the Team page. `expertJoin` also takes up an invitation to the team, so the role is there
  after one sign-in to the app.
- **The team is told** about a new report, a profile, changes or a document to check, a new question, and (admins) a member who
  wrote. Never with a name. Each can be turned off, except reports.
- New setting `requireLivePhoto`, **on**. `submitProfile` refuses a profile without a live photo.
- New setting `requireWali`, **off** until an SMS code is tried on a real phone. The server and the security rules check it.

**Admin website**
- *Settings → Conversations → Her wali must be in a new chat*, and *Live photo required* next to the ID setting.
- *Scholars & experts* needs only an email. It copies an invite to send, and shows who has not signed in yet.
- A live photo shows when and where it was taken, with a link to the map and a mark when the place may be faked.

**Websites** (live since 28 December 2026)
- **A new home page.** The two arches of the logo meet and make a door, with the real app in it. It tells the story of two
  example people from the first look to the decision, lets the visitor try the rule that one yes is never told, and shows
  what others see and when. Every phone on the site now shows a real screen of the app.
- Lines that were no longer true are gone: that everyone signs in with a phone number, that a profile waits for a review
  before it goes live, and that you see only people who fit both ways.
- The preview picture shows when a link is sent on WhatsApp.
- The privacy policy has a row for the live photo.

---

## 1.0.0+18 · 23 December 2026

**App**
- **A new way to make your profile.** Three parts: first *About you* (basics, address, deen and family, studies and
  work, about you and photos), then *Your future partner*, then *Finish* (verification and one last look). Short
  choices are pills you tap, every step is a set of cards that slide in, a small page marks each finished part, and the
  Next button names the next step. The review is grouped by part, and Edit brings you back to it. A profile started on
  an older build carries on near where it was. Edit Biodata asks in the same order.
- **New shapes.** The pointed arch around photos and icons is gone, as it cut the corners of photos. The photo on a
  profile is a card with round corners, people in lists are circles, and icons sit on rounded squares. The arch is now
  only in the logo.
- **One line for each photo on a profile.** There were always three lines, however many photos a member had, and dots on top
  of them. Now the lines match the photos, and move as you swipe. The dots are gone.
- ***Mask my profile* and *Show my caste* are on the Me tab,** under *What others see* just below *Your profile*, and no longer inside Settings.
- **A clearer top on Proposals.** One green card with a ring for the proposals left today, and the credits, which open the
  wallet. *Received* and *Sent* share one wide switch.
- **A simpler start.** The first screen has two buttons, *Create account* and *Sign in*. Each opens a page with Google,
  phone and email, in that order. The email and password fields open only when email is chosen. Google's button has its
  real logo.
- **Email and password.** A third way in, *Continue with email*. The email is the username, and a link
  proves it. *Forgot password?* emails a link. When the setting is on, everyone sets an email and a password once, also
  members who joined with Google or a phone. After that, all their ways in open the same account.
- *Settings → Email and password* sets them, or changes the password. Deleting an account asks for the password instead
  of an SMS code, for those who have one.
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
- **Salah and Quran are asked while making the profile,** in step 3, with halal lifestyle. No answer is chosen for the
  member.
- **Fixed:** the app saved *Alhamdulillah, always* for everyone, also for people who were never asked, and showed it on
  their profile. Now nothing shows until they answer. Someone whose saved answer may have been filled in by the app is
  asked again.
- *Deen and values* no longer asks about the marriage timeline (step 1 asks it) or relocation (it was never saved).
- A profile cannot be sent while an earlier step still needs a look.
- **How to use Nikah** shows the numbers that matter each day: free proposals, profiles to view, and *Not for me*. It
  says *daily* for profiles only when Settings counts them by the day. Premium members see *Unlimited*.
- **Activity shows only who visited you.** Its *Timeline* was the same list as the bell on Today, so it is gone.
- **The chat with our team moved to the Me tab.** It is the headset at the top, next to the gear, and no longer a card
  among the scholars in Community. The number of new replies shows there and on *Me* in the bottom bar.
- **More people on Today.** Partner preferences now decide who comes first, and hide fewer people (see Server). The note
  under the preferences says so.
- **Read before you answer.** A tap on a received proposal, a contact request or a sent one opens the full profile.
- **Unread messages show on the chat icon in Journey,** as a number that goes once they are read.
- **The five steps of the journey do themselves.** Talking, the Important Questions and the family meeting tick on their
  own, and the open step shows one button: what to do next. The questions have their own page.
- **Istikhara and the decision are private.** Each person says *Yes* or *No* on their own. Nobody sees one person's answer;
  only when both say yes, both see the good news. After a *No*, the app offers to end the conversation kindly.
- Journey tells you when a match has answered the Important Questions and is waiting for yours.
- **A simple Community tab.** It opens on questions and answers, and a pencil asks a question. The large green card, the
  steps and the row of topics are gone: filters are inside the search box, and *My questions*, *Saved answers* and *How it
  works* are under the three dots.
- **Experts on their own side,** in three lists: scholars, lawyers and relationship advisors.
- **Relationship advisors.** Counsellors and psychologists can answer on choosing a partner, talking to each other, the
  first months, and disagreements. This opens once one is added.
- **A full page for every expert:** a cover, where they work now, about, *Experience*, *Education*, details, and their
  latest answers. A lawyer has no experience or count of answers, because of the Bar Council rules.
- **Fixed:** a list to choose several from no longer runs off a small screen.

**Admin website**
- A member's page shows both addresses and the partner states.
- Two new settings, *Show people outside preferences too* and *Email and password required*.
- **Earlier uploads of a document stay,** under the new one, with the reason they were turned down. An admin can approve
  an earlier one, or one that was turned down.
- A scholar's studies are a list (what, where, year), in place of the one box *Where they studied ifta*. Work is a list too.
- *Scholars & legal experts* is now *Scholars & experts*, with a third kind, relationship advisor.

**Server**
- New draft fields `currentState` and `currentCountry`, and partner preferences `partnerStates` (up to 10) and
  `partnerStatesStrict`. Today and the profile of the day put people from the chosen states first.
- Members may sign in with a password, but only once the email is proved. Before that every function and rule refuses them.
- New functions `startLoginEmail` and `setLoginPassword`, and the setting `requirePassword`, off until we turn it on.
- New functions `saveJourney` and `onAnswersWritten`, a rule for `accounts/{uid}/journeys`, and `talkedAt`, `answered`,
  `meetingAt` and `agreedAt` on a match. Ending a conversation deletes both private notes. A pair who both said yes are
  not closed for being quiet.
- `relaxedMatching`, on by default: sect and marital status no longer hide anyone, and ages up to 5 years outside a range
  are shown. Those who fit still come first. *Only this caste* and *Only show these states* stay strict.
- A document keeps up to five earlier uploads (`previous`). A decision names the file it is about, so a file sent in the
  meantime is never approved unseen.
- A scholar has `studies`, sent to members only when they agreed. Older builds get the places in one line.
- Experts have `work`, sent like `studies`, but never for an advocate. An advocate's studies and a scholar's city are now
  sent too.
- A new desk, `advisor`. Its people and answers go only to an app that asks with `advisor: true`. References are not
  required there.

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
