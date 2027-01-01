# 2. Profile and review

How a member makes a profile, how it goes live, and how our team checks it.

```mermaid
flowchart TD
  A[Member fills the 8 steps] --> B[Submit]
  B --> C{Made by family?}
  C -->|yes| D[Waits: the person must agree from their own phone]
  C -->|no| E{Warning signs?}
  D --> E
  E -->|yes| F[Hidden. The team checks it first]
  E -->|no| G{Setting: review before live?}
  G -->|on| F
  G -->|off, as now| H[Live at once. The team checks it after]
  H --> I{Reviewer decides}
  F --> I
  I -->|approve| J[Live and checked]
  I -->|ask for changes or reject| K[Hidden. The member sees the reason]
  K --> B
```

---

## The eight profile steps, in three parts

The member first tells us everything about themselves, then who they hope to marry, then finishes.
Each part has its own colour circle at the top, so it is always clear whose details are being asked.

| Part | Step | What it asks |
|---|---|---|
| **About you** | 1. Basics | Who the profile is for, name, gender, date of birth, height, marital status, children, marriage readiness, phone number (optional) |
| | 2. Address | Permanent address, current address, family location, language |
| | 3. Deen and family | School of thought (required), sect and caste (optional), salah and Quran (required), halal lifestyle (optional), family type and values, total brothers and total sisters, family background |
| | 4. Studies and work | University, degree, graduation year, profession (including HR, management, operations, and product or project manager), employment, income range, company |
| | 5. About you and photos | A few words, interests and lifestyle (optional), at least one photo, and the live photo. The first is the main photo |
| **Your future partner** | 6. Partner | Who they hope to marry: age, marital status, sect, caste, states. All optional; changed later from the Me tab |
| **Finish** | 7. Verification | Documents (see below) |
| | 8. Review | Check everything, grouped by part, invite code, and two promises to tick |

**How it looks and moves**
- Short choices (gender, marital status, school of thought, family type, income and so on) are pills you tap,
  not drop-down lists. Long lists (height, caste, university, profession) open a search sheet.
- Each step is a set of white cards with a big title. Cards slide in one after another; the step slides left
  going forward and right going back. A filled picker gets a teal border and a tick.
- The bar at the top says the part, the step in that part and how much is done (for example
  "About you · Step 2 of 5", "25% done").
- When a part is finished, a small page says so (for example "About you: done") and shows what comes next.
- If something is missing, Next shows the reason in a red box that shakes, and the step stays.
- The Next button names the next step ("Next: Address"). From the review, Edit opens that step and the button
  says "Save and back to review".
- A phone set to reduce motion gets no animation.

**Bride and groom, in plain words.** Many members do not know the English words, so:
- The first screen says *A bride* with *Ladki · a woman* under it, and *A groom* with *Ladka · a man*. Once one is
  chosen, a line says it the other way round: "This profile is for a bride (ladki). You will see grooms (ladke)."
- Step 1 says *Male · Ladka (groom)* and *Female · Ladki (bride)*, with the same line.
- Both say it can be changed until the profile is sent, and not after. The review shows it once more (*Profile of*).
- After that, Edit Biodata shows it locked, with *Write to our team*. That opens the chat with our team with the
  words ready: "My profile says …, but it should be …". The admin website cannot change it yet; it is done by hand
  in the database.

**Rules**
- It saves by itself after every change, and when the app goes to the background. Leaving never
  loses anything.
- Back goes to the previous step. On step 1 it saves and leaves.
- A member who was part-way through on an older build carries on near where they were (`stepVersion` 5
  in the draft; `migrateStep` in [ward_profile.dart](../../lib/models/ward_profile.dart) moves older step
  numbers along). Nothing they typed is lost; at most they see one step again.
