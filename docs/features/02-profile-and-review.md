# 2. Profile and review

How a member makes a profile, how it goes live, and how our team checks it.

```mermaid
flowchart TD
  A[Member fills the 6 steps] --> B[Submit]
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

## The six profile steps

| Step | What it asks |
|---|---|
| 1. Basic information | Who the profile is for, name, gender, date of birth, marital status, marriage readiness, home city, language, phone number (optional) |
| 2. Personal and family | Height, about you, caste (optional), sect (optional), who you are looking for, family details |
| 3. Education and profession | University, degree, graduation year, profession, income range, company |
| 4. Add your photos | At least one photo. The first is the main photo |
| 5. Verification | Documents (see below) |
| 6. Review and submit | Check everything, invite code, and two promises to tick |

**Rules**
- It saves by itself after every change, and when the app goes to the background. Leaving never
  loses anything.
- Back goes to the previous step. On step 1 it saves and leaves.
- For the city, the member can tap *use my current location*. The phone finds the town once, and only the
  town is saved, never the exact place.
- The server checks everything again on submit (`draftProblems` in
  [rules.ts](../../functions/src/rules.ts)): age 18 to 100, a photo, the needed fields, both
  promises, and that every field is the right kind and not too long.
- Only graduates and degree students can join, while `graduatesOnly` is on.
- A member can submit at most 10 times a day.

**Code.** [onboarding_screen.dart](../../lib/screens/onboarding/onboarding_screen.dart) and
[onboarding_shell.dart](../../lib/widgets/onboarding_shell.dart). The choices in each picker are in
[option_lists.dart](../../lib/data/option_lists.dart); towns are in
[india_places.dart](../../lib/data/india_places.dart).

## Photos

- Up to 6. JPEG, PNG or WebP, under 10 MB each.
- The grid lets a member add, remove, reorder and choose the main photo.
- The upload card shows one line per photo and plays a small sound when all are done. A phone on
  silent stays silent.
- The member's own files are in `photos/{uid}/`. Only they can read them. When a profile goes live,
  the server copies the photos to `published/{uid}/`, and members get links that work for 60 minutes.
- **Photo privacy:** everyone, or only people you have matched with.

**Code.** [photo_manager.dart](../../lib/widgets/photo_manager.dart),
[upload_progress.dart](../../lib/widgets/upload_progress.dart), `publishPhotos` in
[review.ts](../../functions/src/review.ts).

## Deen & Practice

**What it is.** An optional page about prayer, Quran and lifestyle, with cards, choices and a save
button that stays on the screen.

It has five cards: **Salah** (how often you pray), **Quran** (how comfortable you are reciting),
**Halal lifestyle** (choose all that fit), **Marital timeline** (when you hope for nikah) and
**Relocation** (would you move). Prayer and practices also help the match score.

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

**The Verified badge** appears when the ID **and** the education proof are both approved.

**Rules**
- One or two files per document, image or PDF, under 10 MB. The server reads the first bytes of the
  file to check its real type.
- Documents are never shown to members. Only staff see them, through a link that works for 5
  minutes, and every look is written in the audit log.
- An approved document cannot be replaced.
- The badge stays when an edit is approved.
- The badge means "we looked at the documents". It is not a background check, and the app says so.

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
3. If nothing is wrong, the profile goes live at once, and the staff get a "New profile to check"
   notification.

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

A reviewer opens Profile reviews on the admin website and chooses:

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

## University badge

A round seal on the photo shows where the member studied. If the app has a logo file, it shows the
logo. If not, it shows a crest with the short form, such as "IIT D".

The team can add or hide universities from the admin website without a new app. A new logo still
needs a new build. See [UNIVERSITY_LOGOS.md](../UNIVERSITY_LOGOS.md).

**Code.** [university_badge.dart](../../lib/widgets/university_badge.dart).

## Biodata PDF

**What it is.** A one-page PDF a member can send to families on WhatsApp.

- It never has a photo. The app asks before adding the phone number.
- The PDF cannot print Hindi or Arabic letters, so a Hindi app makes an English biodata.

**Code.** [biodata_pdf.dart](../../lib/services/biodata_pdf.dart).

## Pausing a profile

A switch in Settings takes the profile out of every list and keeps everything. Turning it off brings
the profile back. A suspended member cannot use it.

**Code.** `setAccountPaused` in [account.ts](../../functions/src/account.ts).
