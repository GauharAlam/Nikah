# Server functions

Every function on our server (Firebase Cloud Functions), what it does, and who may call it. The code is in
[functions/src/](../functions/src/), one file for each feature.

**Why a server at all?** The phone can be changed by a bad person. So the phone only asks, and the server decides:
limits, credits, Premium, who can see whom, and every staff action.

## Who may call

| Word | Meaning | In code |
|---|---|---|
| **Signed in** | Anyone who signed in, even without a profile | `uidOf` |
| **Member** | Has an approved, live profile | `approvedUid`, or `activeUid` where other members are shown or reached |
| **Scholar** | Added by the owner, and switched on | `scholarOf` |
| **Reviewer** | Our team. Admins and the owner can do it too | `reviewerUid` |
| **Admin** | Our team, with more power. The owner too | `adminUid` |
| **Owner** | Email is in `ADMIN_EMAILS` | `ownerUid` |
| **Automatic** | Runs by itself, by time or by an event | |

---

## Profile · `profiles.ts`, `review.ts`

| Function | Who | What it does |
|---|---|---|
| `submitProfile` | Signed in | Checks the form, freezes a copy, and puts it live or in the queue. After being taken down, always in the queue. A school of thought from the list is required |
| `submitEdits` | Member | Sends changes of a live profile for review. Also needs a school of thought, so older members add one on their next edit |
| `submitDocument` | Signed in | Saves an ID or other proof for review, and keeps the upload before it. A live photo needs its time and place. 20 a day |
| `listReviewQueue` | Reviewer | Profiles and edits that wait |
| `reviewProfile` | Reviewer | Approve, ask for changes, or reject |
| `getDocumentUrl` | Reviewer | Opens a document, or an earlier upload of it, for 5 minutes, and logs it |
| `reviewDocument` | Reviewer | Approve, ask for a new one, or reject. An admin can also approve an earlier upload, or one that was turned down |
| `savePersonality` | Member | Scores the 8 quiz answers and saves the result. The answers stay private; only the result goes on the profile card. 20 a day |

## Finding people · `discovery.ts`

| Function | Who | What it does |
|---|---|---|
| `previewIntroductions` | Signed in | Up to 15 profiles without photos, for someone looking around. Nobody, when they are too young to marry |
| `fetchIntroductions` | Member | The list on Today and in Search |
| `countIntroductions` | Member | For the Filters page: how many people Today would show, and how many nearly fit. Same rules as Today (`deckFit`), no views spent, 300 an hour |
| `getProfiles` | Member | Full cards for given profiles. Counts free views |
| `setBookmark` | Member | Save a profile, or remove it |
| `hideProfile` | Member | "Not for me" |
| `recordVisit` | Member | Notes that a profile was opened |
| `listVisitors` | Member | Who visited. Names only for Premium |

## Proposals, contacts and meetings · `proposals.ts`, `contacts.ts`, `meetings.ts`, `journey.ts`

| Function | Who | What it does |
|---|---|---|
| `sendProposal` | Member | Sends a proposal, with all limits |
| `respondProposal` | Member | Accept or decline |
| `withdrawProposal` | Member | Takes back a proposal |
| `requestContact` | Member | Asks for contact details, only with an open chat after an accepted proposal. Costs 1 credit |
| `respondContact` | Member | Accept or decline. A decline gives the credit back |
| `proposeMeeting` | Member | Suggests a time |
| `respondMeeting` | Member | Accept, decline, cancel, or suggest another time |
| `saveJourney` | Member | Saves their istikhara or decision privately. Tells both only when both said yes |
| `onAnswersWritten` | Automatic, when the Important Questions are answered | Marks on the match who has answered, never the answers |

## Messages and notifications · `messaging.ts`, `suggestions.ts`, `jobs.ts`

| Function | Who | What it does |
|---|---|---|
| `registerDevice` | Signed in | Saves the phone's push token. Keeps the 10 newest |
| `onMessageCreated` | Automatic, on a new message | Counts unread, sends the push, watches for too many messages |
| `onNotificationCreated` | Automatic, on a new notification | Sends the push |
| `sendProfileOfDay` | Automatic, 7 PM daily | The best person they have not seen |
| `everyMorning` | Automatic, 11 AM daily | Everything of the day in one job (`jobs.ts`): ends old proposals; ends old contact requests and gives credits back; closes quiet chats and matches that waited too long; reminds about proposals that close in 2 days; "Finish your profile"; and on Sunday, new members who fit |