- **Two addresses**, each as city, state and country, never a house address:
  - *Permanent address*: where the family home is. Required. Stored as `homeCity`, `homeState`, `homeCountry`.
  - *Current address*: where they live now, for work or study. It is the permanent one until they turn off *Same as
    permanent address* (`workSameAsHome`); then it is required. Stored as `workCity` (the old name, kept for older
    builds), `currentState`, `currentCountry`.
  - Others see the city and state. A profile shows *Current address* only when it is another city. Both are in Edit
    Biodata, the biodata PDF and the admin website. Code: [address_fields.dart](../../lib/widgets/address_fields.dart).
- For the city, the member can tap *use my current location*. The phone finds the town once, and only the
  town is saved, never the exact place.
- The server checks everything again on submit (`draftProblems` in
  [rules.ts](../../functions/src/rules.ts)): age (a bride 18, a groom 21, at most 100), a photo, the needed fields, both
  promises, and that every field is the right kind and not too long.
- Only graduates and degree students can join, while `graduatesOnly` is on.
- A member can submit at most 10 times a day.

- **Edit Biodata** asks the same things in the same order: photos, then basics, address, deen and family,
  studies and work, and about you.

**Code.** [onboarding_screen.dart](../../lib/screens/onboarding/onboarding_screen.dart),
[onboarding_shell.dart](../../lib/widgets/onboarding_shell.dart) (parts, progress, part page) and
[profile_form.dart](../../lib/widgets/profile_form.dart) (cards, pills, the slide-in and shake). The choices in each picker are in
[option_lists.dart](../../lib/data/option_lists.dart); towns are in
[india_places.dart](../../lib/data/india_places.dart).

## Brothers, sisters, interests and lifestyle

All optional. Brothers and sisters are asked in step 3, interests and lifestyle in step 5, and all of them in Edit Biodata.

| Field | Choices | Who sees it |
|---|---|---|
| Total number of brothers | 0, 1, 2, 3, 4, 5 or more | Matches only, with the other family details |
| Total number of sisters | 0, 1, 2, 3, 4, 5 or more | Matches only |
| Interests | Up to 8 of 16, such as Reading books, Trekking, Travel, Cooking | Everyone who can see the profile |
| Smoking | Never, Sometimes, Regularly | Everyone who can see the profile |
| Fitness | Gym regularly, Sometimes, Not really | Everyone who can see the profile |

- Brothers and sisters replace the old single *Siblings* answer. A profile that only has the old answer still
  shows it, until the member picks brothers or sisters.
- Tapping a chosen Smoking or Fitness answer again clears it.
- The server accepts only these choices (`choiceProblems` and `PROFILE_CHOICES` in
  [rules.ts](../../functions/src/rules.ts)). A test keeps them the same as
  [option_lists.dart](../../lib/data/option_lists.dart).
- Changes are reviewed by the team like any other biodata change.
- On the profile page they show under **Interests and lifestyle**, and they are printed in the Biodata PDF.

**Code.** [interests_fields.dart](../../lib/widgets/interests_fields.dart) (the same block in step 5 and Edit
Biodata).

## Photos

- Up to 6. JPEG, PNG or WebP, under 10 MB each.
- The grid lets a member add, remove, reorder and choose the main photo.
- The upload card shows one line per photo and plays a small sound when all are done. A phone on
  silent stays silent.
- The member's own files are in `photos/{uid}/`. Only they can read them. When a profile goes live,
  the server puts a clean, smaller copy of each photo in `published/{uid}/`, without the place where it was taken, and
  members get links that work for 60 minutes. A photo that cannot be opened is refused, and our team asks for another.
- **Mask my profile:** when on, others see a soft, blurred copy of each photo until you match. Your
  name and details still show. The server makes the blurred copies (`published/{uid}/{photoId}-blur.jpg`)
  when the profile goes live, when an edit is approved, and at once when the switch is turned on. The
  clear photos are never sent before a match. If a blurred copy cannot be made, no photo is shown at all.
  The card and the profile page say "Photo masked".

## School of thought

