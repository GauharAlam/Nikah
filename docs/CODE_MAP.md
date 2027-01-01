# Code map

Where everything is, and which file to open when you want to change something.

---

## The big picture

```mermaid
flowchart LR
  App[Phone app - lib/] -->|asks| Server[Server - functions/]
  Admin[Admin website - admin/] -->|asks| Server
  Landing[Landing website - landing/] -->|only to delete an account| Server
  Server --> DB[(Database and files)]
  App -->|reads what the rules allow| DB
  Rules[firebase/ rules] -.protect.-> DB
```

## Folders in the project

| Folder | What is in it | Do you change it? |
|---|---|---|
| [lib/](../lib/) | The app (Flutter, Dart) | **Often** |
| [functions/](../functions/) | The server (TypeScript) | **Often** |
| [admin/](../admin/) | The admin website (React) | **Often** |
| [landing/](../landing/) | The landing website (HTML) | Sometimes |
| [public/](../public/) | Pages for shared links, and the APK download | Sometimes |
| [firebase/](../firebase/) | Security rules and database indexes | When data changes |
| [assets/](../assets/) | Logo, fonts, sound, university logos | Sometimes |
| [test/](../test/) | Tests of the app | With every change |
| [integration_test/](../integration_test/) | Tests on a real or virtual phone | Sometimes |
| [docs/](../docs/) | These documents | With every change |
| [tool/](../tool/) | Scripts: store build, logo, the Google Form for agents, screenshots, pictures for the website, document check | Rarely |
| [android/](../android/) | Android settings | Rarely |
| [ios/](../ios/), [macos/](../macos/), [windows/](../windows/), [linux/](../linux/), [web/](../web/) | Other platforms. Not used now, see [PLATFORMS.md](PLATFORMS.md) | No |
| [stitch/](../stitch/), [tools/](../tools/) | First design drafts, and a page to look at them | No |

Made by the computer, never edit: `build/`, `.dart_tool/`, `node_modules/`, `functions/lib/`, `functions/lib-test/`,
`admin/dist/`, `landing/dist/`.

**Files at the top**

| File | What it is |
|---|---|
| `pubspec.yaml` | App version and packages |
| `firebase.json`, `.firebaserc` | Which folder goes to which website, and the local test ports |
| `analysis_options.yaml` | Code style rules |
| `CHANGELOG.md` | What changed in each build |

---

## I want to change…

| I want to change… | Open |
|---|---|
| A limit, such as proposals a day | Admin website → Settings. No code |
| A word or a sentence in the app | Search the English text in `lib/`, change it there and in [app_strings.dart](../lib/l10n/app_strings.dart) |
| A Hindi or Hinglish translation | [app_strings.dart](../lib/l10n/app_strings.dart) |
| The words of a notification | `PUSH_TEXT` in [rules.ts](../functions/src/rules.ts), and `app_strings.dart` |
| A colour or a font | [app_theme.dart](../lib/theme/app_theme.dart), see [DESIGN.md](DESIGN.md) |
| The logo | [render_brand.py](../tool/brand/render_brand.py) |
| Who is shown first on Today | `matchScore`, `rankScore`, `deckRank` in [rules.ts](../functions/src/rules.ts) |
| Choices in a list (professions, sects…) | [option_lists.dart](../lib/data/option_lists.dart) |
| Towns and states | [india_places.dart](../lib/data/india_places.dart) |
| Universities | Admin website → Products and universities. For a logo: [UNIVERSITY_LOGOS.md](UNIVERSITY_LOGOS.md) |
| The twelve questions after a match | [nikah_journey.dart](../lib/models/nikah_journey.dart) |
| The scam warning words | [scam_detector.dart](../lib/services/scam_detector.dart) |
| The reply ideas | [reply_suggestions.dart](../lib/services/reply_suggestions.dart) |
| The sign-up form | [onboarding_screen.dart](../lib/screens/onboarding/onboarding_screen.dart), and `draftProblems` in `rules.ts` |
| Which page opens after sign-in | `guardRoute` in [app_router.dart](../lib/app_router.dart) |
| What another member can see | `redactCard` in `rules.ts`, and [cards.ts](../functions/src/cards.ts) |
| Who may read or write data directly | [firestore.rules](../firebase/firestore.rules), [storage.rules](../firebase/storage.rules) |
| What a paid product gives | Admin website → Products and universities |
| What is deleted with an account | `STEPS` in [account.ts](../functions/src/account.ts) |
| The questions of the form for agents | In Google Forms itself. It was first made by [agent_form.gs](../tool/agents/agent_form.gs) |
| A page of the admin website | [admin/src/pages/](../admin/src/pages/) |
| A page of the landing website | [landing/src/pages/](../landing/src/pages/) |
| The pictures of the app on the landing website | [make_screens.py](../tool/landing/make_screens.py), [app_screens.dart](../tool/landing/app_screens.dart) |
| The app version | `pubspec.yaml` **and** [app_config.dart](../lib/config/app_config.dart) |

