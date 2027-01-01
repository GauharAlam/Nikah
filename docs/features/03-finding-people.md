# 3. Finding people

How a member sees others: the Today tab, search, filters, and how the app chooses who to show.

---

## Today

**What it is.** One profile fills the screen. Swipe up for the next one, down to go back. Pull down on
the first card to refresh.

**What is on the card**
- A large photo, with the university seal, Live, Verified, New and other small tags. A gold **Premium**
  tag shows a Premium member, and **Photo masked** shows the photo is blurred until a match.
- First name and age, work, education, city, and "Hoping to marry …".
- A ring with the fit percent.
- Four buttons: **Save**, **Not for me**, **Send proposal** (the heart), and **View profile**.

If the member taps the heart without opening the profile first, a sheet asks if they want to look at
the whole profile before.

At the top are the greeting, Premium (for free members), search, filters and, at the top right, the
**notification bell** with the unread count. This bell is the one way into notifications.

**Code.** [discovery_screen.dart](../../lib/screens/discovery_screen.dart),
[discovery_controller.dart](../../lib/features/discovery/discovery_controller.dart).

## Who is shown, and in what order

The server decides this in `fetchIntroductions`
([discovery.ts](../../functions/src/discovery.ts)). The app never chooses.

**Step 1: who can appear**
- Live profiles of the other gender, newest approval first, 60 at a time (up to 3 rounds per call).
- Removed: blocked people (either way), proposals either way, matches, "Not for me" profiles, and
  people not active for `staleDays` (45).
- A **withdrawn** proposal does not remove anyone. Both people see each other again, until one of
  them taps **Not for me**. Waiting, accepted, declined and expired proposals still remove them.

**Step 2: partner preferences.** While there are few members, `relaxedMatching` is **on**, and preferences mostly
change the order instead of hiding people:

| | On (now) | Off |
|---|---|---|
| Sect, marital status | Others are shown after those who fit | Both people must fit |
| Age | Up to 5 years outside the range, on both sides (`RELAXED_AGE_YEARS`) | Both must fit; up to 2 years outside the member's own range at the end |
| *Only this caste*, *Only show these states* | Always as asked, both ways | Same |

- So a new member with no filter and no preferences sees everyone of the other gender, except people whose age range
  they are far from, or who insist on another caste or state.
- When the member is not who the **other** person asked for, that profile comes lower (`NOT_THEIR_PREFERENCE`).
  The app never says so, because preferences are private.
- Filters the member sets on the Filters page are always strict.
- The profile of the day and the Sunday digest still need both to fit.
- Turn it off in the admin website → Settings → *Show people outside preferences too*, once there are many members.

**Code.** `deckStanding` in [rules.ts](../../functions/src/rules.ts).

**Step 3: the fit score** (`matchScore`), out of 100 points of things you have in common:

| Part | Points |
|---|---|
| Deen (sect, prayer, practices) | 25 |
| Stage of life (readiness, marital status, children, age gap) | 20 |
| Place (same town, state or country) | 20 |
| Education and work | 15 |
| Family | 10 |
| Language | 5 |
| The caste this member asked for | 5 |

The card shows a number from 40 to 98, and it is the **lower** of the two directions, because both
people must say yes. Looks, income and skin are never used.

**Step 4: small changes to the order**
- A little up for a new or recently active profile, and for a complete and checked one.
- A little down for someone with many proposals waiting, so a few people are not flooded.
- Down for someone who lets proposals expire without answering. Saying no costs nothing.
- Never three people in a row from the same town, when someone else is close behind.

**Step 5: outside the member's preferences.** When nobody who fits is left, the app shows the others that step 2
allows, marked "A little outside your preferences". Like anyone new, each uses one free view.

More detail: the Discovery part of [ARCHITECTURE.md](../ARCHITECTURE.md).

## The free view limit

A free member can open `freeProfileLimit` profiles (15) in each `freeProfileWindow`
(total for the account, by default). Seeing a profile for the first time uses one. A profile already
seen is free. A profile with a proposal either way, or a match, is always free. Premium has no limit.

When the free views end, a card offers the plans.