Every member picks one: Hanafi, Shafi'i, Maliki, Hanbali, Salafi, or None. It is required for a new
profile (step 3) and for every edit, so members who joined before it existed are asked the next time
they edit. The server checks it too (`madhabProblem` in [rules.ts](../../functions/src/rules.ts)). It is
shown on the full profile under Religion and in the biodata PDF. It never hides anyone from anyone.

**Code.** [photo_manager.dart](../../lib/widgets/photo_manager.dart),
[upload_progress.dart](../../lib/widgets/upload_progress.dart), `publishPhotos` in
[review.ts](../../functions/src/review.ts).

## Deen & Practice

**What it is.** Three questions: **Salah** (how often you pray), **Quran** (how comfortable you are reciting) and
**Halal lifestyle** (choose all that fit). From build 18 they are asked in step 3 of the profile, where salah and Quran
must be answered. *Deen and values* on the Me tab has the same questions, to change them later.

**Who sees it.** Salah and lifestyle show on the profile and count in the match score. The Quran answer is seen only by
our team.

**Nothing is chosen for the member.** Until they answer, the draft holds an empty text and the profile shows no prayer
line. Builds before 18 saved *Alhamdulillah, always* and *Intermediate* for everyone, asked or not. So build 18 reads
those two together, with no lifestyle chosen, as not answered (`_deenNotAsked` in
[ward_profile.dart](../../lib/models/ward_profile.dart)), and asks again. A profile that is already live keeps the old
line until the member's next change is approved.

**Gone from the page:** *Marital timeline* repeated the marriage readiness of step 1, and *Relocation* was never saved
on the server.

**Code.** [islamic_practice_screen.dart](../../lib/screens/islamic_practice_screen.dart), route
`/profile/practice`. The stored answers do not change when a label is reworded, so old profiles keep
working.

## Verification and the Verified badge

**What it is.** A member uploads documents and our team checks them.

| Document | Needed? | For the badge? |
|---|---|---|
| Government ID (`name-proof`) | Needed to go live, while `requireIdProof` is on | Yes |
| Education proof (`education-proof`) | Not needed to go live | Yes |
| Employment proof (`employment-proof`) | Optional | No (it has its own small tag) |
| Live photo (`live-photo`) | Needed to send a profile, while `requireLivePhoto` is on | No (it is never on a profile) |

**The Verified badge** appears when the ID **and** the education proof are both approved.

**Rules**
- One or two files per document, image or PDF, under 10 MB. The server reads the first bytes of the
  file to check its real type.
- Documents are never shown to members. Only staff see them, through a link that works for 5
  minutes, and every look is written in the audit log.
