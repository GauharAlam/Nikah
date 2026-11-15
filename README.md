# Nikah

A privacy-first matrimony app for educated Muslims, built with Flutter and Firebase.

**Status:** Android first. The backend is live on the Firebase project `nikah-prod` (Mumbai), and
a test build runs on a real phone through Firebase App Distribution. Not yet done: Play Store
release, real Play billing, and the legal review of the policies. It is for invited testers only
until then. iOS is not planned for now. See
[docs/IMPLEMENTATION_PROGRESS.md](docs/IMPLEMENTATION_PROGRESS.md).

## What it does

- Phone sign-in, six-step onboarding, and human review of every profile.
- Discovery as a vertical, reel-style feed, ranked by how well two people match.
- Private partner preferences (age, marital status, sect, caste), applied both ways: two people
  only see each other if each fits what the other asked for.
- Search, proposals, matches only on mutual acceptance, and chat.
- Contact sharing only on an accepted request.
- Family access with per-person permissions the owner can revoke.
- Reports, blocks, moderation tools, data export and full account deletion.
- Subscriptions and credits, verified on the server.
- A separate admin website for reviewers and admins: reviews with scam warnings, documents,
  reports, fraud and risk, member files, suspension, team roles, settings and an audit log.

## Run it

```sh
flutter pub get
flutter run                                  # Local demo, debug builds only
flutter run --dart-define=BACKEND=emulator   # The real app on local Firebase emulators
```

Release builds always use Firebase. The admin website has its own instructions in
[admin/README.md](admin/README.md).

## Documents

| Document | Contents |
|---|---|
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | How the system fits together |
| [DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Collections, owners and retention |
| [FIREBASE_SECURITY.md](docs/FIREBASE_SECURITY.md) | Data classes, rules and the retention table |
| [FAMILY_ACCESS_MODEL.md](docs/FAMILY_ACCESS_MODEL.md) | Family permissions and consent |
| [SAFETY_ESCALATION.md](docs/SAFETY_ESCALATION.md) | Handling reports |
| [TESTING.md](docs/TESTING.md) | Every test suite and how to run it |
| [SETUP.md](docs/SETUP.md), [DEPLOYMENT.md](docs/DEPLOYMENT.md) | Firebase setup and release |
| [IMPLEMENTATION_PROGRESS.md](docs/IMPLEMENTATION_PROGRESS.md) | What was done and verified |
| [admin/README.md](admin/README.md) | The admin website: roles, running, deploying |

`docs/history` holds older documents that no longer match the code. `stitch/` holds the original
design references.
