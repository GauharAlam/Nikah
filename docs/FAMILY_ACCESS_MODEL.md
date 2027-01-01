# Family Access Model

Family participation is optional. The owner of a profile decides who joins and what they can
do, and can remove anyone at any time. The simple version is in [07-family.md](features/07-family.md).

## People

| Term | Meaning |
|---|---|
| Owner | The Firebase account that holds the profile. In self-managed mode, the person. In family-managed mode, the relative running the account (the operator). |
| Subject | The adult a family-managed profile is about. Has their own account and phone. |
| Guardian | A family member invited into a circle. Holds only the permissions granted. |

## Permissions

Only permissions with a real, server-enforced feature exist. Each is checked on every call.

| Permission | Allows | Enforced by |
|---|---|---|
| `view_shortlist` | See summaries the owner shared, and give an opinion | Firestore rule on `shortlist`, `giveFamilyOpinion` |
| `view_profile` | See a short summary of the owner's published profile | `familyOverview` |
| `view_proposals` | See pending proposals, as summaries | `familyOverview` |
| `manage_proposals` | Accept or decline a proposal for the owner. The owner is notified and the action is recorded | `familyRespondProposal` |
| `read_chats` | Read the owner's open chats and write in them. Never on by default. Both people in each chat are told when it starts or ends, see a notice naming who can read, and every message shows the writer's name and relationship. Text only, no numbers or links. The app asks about it once in every new chat | `familyChats`, `familyMessages`, `familySendMessage` |

Nothing else can be granted: not editing the profile, sending proposals, seeing matches or family
details, or getting notifications. No feature enforces those yet, and a permission that does nothing
would mislead the owner.

## What a guardian can never do

No permission grants any of these, and each has a test: read verification documents, see
contact details, act as the owner on any other callable, change their own permissions, or keep
access after removal. Messages only with `read_chats`, only in the owner's open chats, and only
through the server: Firestore rules give guardians no path to `matches`, `accounts`,
`contactShares` or `drafts`, and nobody can write a message that claims to be from a guardian
or the system.

**Why both people are told.** The other person agreed to talk to the owner, not to their family.
So a guardian is never in a chat silently: a line in the chat, a notification, a notice at the top,
and a name on every message. Either person can end the chat at any time.

## Invitation lifecycle

```mermaid
stateDiagram-v2
  [*] --> pending: owner creates, with relationship, phone and permissions
  pending --> accepted: invited number signs in and enters the code
  pending --> rejected: invited person declines
  pending --> cancelled: owner cancels
  pending --> pending: owner resends, up to three times, which voids the old code
  accepted --> [*]: membership created
```

- The invitation is bound to one phone number. Sign-in proves that number by SMS.
- Codes and phone numbers are stored only as SHA-256 hashes.
- A code works once and expires after seven days. A wrong phone gets the same answer as a
  wrong code, so codes cannot be probed.
- Joining is limited to five attempts an hour per account.
- Someone who signed in with Google confirms their number on the family page before the code can work.
- The app has no SMS provider, so the owner shares the code through their phone's share sheet.

## Family-managed profiles

```mermaid
sequenceDiagram
  participant O as Operator
  participant S as Server
  participant P as Subject (own phone)
  participant R as Reviewer
  O->>S: submitProfile, with the subject's phone
  S-->>O: code to pass on
  O->>P: shares the code
  P->>S: confirmSubject, signed in with that number
  S->>S: records consent from the subject
  R->>S: approve, refused until confirmed
  P->>S: withdrawSubject at any time
  S->>S: profile taken down, approval removed
```

A profile the subject refuses returns to the operator. The operator's tick box alone never
publishes a profile. Withdrawal does not need the operator.

## Revocation

Removal deletes the membership document. Firestore rules and callables read that document on
each request, so access ends at once. Shortlist summaries the guardian already saw on screen
cannot be recalled.

## History and retention

`family/{owner}/history` is append-only and readable only by the owner. It holds action names
and ids, never phone numbers. It is deleted with the account.

## Legal note

This model follows the brief's product rules. It has not been reviewed by a lawyer, and
guardianship rules differ between countries. See [OPEN_ITEMS.md](OPEN_ITEMS.md).