- An approved document cannot be replaced.
- **Earlier uploads stay.** When a member sends a new file, the one before it is kept with its status and reason, up to
  five of them (`previous` on the document). Staff see them under the new one. An **admin** can approve an earlier one
  instead (*Approve this one*), or accept a file that was turned down without waiting for a new one (*Approve anyway*, on
  the member's page). A reviewer can only look.
- A decision names the file that was looked at. If the member sent another one meanwhile, the server refuses it and asks
  to look again.
- The badge stays when an edit is approved.
- The badge means "we looked at the documents". It is not a background check, and the app says so.

### Live photo

**What it is.** A photo of the member, taken in the app at that moment, so our team can compare it with the ID and the
profile photos. The card is under the photos (step 5 and Edit Biodata) and on the Verification page.

**Before the camera opens,** a sheet says three things: the photo is not shown on the profile, it is only for
verification (KYC), and the photo, date, time and location are recorded. The camera button works only when both are on:

| Must be on | If it is off |
|---|---|
| Location, and MyQalb allowed to see it | A button turns it on, asks, or opens the phone's settings |
| Automatic date and time | A button opens the phone's date settings |

**Needed for a new profile.** In step 5 the big button says *Take a live photo* until it is sent, and the server refuses a
profile without it. One that our team turned down must be taken again. This also counts for a profile that is sent again
after it was turned down. Members who are already live can edit without it. For a profile made by family, the sheet says
the photo must be of the person the profile is for.

Then the member sees the photo with its date, time and place, and can retake or send it. There is no gallery button.

**Rules**
- One photo, JPEG, PNG or WebP. The server refuses it without a place, or when it was taken more than 30 minutes ago by
  the server's own clock.
- What is kept (`capture` on the document): time, latitude, longitude, accuracy, place name, and `mocked` when the phone
  says another app made the place up. Each earlier photo keeps its own.
- The consent is stored in `accounts/{uid}/consents/live_photo`.
- Staff see the time, a map link and *Place may be faked* next to the photo. Members never see any of it. It is in the
  member's own data export.
- The place is rough, about 1 to 3 km, because the app only asks for rough location.
- It cannot prove that the camera was not pointed at another photo. A person still has to look.
- Other documents do not ask for any of this.

**Code.** [live_capture.dart](../../lib/services/live_capture.dart), [live_photo.dart](../../lib/widgets/live_photo.dart),
`MainActivity.kt` (is the clock automatic), `parseLiveCapture` in [rules.ts](../../functions/src/rules.ts).

**What the page shows.** A progress ring (it counts the two documents the badge needs), a card per document
with its status and an Upload or View button, and the tips for a good photo.

**Code.** [verification_screen.dart](../../lib/screens/verification_screen.dart),
`submitDocument` in [profiles.ts](../../functions/src/profiles.ts), `reviewDocument` in
[review.ts](../../functions/src/review.ts).

## Going live

**What happens on submit**
1. The server makes a frozen copy of the profile in `submissions/{uid}`. Later edits to the draft do
   not change it.
2. It saves what the member agreed to, with the policy version and the time.
3. If nothing is wrong, the profile goes live at once, and our team gets a "New profile to check"
   notification. A tap opens that profile in the app (build 19).

**It does not go live at once when**
- any field has a phone number, a link or a social handle, or the long texts have money talk, or there is no name
  (`holdReasons`)
- our team took it down before: rejected it, or asked for changes
- the profile was made by family and the person has not agreed yet
- the admin setting **Review before profiles go live** is on

**Banned people.** If the phone number or email was banned, the profile is refused.

**Code.** `submitProfile` in [profiles.ts](../../functions/src/profiles.ts), `goLiveBeforeReview`
and `holdForReview` in [review.ts](../../functions/src/review.ts).

## Review by the team

A reviewer opens Profile reviews on the admin website, or the profile on the [Team page](13-for-our-team.md) of the app, and chooses:

| Decision | Result |
|---|---|
| Approve | Live, and marked as checked |
| Ask for changes | Hidden. The member sees the message, and which photos to replace |
| Reject | Hidden. The member sees the reason |

**Rules**
- A reviewer always decides on the exact version they saw. If the member sent a new one meanwhile,
  the decision is refused.
- Nobody can review their own profile, except the owner, and then the log says so.
- Rejecting an **edit** never touches the live profile.

The member sees the state on [review_status_screen.dart](../../lib/screens/review_status_screen.dart).

## The pledge

The first time after approval, the member sees their live card and taps *Start with Bismillah* to
promise good intentions. It is shown once per phone.

**Code.** [approved_screen.dart](../../lib/screens/approved_screen.dart).

## Editing a live profile

Edits are sent with `submitEdits` and wait for a reviewer. **The old version stays live until then.**
The page checks the needed fields first and says what is missing. Photo changes are saved at once, but
other members still see only reviewed photos.

**Code.** [edit_profile_screen.dart](../../lib/screens/edit_profile_screen.dart).

## Profile strength

A bar on the Me tab from 0 to 100%, with one tip for the next step. It only advises; nothing else in
the app uses it.

| Done | Points |
|---|---|
| Basic details | 15 |
| First photo | 20 |
| ID uploaded | 15 |
| Education proof uploaded | 15 |
| About me (30 letters or more) | 15 |
| Three photos | 10 |
| Deen and values | 5 |
| Sect | 5 |

**Code.** [profile_strength.dart](../../lib/services/profile_strength.dart).

## Personality quiz

**What it is.** Eight quick questions. The quiz belongs to the chat: it is offered at the top of a chat, so
only after both people have accepted a proposal. It is not on the Me tab. The result is one of four types,
shown in chat, and on the profile of someone you are matched with, so two people can see how they fit.

| Type | In short |
|---|---|
| Warm Organiser | Sociable and steady |
| Lively Spirit | Sociable and spontaneous |
| Calm Planner | Thoughtful and steady |
| Gentle Dreamer | Thoughtful and free-spirited |

**How it works**
- Each question has four answers. Four questions measure energy (outgoing or reflective), four measure
  planning (planner or free-spirited). Each answer scores 2, 1, -1 or -2.
- The server scores the answers (`savePersonality`), never the phone. The answers stay private on the
  account; only the type and the two scores go on the profile card.
- Taking it again replaces the result. 20 tries a day.
- **Fit** is worked out on the phone from the two results, from 50% to 99%. A shared way of planning
  life counts for more than a shared energy. It is a fun guide to start a conversation, not a verdict,
  and nothing else (who is shown, the order of profiles) uses it.

**Where it shows**
- On the full profile, at the top of About, **only once you are matched**: their type, a short description
  and, if the viewer took the quiz too, the fit as a ring with two short notes. If not, a link to take the quiz.
- In chat: see [Chat](04-proposals-and-chat.md#chat).

**Code.** [personality_quiz_screen.dart](../../lib/screens/personality_quiz_screen.dart),
[personality.dart](../../lib/models/personality.dart),
[personality_fit.dart](../../lib/widgets/personality_fit.dart), `savePersonality` in
[profiles.ts](../../functions/src/profiles.ts), `scorePersonality` in [rules.ts](../../functions/src/rules.ts).

## University badge

A round seal on the photo shows where the member studied. If the app has a logo file, it shows the
logo. If not, it shows a crest with the short form, such as "IIT D".

The team can add or hide universities from the admin website without a new app. A new logo still
needs a new build. See [UNIVERSITY_LOGOS.md](../UNIVERSITY_LOGOS.md).

**Code.** [university_badge.dart](../../lib/widgets/university_badge.dart).

## Biodata PDF

**What it is.** A beautiful page a member can send to families on WhatsApp, made from their own profile.

| Part | What is on it |
|---|---|
| Top, dark teal with a star pattern | The Bismillah in gold, the name, the work and the city |
| Two columns | Personal, Religion, Education and work, Family, Lifestyle |
| Below | About, Interests, and the phone number in a gold box |
| Bottom of every page | The logo and the link of the app |

- It never has a photo. The app asks before adding the phone number.
- An empty answer is left out, and a group with no answers too. A hidden caste is not printed.
- It is one page. A full profile moves a little closer together to fit. Only a long *About* or very long answers make a second page.
- The PDF cannot print Hindi or Arabic letters, so a Hindi app makes an English biodata. An answer typed in Hindi is left
  out. With a name typed in Hindi, the top says *Biodata* in place of the name.
- The Bismillah is a drawing, [bismillah.svg](../../assets/brand/bismillah.svg), so it needs no Arabic font. **To take it off,**
  delete the part with `art.bismillah` in the code.

**To add an answer:** put it in `rows`, and its name in `groups`. A test fails when one of the two is forgotten.

**Code.** [biodata_pdf.dart](../../lib/services/biodata_pdf.dart).

## Pausing a profile

A switch in Settings takes the profile out of every list and keeps everything. Turning it off brings
the profile back. A suspended member cannot use it.

**Code.** `setAccountPaused` in [account.ts](../../functions/src/account.ts).
