# 7. Family

Family is part of a nikah, so a member can bring them in without giving up their privacy. There are two
features here:

- **Family Circle**: family members look at profiles the member chose and say what they think.
- **A profile made by family**: a parent or relative makes the profile for someone.

The full table of who can see what is in [FAMILY_ACCESS_MODEL.md](../FAMILY_ACCESS_MODEL.md).

---

## Family Circle

```mermaid
flowchart LR
  A[Member writes a name, relation, phone and permissions] --> B[App makes a code]
  B --> C[Member sends the code, for example on WhatsApp]
  C --> D[Family member signs in with that phone number]
  D --> E[Enters the code]
  E --> F[They see only what the member allowed]
```

**What a family member can be allowed to do**

| Permission | What it opens | At the start |
|---|---|---|
| See shared profiles | Profiles the member shared, with a button for their opinion | On |
| See my profile | First name, education, work, city, and if it is live | Off |
| See proposals received | Who sent a proposal, with education, work and city | Off |
| Answer proposals | Accept or decline for the member | Off |

**What nobody in the family can ever see:** chats, documents, phone numbers, emails and photos.

**Rules**
- The code works for 7 days, once, and only for the phone number the member typed. A forwarded code does
  not work for anyone else.
- A wrong code and a wrong number get the same answer, so a code cannot be guessed.
- The member can resend up to 3 times, and make up to 10 invitations a day.
- A person can try 5 codes an hour.
- The member can change permissions or remove someone at any time. It works at once.
- A family member can also leave.
- *Access history* shows everything that happened.

**Sharing a profile.** On a full profile, tap the family icon. The family sees a short summary: first name,
age, education, university, work, city and marital status. **No photo and no number.** A member can turn
this off for their own profile with *Allow sharing with families* in Settings.

**Opinions.** Good, Let's discuss, or No. Only the member sees them.

**A family member without their own profile** sees only the family page after sign-in.

**Code**

| Part | File |
|---|---|
| Both screens (member and family) | [family_circle_screen.dart](../../lib/screens/family_circle_screen.dart) |
| App state | [family_controller.dart](../../lib/features/family/family_controller.dart) |
| Server | [family.ts](../../functions/src/family.ts) |
| Permissions, relations, days | `FAMILY_…` in [rules.ts](../../functions/src/rules.ts) |

The server checks the permission on **every** call. Hiding a button in the app is never the protection.

## A profile made by family

**The rule: nobody is put on Nikah without saying yes.**

1. In the first step of the form, the family member chooses who the profile is for, and gives that person's
   phone number.
2. On submit, the profile does not go live. The app makes a code.
3. The person signs in **on their own phone, with that number**, and enters the code.
4. They tap *I agree* or *I do not agree*. If they agree, the profile goes on as normal. If not, it goes
   back and is not shown.
5. They can take their agreement back at any time. The profile comes down at once. The family cannot stop
   this.

**Code.** `issueSubjectCode`, `confirmSubject` and `withdrawSubject` in `family.ts`. The buttons are on the
same family screen.

## Only in the demo build

The **Wali Hub**, the guardian sign-up and the SMS portal are design screens without a server. They show only
in the demo build (`AppConfig.guardianFeatures`), never in a real one.

Files: [wali_hub_screen.dart](../../lib/screens/wali_hub_screen.dart),
[wali_onboarding_screen.dart](../../lib/screens/wali_onboarding_screen.dart),
[wali_sms_portal_screen.dart](../../lib/screens/wali_sms_portal_screen.dart).
