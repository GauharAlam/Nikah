# Safety Escalation

For reviewers handling reports. Language in every message to a member stays neutral, and a
member is never told who reported them.

## Levels

| Level | Examples | First response | Action |
|---|---|---|---|
| Urgent | Threat of violence, a minor on the platform, sexual exploitation | At once, however it arrives | Hold the profile, uphold the report, escalate to the owner of the service. Follow local law on reporting to the police |
| High | Asking for money, investment scams, impersonation, already married | Same working day | Hold if the evidence is credible, ask for documents |
| Normal | Inappropriate photos or messages, harassment, fake profile | Within your published target | Decide from the report and the profile |
| Low | Disagreement, unclear report | Next review session | Dismiss, or ask for details |

The response times above are a starting point. Do not publish a promise until there is staff to
keep it.

## Steps

1. Open **Reports** in the admin website (`admin/`), or the report on the **Team page** of the app. A notification comes for
   each new one, and it cannot be turned off. The
   reporter's identity is not shown, so judge the content. A report's id is the target plus a random
   reference, so it never names the reporter either.
2. Read the reason, details and context. Three open reports hold a profile automatically.
3. Decide:
   - **Dismiss** if nothing breaks the rules.
   - **Uphold** if it does. Then reject the profile from the queue if the member should leave.
   - **Release hold** if a held profile did nothing wrong. This restores approval.
   - **Suspend** (admins) for clear fraud or abuse: the member cannot sign in and is hidden. It can be
     lifted. **Delete** is final and runs the same deletion as a member's own request.
   - The **Fraud & risk** page ranks members by reports, flags, blocks and holds. It points at
     someone to look at; it never decides.
4. Reviewers and admins do not read conversations, and cannot see who reported, so they cannot ask
   for screenshots. Judge from the report and the member file. If it is serious and not clear, hold
   the profile while you check. Only the owner can read a conversation, by making a
   **legal record**, and only for a legal case or a request from the police or a court: it needs
   a case reference and a reason, and making or opening it is in the audit log. A **legal hold**
   keeps a member's conversations as legal records if an account is deleted. Before this is used,
   the privacy policy must say that messages can be kept and read for legal reasons (see "Not
   legal advice").
5. Every decision writes to `auditLogs`.

## High message volume

A report with the reporter `system` and reason "High message volume" means a member passed
`suspiciousMessagesPerDay`. It is a prompt to look, not proof. Nothing happens to the member
until a reviewer decides.

## After a decision

Tell the member only what they need: "Our team reviewed your profile." Never say who reported,
how many did, or what they said.

## Records

Audit entries hold ids and action names only. Reports stay according to the retention table in
`FIREBASE_SECURITY.md`.

## Not legal advice

This procedure needs review by a lawyer in each country of operation (see [OPEN_ITEMS.md](OPEN_ITEMS.md)), especially
the duties around minors and the police.