## Family · `family.ts`

| Function | Who | What it does |
|---|---|---|
| `createFamilyInvite` | Member | Makes a code for one phone number |
| `resendFamilyInvite`, `cancelFamilyInvite` | Signed in, own invites | New code, or cancel |
| `joinFamily`, `rejectFamilyInvite` | Signed in, with that number | Use the code, or say no |
| `updateGuardianPermissions` | Signed in, own circle | Changes what someone can do |
| `removeGuardian` | The member, or that family member | Removes, or leaves |
| `shareWithFamily` | Member | Shares a short summary of a profile |
| `giveFamilyOpinion` | Family, with permission | Good, discuss, or no |
| `familyOverview` | Family | What they are allowed to see, and nothing else |
| `familyRespondProposal` | Family, with permission | Answers a proposal for the member |
| `familyChats` | Family, with `read_chats` | The member's open chats: first name and last message |
| `familyMessages` | Family, with `read_chats` | 50 messages of one open chat, or the 50 before a time |
| `familySendMessage` | Family, with `read_chats` | Writes in the member's chat with their name and relationship. 100 a day, no numbers or links |
| `chatFamily` | Someone in the chat | Which family members on either side can read it |
| `confirmSubject` | Signed in, with that number | The person says yes or no to a profile made for them |
| `withdrawSubject` | That person | Takes the profile down |

## Community · `qa.ts`

| Function | Who | What it does |
|---|---|---|
| `qaAsk`, `qaMine` | Member | Ask, and see own questions |
| `qaList`, `qaGet` | Member | Read answers |
| `qaHelpful`, `qaReport` | Member | Mark as helpful, or report |
| `qaExperts`, `qaExpert` | Member | The scholars, legal experts and relationship advisors, and the page of one. Advisors, and their answers in `qaList`, come only when the app sends `advisor: true` (build 18) |
| `expertJoin` | Signed in, email or number proved | Takes up the invitations for this email or number, if there are any: to answer questions, to our team, and as an agent. Says whether this person is an expert or an agent, their role on the team, and if an agent added them (`addedBy`). The app calls it after sign-in |
| `scholarQueue`, `scholarClaim`, `scholarAnswer` | Any expert | See, take and answer questions. The queue also has their own page and answers |
| `adminQaQueue`, `adminQaDecide` | Reviewer | See new questions, let through or decline |
| `adminQaCheck` | Admin | Publish an answer or send it back |
| `adminQaRemove`, `adminQaSeed` | Admin | Take one down, or add a common question |
| `adminScholarDelete` | Owner | Deletes an expert who is switched off: page, email and details. Published answers stay with their name, and a question they had taken goes back to the others |
| `adminScholars`, `adminScholarSave` | Owner | The list of scholars, legal experts and relationship advisors, and those invited. An email nobody has proved yet gets an invitation |

## Agents · `agents.ts`

| Function | Who | What it does |
|---|---|---|
| `agentHome` | Agent | Their points, and everyone they added with the step each is at |
| `agentAdd`, `agentRemove` | Agent | Adds someone with a few details. Takes out someone who has not said yes |
| `agentPerson` | Agent | How many proposals and matches someone has, if they allow it |
| `answerAgentOffer` | The person who was added | Yes or no to the agent. Needs a sign-in with the number the agent wrote |
| `setAgentShare` | That person | What the agent sees: `counts`, `status` or `none` |
| `adminAgents`, `adminAgentPeople` | Admin | Every agent and invitation, and whom one agent brought |
| `adminAgentSave` | Admin | Adds, changes or switches off an agent by mobile number. A number that is new to us gets an invitation |
| `adminAgentDelete` | Admin | Deletes an agent who is switched off. The people they brought stay |

The job of the morning also deletes what agents wrote about people who never answered, and gives the points.

## Chat with our team · `support.ts`

