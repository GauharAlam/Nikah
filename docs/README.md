# Documents

Everything about MyQalb, in simple English. **Start here.**

## I want to understand…

| I want to understand… | Read |
|---|---|
| What the app can do | [FEATURES.md](FEATURES.md). Every feature, with a link to the details |
| How one feature works | [features/](features/), one file for each area |
| Where the code of something is | [CODE_MAP.md](CODE_MAP.md) |
| How the admin website works | [ADMIN_GUIDE.md](ADMIN_GUIDE.md) |
| How the websites work | [WEBSITES.md](WEBSITES.md) |
| The colours, fonts and logo | [DESIGN.md](DESIGN.md) |
| Android, iPhone, macOS and others | [PLATFORMS.md](PLATFORMS.md) |
| What every admin setting does | [SETTINGS.md](SETTINGS.md) |
| What is not finished | [OPEN_ITEMS.md](OPEN_ITEMS.md) |
| What changed, and when | [CHANGELOG.md](../CHANGELOG.md) |

## For building and releasing

| Document | What is in it |
|---|---|
| [SETUP.md](SETUP.md) | Getting the project to run for the first time |
| [TESTING.md](TESTING.md) | Every test, and how to run it |
| [DEPLOYMENT.md](DEPLOYMENT.md) | Putting it live, payments, releases, backups |

## Deep technical details

| Document | What is in it |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | How the parts fit together, and how the order on Today is made |
| [SERVER_FUNCTIONS.md](SERVER_FUNCTIONS.md) | Every server function, and who may call it |
| [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) | Every collection in the database |
| [FIREBASE_SECURITY.md](FIREBASE_SECURITY.md) | Who can read what, and what is deleted |
| [FAMILY_ACCESS_MODEL.md](FAMILY_ACCESS_MODEL.md) | Exactly what family can see |
| [SAFETY_ESCALATION.md](SAFETY_ESCALATION.md) | What to do with a serious report |
| [UNIVERSITY_LOGOS.md](UNIVERSITY_LOGOS.md), [UNIVERSITY_LOGO_SOURCES.md](UNIVERSITY_LOGO_SOURCES.md) | Adding a logo, and where each came from |

[history/](history/) has old documents: first audits, plans and daily notes. They do not match the code any more. Read them
only to know why something was decided.

## Rules for these documents

1. **Simple English.** Short sentences. Explain a hard word the first time.
2. **Update the document in the same change as the code.** A wrong document is worse than none.
3. **Write what is true now.** Plans go in OPEN_ITEMS, old things go in history.
4. Run `python3 tool/check_docs.py` before a commit. It finds missing features and broken links.