---

## How one tap travels

Example: a member taps the heart.

1. **Screen** [discovery_screen.dart](../lib/screens/discovery_screen.dart) calls the store.
2. **Store** [remote_app_store.dart](../lib/providers/remote_app_store.dart) passes it to a controller.
3. **Controller** [connections_controller.dart](../lib/features/proposals/connections_controller.dart) shows it as sent
   at once, and calls the backend.
4. **Backend** [firebase_backend.dart](../lib/data/firebase_backend.dart) calls the server function `sendProposal`.
5. **Server** [proposals.ts](../functions/src/proposals.ts) checks every limit, saves it, and notifies the other person.
6. If the server says no, the controller puts the screen back and shows the reason.

A screen **never** talks to Firebase directly.

---

## The app: `lib/`

### Start

| File | What it does |
|---|---|
| [main.dart](../lib/main.dart) | Starts Firebase, the store and the app |
| [app_router.dart](../lib/app_router.dart) | Every page address, and who may open it |
| [config/app_config.dart](../lib/config/app_config.dart) | Which backend, links, build number |

### `lib/data/`: where data comes from

| File | What it does |
|---|---|
| [backend.dart](../lib/data/backend.dart) | The list of everything the app can ask the server. A contract, without Firebase |
| [firebase_backend.dart](../lib/data/firebase_backend.dart) | The real one, with Firebase |
| [option_lists.dart](../lib/data/option_lists.dart) | All choices in the pickers |
| [india_places.dart](../lib/data/india_places.dart) | States and towns of India |
| [logo_credits.dart](../lib/data/logo_credits.dart) | Who made each university logo |

### `lib/providers/`: what screens talk to

| File | What it does |
|---|---|
| [app_store.dart](../lib/providers/app_store.dart) | The list of everything a screen can read or do |
| [remote_app_store.dart](../lib/providers/remote_app_store.dart) | The real one |
| [demo_app_store.dart](../lib/providers/demo_app_store.dart) | Fake data for the demo. Never in a release build |

### `lib/features/`: the state of each feature

| File | What it holds |
|---|---|
| [core/feature_controller.dart](../lib/features/core/feature_controller.dart) | The base of all controllers |
| [session/session_controller.dart](../lib/features/session/session_controller.dart) | Who is signed in, limits, Premium |
| [profiles/profile_controller.dart](../lib/features/profiles/profile_controller.dart) | Own profile, photos, documents |
| [discovery/discovery_controller.dart](../lib/features/discovery/discovery_controller.dart) | The Today list, search, saved |
| [proposals/connections_controller.dart](../lib/features/proposals/connections_controller.dart) | Proposals and contact requests |
| [messaging/chat_controller.dart](../lib/features/messaging/chat_controller.dart) | Matches, chat and the journey |
| [family/family_controller.dart](../lib/features/family/family_controller.dart) | Family Circle |
| [expert/expert_controller.dart](../lib/features/expert/expert_controller.dart) | The questions and answers of a scholar, lawyer or advisor |
| [agent/agent_controller.dart](../lib/features/agent/agent_controller.dart) | The people an agent brings, and their points |
| [support/support_controller.dart](../lib/features/support/support_controller.dart) | The chat with our team |
| [team/team_controller.dart](../lib/features/team/team_controller.dart) | What waits for our team, for someone who works on it |
| [notifications/notifications_controller.dart](../lib/features/notifications/notifications_controller.dart) | Notifications |
| [visitors/visitors_controller.dart](../lib/features/visitors/visitors_controller.dart) | Who visited |
| [settings/settings_controller.dart](../lib/features/settings/settings_controller.dart) | Display choices kept on the phone, such as the Arabic lines |