| Function | Who | What it does |
|---|---|---|
| `supportSend` | Signed in | Writes to the team. 50 a day |
| `adminSupportList` | Admin | Who wrote, the longest wait first |
| `adminSupportThread` | Admin | Reads one conversation. Goes in the audit log |
| `adminSupportReply` | Admin | Answers as *MyQalb team*, and notifies the member |
| `adminSupportDone` | Admin | Takes one off the waiting list without an answer |

## The Team page in the app · `team.ts`

| Function | Who | What it does |
|---|---|---|
| `teamInbox` | Reviewer | Everything that waits: reports, profiles, documents, questions, who is hidden, and for admins the chats. Never who reported or who asked |
| `teamProfile` | Reviewer | One member as the team checks them: what they sent, photos for 15 minutes, documents, and what to look at twice. No email or number |

The decisions are the functions of the admin website: `reviewProfile`, `reviewDocument`, `resolveReport`, `adminHoldProfile`,
`releaseHold`, `adminQaDecide`, `adminSupportReply` and `adminSupportDone`.

## Premium and invites · `purchases.ts`, `stores.ts`, `invites.ts`

| Function | Who | What it does |
|---|---|---|
| `validatePurchase` | Signed in | Asks Google if the payment is real, then gives what was bought |
| `walletHistory` | Signed in | Credit balances (this month and bought), the member's monthly allowance (bigger while Premium), and every credit bought, used or given back |
| `refreshPurchase` | Reviewer | Reads a purchase again, for support |
| `onPlayNotification` | Automatic, from Google | Renewals and refunds |
| `onAppStoreNotification` | Automatic, from Apple | For later. Apple payments are off, so it answers *not found* |
| `getInviteCode` | Member | The invite code and how it is going |

## Safety and privacy · `safety.ts`

| Function | Who | What it does |
|---|---|---|
| `updatePrivacy` | Member | The privacy switches. Turning on "Mask my profile" makes the blurred photo copies at once |
| `updatePartnerPrefs` | Member | Who they hope to meet |
| `touchActive` | Member | "I am using the app now" |
| `unmatch` | Member | Ends a conversation |
| `blockProfile`, `unblockProfile`, `listBlocks` | Signed in | Blocking |
| `reportProfile` | Member | Reports someone |
| `listReports` | Reviewer | Open reports, without who reported |
| `resolveReport` | Reviewer | Dismiss or uphold |
| `releaseHold` | Reviewer | Shows a hidden profile again, unless it was rejected or paused |

## Account · `account.ts`

| Function | Who | What it does |
|---|---|---|
| `findMyAccount` | Signed in | Looks for an older account of the same person |
| `leaveEmptyAccount` | Signed in | Removes the new empty one |
| `startLoginEmail` | Signed in | Before an email is added to an account: makes an empty account with it, so a link can prove it |
| `setLoginPassword` | Signed in | Sets the password, and adds the email once its link was opened |
| `setAccountPaused` | Member | Pause or return |
| `exportMyData` | Signed in | A copy of their own data |
| `requestAccountDeletion` | Signed in, in the last 10 minutes | Starts the deletion |
| `retryDeletions` | Automatic, hourly | Continues deletions that stopped, and moves old legal holds off the account. Cleans the photos published before 29 December 2026, 40 at a time, until all are done |
| `resumeDeletion` | Reviewer | Continues one now |

## Admin website · `admin.ts`

