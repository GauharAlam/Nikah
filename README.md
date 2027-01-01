# MyQalb

A private matrimony app for educated Muslims, made with Flutter and Firebase.

People make a profile, our team checks it, and the app shows them others who fit. Both must say yes before they can talk.
Family can help, and the app walks with them step by step towards nikah.

**Where it is today:** Android, for invited testers. It is **not on Google Play yet.** The server and three websites are
live. iPhone is not planned for now. What is left to do: [docs/OPEN_ITEMS.md](docs/OPEN_ITEMS.md).

## The parts

| Part | Folder | Address |
|---|---|---|
| Phone app | [lib/](lib/) | Android |
| Server | [functions/](functions/), [firebase/](firebase/) | Firebase project `nikah-prod`, in Mumbai |
| Admin website, for our team | [admin/](admin/) | https://nikah-prod-admin.web.app |
| Landing website, for everyone | [landing/](landing/) | https://nikah-landing.web.app |
| Shared links and the APK | [public/](public/) | https://nikah-prod.web.app |

## Run it

```sh
flutter pub get
flutter run                                  # demo with fake data, no setup needed
flutter run --dart-define=BACKEND=emulator   # the real app with a local Firebase
```

In the demo, the sign-in code is `123456`. First-time setup is in [docs/SETUP.md](docs/SETUP.md).

## Documents

**Start with [docs/README.md](docs/README.md).** It lists every document. The ones you need most:

| I want to know… | Read |
|---|---|
| What the app can do, and how each feature works | [docs/FEATURES.md](docs/FEATURES.md) |
| Where to change something | [docs/CODE_MAP.md](docs/CODE_MAP.md) |
| How the admin website works | [docs/ADMIN_GUIDE.md](docs/ADMIN_GUIDE.md) |
| How to put it live | [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) |
| How to test | [docs/TESTING.md](docs/TESTING.md) |
| What is not finished | [docs/OPEN_ITEMS.md](docs/OPEN_ITEMS.md) |
| What changed in each build | [CHANGELOG.md](CHANGELOG.md) |

## Five rules of this project

1. **The server decides.** The phone only asks. Limits, credits, Premium and who can see whom are never decided on the phone.
2. **Nothing goes live by itself.** Websites and the server change only when someone runs `firebase deploy`.
3. **Never commit a secret.** `google-services.json`, `key.properties` and `.env` files stay on your computer. Git ignores
   them.
4. **Only true words.** The app and websites never promise something the app does not do.
5. **The document changes with the code.** Run `python3 tool/check_docs.py` before a commit.