### `lib/models/`: the shape of the data

`agent_desk` (the people an agent brings, and what the person lets them see) · `chat_message` · `expert_desk` (the questions of an expert, the checks on an answer, and the draft kept on the phone) · `filters` · `match_profile` (someone else's profile) · `meeting` · `nikah_journey` ·
`marriage_age` (the youngest a bride and a groom may be) · `notification_item` · `partner_prefs` · `phone_number` (reads a typed number as +91…) · `personality` (the quiz: questions, the four results, and the fit between two
people) · `profile_report` · `proposal` · `qa` (questions, answers and the three kinds of experts) · `support` (the chat with our team) · `team_work` (what waits for our team, and one member as the team checks them) · `verification_doc` · `wallet` (credit balances and
history) · `ward_profile` (the member's own profile) · `wali` (demo only)

### `lib/services/`: small helpers

| File | What it does |
|---|---|
| [app_lock.dart](../lib/services/app_lock.dart) | Fingerprint or face lock |
| [biodata_pdf.dart](../lib/services/biodata_pdf.dart) | The PDF |
| [chat_text.dart](../lib/services/chat_text.dart) | No numbers or links in a chat, a meeting note or an answer. A video call may have a Google Meet link |
| [live_capture.dart](../lib/services/live_capture.dart) | The live photo: camera, place and clock |
| [photo_store.dart](../lib/services/photo_store.dart) | Keeps members' photos on the phone for 14 days, so they are not downloaded again. Never an ID |
| [plan_options.dart](../lib/services/plan_options.dart) | Reads Premium plans from Google Play |
| [purchase_service.dart](../lib/services/purchase_service.dart) | Buying |
| [privacy_shield.dart](../lib/services/privacy_shield.dart) | Blocks screenshots |
| [profile_strength.dart](../lib/services/profile_strength.dart) | The strength bar |
| [reply_suggestions.dart](../lib/services/reply_suggestions.dart) | Reply ideas |
| [scam_detector.dart](../lib/services/scam_detector.dart) | Scam warning |
| [team_lock.dart](../lib/services/team_lock.dart) | The lock before the pages of our team |

### `lib/screens/`: every page

| Screen | Address in the app | Doc |
|---|---|---|
| `landing_front_screen` | `/landing` (`/splash`, the waiting screen, is in `app_router`) | [1](features/01-start-and-sign-in.md) |
| `welcome_screen` | Shown once, over the landing | [1](features/01-start-and-sign-in.md) |
| `phone_signin_screen` | `/signin`, `/profile/phone` | [1](features/01-start-and-sign-in.md) |
| `email_signin_screen` | `/signin/email`, `/signin/join` | [1](features/01-start-and-sign-in.md) |
| `login_details_screen` | `/login-details`, `/settings/login` | [1](features/01-start-and-sign-in.md) |
| `quick_start_screen` | `/quick-start` | [1](features/01-start-and-sign-in.md) |
| `registered_screen` | `/quick-start/done` | [1](features/01-start-and-sign-in.md) |
| `start_profile_screen` | `/start` | [1](features/01-start-and-sign-in.md) |
| `onboarding/onboarding_screen` | `/onboarding` | [2](features/02-profile-and-review.md) |
| `review_status_screen` | `/review/status` | [2](features/02-profile-and-review.md) |
| `approved_screen` | `/approved` | [2](features/02-profile-and-review.md) |
| `edit_profile_screen` | `/profile/edit` | [2](features/02-profile-and-review.md) |
| `verification_screen` | `/profile/verify` | [2](features/02-profile-and-review.md) |
| `islamic_practice_screen` | `/profile/practice` | [2](features/02-profile-and-review.md) |
| `home_shell` | The five tabs | [1](features/01-start-and-sign-in.md) |
| `discovery_screen` | `/home/discovery` | [3](features/03-finding-people.md) |
| `search_screen`, `filters_screen` | `/search`, `/filters` | [3](features/03-finding-people.md) |
| `match_detail_screen` | `/match/:id` | [3](features/03-finding-people.md) |
| `photo_viewer_screen` | `/photo/:id` | [3](features/03-finding-people.md) |
| `saved_profiles_screen` | `/saved` | [3](features/03-finding-people.md) |
| `partner_preferences_screen` | `/settings/partner` | [3](features/03-finding-people.md) |
| `proposals_screen` | `/home/proposals` | [4](features/04-proposals-and-chat.md) |
| `chat_tab_screen` | `/home/chat` | [4](features/04-proposals-and-chat.md) |
| `chat_screen`, `chat_screen_parts` | `/chat/:id` | [4](features/04-proposals-and-chat.md) |
| `contact_details_screen` | `/profile/contact` | [4](features/04-proposals-and-chat.md) |
| `matches_hub_screen` | `/home/matches` | [5](features/05-journey-and-meetings.md) |
| `activities_screen` | `/home/matches/activity` | [5](features/05-journey-and-meetings.md) |
| `journey_screen` | `/journey/:id` | [5](features/05-journey-and-meetings.md) |
| `journey_questions_screen` | `/journey/:id/questions` | [5](features/05-journey-and-meetings.md) |
| `schedule_meeting_screen` | `/schedule/:id` | [5](features/05-journey-and-meetings.md) |
| `community_screen` (the Community tab) | `/home/matches/qa` | [6](features/06-ask-a-scholar.md) |
| `qa_screens` | `/home/matches/qa/ask`, `/home/matches/qa/mine`, `/home/matches/qa/saved`, `/home/matches/qa/:id` | [6](features/06-ask-a-scholar.md) |
| `expert_screen` | `/home/matches/qa/expert/:id` | [6](features/06-ask-a-scholar.md) |
| `expert/expert_shell` | The three tabs of a scholar, lawyer or advisor | [6](features/06-ask-a-scholar.md) |
| `expert/expert_questions_screen`, `expert/expert_answers_screen`, `expert/expert_me_screen` | `/expert`, `/expert/answers`, `/expert/me` | [6](features/06-ask-a-scholar.md) |
| `expert/expert_question_screen` | `/expert/q/:id`. Read, take and answer one question | [6](features/06-ask-a-scholar.md) |
| `expert/expert_welcome_screen` | `/expert/welcome` | [6](features/06-ask-a-scholar.md) |
| `expert/desk_parts` | Pieces these pages share | [6](features/06-ask-a-scholar.md) |
| `support_screen` | `/support` | [12](features/12-chat-with-our-team.md) |
| `family_circle_screen` | `/family/circle`, `/family/view` | [7](features/07-family.md) |
| `family_chat_screen` | `/family/view/chat/:other`. A family member with chat access, in one chat | [7](features/07-family.md) |
| `premium_screen`, `plans_screen` | `/home/profile/membership`, `/plans` | [8](features/08-premium-and-credits.md) |
| `wallet_screen` | `/home/profile/wallet` | [8](features/08-premium-and-credits.md) |
| `invite_screen` | `/invite` | [8](features/08-premium-and-credits.md) |
| `personality_quiz_screen` | `/personality` | [2](features/02-profile-and-review.md) |
| `safety_center_screen` | `/safety` | [9](features/09-safety-and-privacy.md) |
| `notifications_screen` | `/notifications` | [10](features/10-notifications.md) |
| `profile_screen` | `/home/profile` | [11](features/11-settings-and-account.md) |
| `settings_screen`, `about_screen` | `/settings`, `/about` | [11](features/11-settings-and-account.md) |
| `account_screens` | `/settings/delete`, `/settings/blocked` | [11](features/11-settings-and-account.md) |
| `team/team_home_screen` | `/team`. Everything that waits for our team | [13](features/13-for-our-team.md) |
| `team/team_profile_screen`, `team/team_files_screen` | `/team/profile/:id`, `/team/files/:id`. One member, and their ID and live photo | [13](features/13-for-our-team.md) |
| `team/team_report_screen`, `team/team_chat_screen`, `team/team_question_screen` | `/team/report/:id`, `/team/chat/:id`, `/team/question/:id` | [13](features/13-for-our-team.md) |
| `team/team_settings_screen` | `/team/settings` | [13](features/13-for-our-team.md) |
| `team/team_parts` | The lock page, and pieces these pages share | [13](features/13-for-our-team.md) |
| `agent/agent_shell` | The two tabs of an agent | [14](features/14-agents.md) |
| `agent/agent_people_screen`, `agent/agent_me_screen` | `/agent`, `/agent/me` | [14](features/14-agents.md) |
| `agent/agent_add_screen` | `/agent/add`. Write a few details, then send the link | [14](features/14-agents.md) |
| `agent/agent_parts` | The WhatsApp messages, and pieces these pages share | [14](features/14-agents.md) |
| `added_by_screen` | `/added-by`. Yes or no to the agent who added this person | [14](features/14-agents.md) |
| `agent_share_screen` | `/settings/agent`. What the agent sees | [14](features/14-agents.md) |
| `wali_hub_screen`, `wali_onboarding_screen`, `wali_sms_portal_screen` | `/wali/hub`, `/wali/onboarding`, `/wali/portal`. Demo only | [7](features/07-family.md) |

Old addresses that only send you on: `/home/activities` → Activity, `/home/premium` → Membership, `/p/:id` → a shared
profile.

### `lib/widgets/`: parts used on many pages

Look and layout: `app_banners` · `app_brand` · `app_buttons` · `app_card` · `app_images` · `app_inputs` · `app_snacks` ·
`app_switch` · `empty_state` · `frames` (a person in a circle, an icon on a square) · `icon_facts` · `load_states` · `skyline` · `tab_bar_inset` · `tab_page` (a page inside a tab)

One job each: `address_fields` (permanent and current address, in step 2 and Edit Biodata) · `app_intro` (welcome animation) · `chat_composer` (the box to write in, in every chat) ·
`chat_limit_sheet` · `chat_ticks` (sent and seen) · `create_profile_gate` · `expert_parts` (experience and education on an expert's page) · `first_tips` (the first-time tips) · `glass_tab_bar` (the bar with the tabs) · `google_logo` · `how_to_use_sheet` ·
`family_chat_text` (words for family in a chat) · `interests_fields` (interests, smoking and fitness, in step 5 and
Edit Biodata) · `live_photo` (the notice, the checks and the card for the live photo) · `menu_rows` (the rows on Me and My page) · `onboarding_shell` (the three parts, the progress bar, the page between parts) · `profile_form` (cards, pills, slide-in and shake for the profile steps) · `own_avatar` (your round photo on Me and the Me tab) · `partner_prefs_fields` · `photo_manager` ·
`personality_fit` (how two quiz results fit, on a profile and in chat) · `picker_sheets` · `premium_badge` (the gold
Premium mark) · `qa_parts` (question cards, and the name of an expert) · `report_sheet` · `status_gate`
(update and maintenance) · `university_badge` · `upload_progress` · `upsell_sheet` · `wali_bubble` (a family
member's message, and the line about their access) · `wali_sheet` (who of the family is in your chats)

---

## The server: `functions/`

Every function is listed in [SERVER_FUNCTIONS.md](SERVER_FUNCTIONS.md).

| Folder | What is in it |
|---|---|
| `functions/src/` | One file for each feature. `rules.ts` has all decisions |
| `functions/test/` | Tests |
| `functions/scripts/` | Two scripts you run by hand |

## The admin website: `admin/`

| Place | What is in it |
|---|---|
| `admin/src/pages/` | One file for each page. See [ADMIN_GUIDE.md](ADMIN_GUIDE.md) |
| `admin/src/components/` | Buttons, tables, charts, dialogs, icons, the account menu |
| `admin/src/nav.ts` | The menu: every page, its icon, its colour and who sees it |
| `admin/src/session.tsx` | Signing in: Google, password, the emailed link |
| `admin/src/styles.css` | All colours and styles, light and dark. See [DESIGN.md](DESIGN.md) |
| `admin/src/api.ts` | All server calls, and the shape of the answers |
| `admin/src/*.ts` next to a `*.test.ts` | Small logic with tests: `bulk`, `checks`, `funnel`, `history`, `qa`, and in `site.test.ts`: the menu, roles, sign-in words, theme and chart sums |
| `admin/e2e/` | A test that opens the whole website in Chrome |

## The database

Every collection is in [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md). The rules are in `firebase/firestore.rules`.