| Function | Who | What it does |
|---|---|---|
| `adminSession` | Signed in, in any way | Says which role this person has. Gives an owner, or someone invited to the team or as an expert, their role once their email is proved |
| `adminStats`, `adminFunnel` | Reviewer | Dashboard numbers |
| `adminListMembers`, `adminSearchMembers` | Reviewer | Members |
| `adminGetMember`, `adminMemberHistory` | Reviewer | One member, without messages |
| `adminPhotoUrls`, `adminRemovePhoto` | Reviewer | See photos, remove one |
| `adminClearField` | Reviewer | Clears one text |
| `adminCloseChat` | Reviewer | Closes a chat without reading it |
| `adminHoldProfile` | Reviewer | Hides a profile for a look |
| `adminListDocuments`, `adminRiskList` | Reviewer | Documents that wait, and the fraud list |
| `adminTestMembers` | Reviewer | The test profiles |
| `adminGetUniversities` | Reviewer | Added and hidden universities |
| `adminSetSuspended` | Admin | Suspend or lift |
| `adminDeleteMember` | Admin | Deletes an account |
| `adminGrant` | Admin | Gives credits or Premium |
| `adminBulk` | Admin | One action for up to 100 members |
| `adminListBans`, `adminUnban` | Admin | Bans |
| `adminListPurchases` | Admin | Payments |
| `adminListTeam`, `adminSetRole` | Admin | The team and the open invitations. A role for an email nobody has proved waits as an invitation |
| `adminGetConfig`, `adminUpdateLimits` | Admin | Settings |
| `adminUpdateProducts`, `adminUpdateUniversities` | Admin | Products and universities |
| `adminAgentForm`, `adminSaveAgentForm` | Admin | The links of the Google Form for agents and of its answers. The answers stay at Google |
| `adminAnnounce`, `adminAnnouncements` | Admin | Announcements |
| `adminAuditLog` | Admin | Who did what |

## Legal records · `legal.ts`

All of these are for the owner only, and each is written in the audit log when it changes or opens something.

| Function | What it does |
|---|---|
| `adminLegalChats` | The chats a member had. Names only, no messages |
| `adminLegalRecordChat` | Copies one chat for a case |
| `adminLegalRecords`, `adminLegalRecord` | The list, and opening one |
| `adminLegalRecordDelete` | Deletes the copy when the case is over |
| `adminLegalHold` | Keeps a copy if an account is deleted |

## Speed · `warm.ts`

| Function | Who | What it does |
|---|---|---|
| `keepWarm` | **Off since 20 December 2026**, to save money | Woke 25 busy functions every 5 minutes, so the app opened fast. To turn it on: put its line back in `functions/src/index.ts` and deploy `keepWarm` |

---

## Files without functions

| File | What is in it |
|---|---|
| [rules.ts](../functions/src/rules.ts) | **All decisions**: limits, scores, who may do what, texts of the push. No database, so it is easy to test |
| [shared.ts](../functions/src/shared.ts) | Helpers everyone uses: roles, limits, `notify`, `tellTeam`, `audit`, credits, opening a match |
| [agents.ts](../functions/src/agents.ts) | Everything about agents: the invitation by number, the people they add, the yes or no, and the points |
| [staff.ts](../functions/src/staff.ts) | Gives a role on our team, and takes up an invitation to it once the email is proved |
| [cards.ts](../functions/src/cards.ts) | Makes the profile card another member may see. Says `premium: true` for a Premium member, never the end date |
| [photos.ts](../functions/src/photos.ts) | Makes the picture members see: clean, without the place it was taken, and not too big. And the small, soft, blurred copy for a masked profile, next to it in storage |
| [jobs.ts](../functions/src/jobs.ts) | What runs every morning, and in which order. Add a new daily task here: more than three jobs cost money |
| [chats.ts](../functions/src/chats.ts) | The daily cleaning of chats |
| [expiry.ts](../functions/src/expiry.ts) | Ends old proposals |
| [stores.ts](../functions/src/stores.ts) | Talks to Google Play and Apple |
| [index.ts](../functions/src/index.ts) | The list of what is deployed |

## Scripts

Run by hand from your computer, rarely:

| Script | What it does |
|---|---|
| `functions/scripts/init-config.ts` | Writes the first settings into a new project |
| `functions/scripts/grant-reviewer.ts` | Makes someone a reviewer without the admin website |

## To add a function

1. Put the decision in `rules.ts`, with a test in `rules.test.ts`.
2. Write the function in the file of its feature. Start with the right "who may call" check.
3. Export it from `index.ts`, if the file is new.
4. Add a test in `functions/test/`.
5. Add it to this page.
6. Deploy: `npx --prefix functions firebase deploy --only functions:theName`.

Facts to know: Node 22, region `asia-south1` (Mumbai), at most 20 copies of a function at once, and at most 300 calls in 10
minutes from one account to one function.