## The full profile

**What it is.** One page with sections and tabs at the top: About, Education & career, Religion &
deen, Marriage plans, Family, Interests, Trust & safety. Empty sections are left out.

- **Family, full name and employer** are shown only after a match. Before that, only the first name.
- A gold **Premium** mark next to the name shows a Premium member. Everyone sees it. The end date is never shown.
- **School of thought** is under Religion & deen.
- On a full profile, the thin lines at the bottom of the photo show how many photos there are: one line for each photo.
  The line of the open photo is bright. With only one photo there is no line.
- A masked profile shows blurred photos and a note that they become clear after a match.
- **Your next step** at the top shows what to do now: accept, chat, or plan a meeting.
- **Send proposal** stays in a bar at the bottom.
- The ⋮ menu has share with family, share link, report and block.
- "What we checked" says exactly what the team checked, and what nobody checks.

**Code.** [match_detail_screen.dart](../../lib/screens/match_detail_screen.dart),
`getProfiles` and `redactCard`. The photo viewer is
[photo_viewer_screen.dart](../../lib/screens/photo_viewer_screen.dart).

## Partner preferences

**What it is.** Who the member wants: age, marital status, sect, caste, and "only this caste", and the states a partner
may come from.

- **States.** Up to 10, such as Delhi and Bihar, from the states and union territories of India. A person counts if
  their permanent *or* current address is in one of them. People from the chosen states come first on Today and for
  the profile of the day (`PREFERRED_STATE_BONUS` in [rules.ts](../../functions/src/rules.ts), more than being new and
  active together). Others are still shown, unless *Only show these states* is on. The order is within each batch the
  server reads, like the rest of the ranking.

- Private. Other members never see them.
- They work both ways (see step 2 above).
- They take effect at once, with no review.
- They can be set on the "Your future partner" page during sign-up (step 3), from the Me tab, or from the filters page.

**Code.** [partner_preferences_screen.dart](../../lib/screens/partner_preferences_screen.dart),
[partner_prefs.dart](../../lib/models/partner_prefs.dart), `updatePartnerPrefs` in
[safety.ts](../../functions/src/safety.ts). A test keeps the app and server lists the same.

## Filters

Filters narrow the list for one search. **Free:** age, marital status, caste, sect, smoking, university.
**Premium:** education, profession and location (the country). The server drops Premium filters for a
free member, so the app cannot be tricked.

**Smoking.** *Non-smokers only* shows people who answered *Never*. People who did not answer are left out.

**The count at the bottom** ("3 profiles match") comes from the server (`countIntroductions`), by the same
rules as Today: it leaves out people you already sent or got a proposal from, matches, blocks, people you
hid, inactive profiles and people whose own preferences do not include you. Near-fits are counted apart
("1 profile matches · 2 nearly fit"). It is asked again 0.4 seconds after the filters stop changing, shows
*Counting…* meanwhile, spends no profile views, and looks through the newest 600 profiles at most. If it
fails, no number is shown rather than a wrong one. Before, the phone counted every profile it had ever
loaded, so the number could be bigger than what Today showed.

**Applying them.**
- Apply with changed filters reloads Today once. Apply with nothing changed just closes the page.
- If Today was still loading when new filters were applied, that late page is thrown away, so the
  deck never shows results for the old filters.
- The filters page redraws only when what it shows changes, not on every update elsewhere in the app.

**Profiles that are no longer there.** When the server does not return a profile (deleted, paused,
blocked or held), the app remembers that for 10 minutes and does not ask again meanwhile. Before, it
asked again on every redraw, which made screens redraw without end.

**Code.** [filters_screen.dart](../../lib/screens/filters_screen.dart),
[filters.dart](../../lib/models/filters.dart), `matchesFilters` in
[rules.ts](../../functions/src/rules.ts).

## Search

Search by university, profession or city, on top of the filters, with two lists: **Suggestions** and
**Nearby**.

**Code.** [search_screen.dart](../../lib/screens/search_screen.dart).

## Nearby

**What it is.** People from the same home city.

- Off until the member turns it on, and it shows only people who also turned it on.
- It uses the home city from the profile. **Never GPS.**
- The admin setting `featureNearby` can turn it off for everyone.

## Saving a profile

A private list, up to 200 profiles. Only the member sees it. Someone who is blocked, hidden or deleted
drops out by itself.

**Code.** [saved_profiles_screen.dart](../../lib/screens/saved_profiles_screen.dart),
`setBookmark`.

## Not for me

Hides a profile for `hideDays` (7), and uses one of `decisionsPerDay` (10). It sends nothing to the
other person.

**Code.** `hideProfile` in [discovery.ts](../../functions/src/discovery.ts).

## Profile of the day

Every evening at 7 PM India time, the server picks the best fit a member has not seen yet. The fit
must be 60 or more, or nothing is sent.

- It is free to open and stays at the top of Today for 24 hours, with a small tag.
- Only members active in the last 30 days get one.
- The admin setting `featureProfileOfDay` turns it off.

**Code.** `sendProfileOfDay` in [suggestions.ts](../../functions/src/suggestions.ts).

## Live and last active

**Live** (a bright dot) means the person used the app in the last 5 minutes. The app checks in when it
opens and every 2 minutes after. Otherwise the card says "Active today" or "Active 3d ago".

A member can turn this off with **Show when I am online** in Settings.

**Code.** `touchActive` in [safety.ts](../../functions/src/safety.ts), `isLive` in
[rules.ts](../../functions/src/rules.ts), the timer in
[home_shell.dart](../../lib/screens/home_shell.dart).

## Who visited you

**What it is.** A list of people who opened the member's full profile. It is inside the Journey tab,
under Activity.

| | Free | Premium |
|---|---|---|
| How many visits | Yes | Yes |
| When | Yes | Yes |
| Who | Blurred | Name and profile |

**Rules**
- One person counts once every 6 hours.
- A notification comes at most every 12 hours.
- With **Browse privately** on, your visits are not shown to anyone, and you do not see your own
  visitors.

**Code.** `recordVisit` and `listVisitors` in [discovery.ts](../../functions/src/discovery.ts),
[visitors_controller.dart](../../lib/features/visitors/visitors_controller.dart).

## How to use MyQalb (help sheet)

A small sheet that explains the three choices on a profile (hide, send proposal, ask for a number
once a proposal is accepted) with the member's own limits. It opens from *Contact Details* on the Me tab.

When a profile goes live it opens once in a short form, *What you can do*: only the limits. The buttons are explained by
the first tips, right after it.

From build 18 the numbers are: free proposals daily (`proposalsPerDay`, with a boost), profiles to view
(`freeProfileLimit`), and *Not for me* daily (`decisionsPerDay`). The profiles line says *Fresh profiles daily* only
while `freeProfileWindow` is `day`; with `month` it says each month, and with `total` *Free profiles to view*. A Premium
member sees *Unlimited* for the first two.

**Code.** [how_to_use_sheet.dart](../../lib/widgets/how_to_use_sheet.dart).

## First tips

From build 19, a new member learns the app on the page itself. The page goes dark, one button stays lit, and a few words
say what it does. A tap anywhere goes to the next tip. No button is pressed by a tip.

| Page | When | Tips |
|---|---|---|
| Today | The first time a profile is on the page | *View profile*, *Send proposal*, *Not for me* |
| Proposals | When the first proposal is waiting | Tap the person to read the full profile before you answer |
| Journey | When the first match is there | The five steps, and that answers are private until both have answered |

**Rules**
- Tips start when a profile goes live. Members from before build 19 do not get them, and nor does someone who is still
  looking around without a profile.
- Each page shows its tips once. A page with nothing to point at keeps them for later.
- A tip waits while a sheet, a dialog or another page is on top.
- *Skip* turns off all tips, on every page.
- *How to use the app* on the Me tab shows them all again.
- Which pages still wait is kept on the phone only (`bk_tips`). A new phone does not show them again.

**Code.** [first_tips.dart](../../lib/widgets/first_tips.dart); `startTips`, `tipSeen` and `skipTips` in
[app_store.dart](../../lib/providers/app_store.dart).
