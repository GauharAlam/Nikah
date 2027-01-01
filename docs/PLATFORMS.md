# Platforms

Where MyQalb runs today, and what is in each platform folder.

| Platform | State | Folder |
|---|---|---|
| **Android** | **The only release target.** Works, tested, shared with testers | [android/](../android/) |
| iPhone (iOS) | Code is there, **never built or tested**. Not planned for now | [ios/](../ios/) |
| macOS | Only the empty Flutter template. Not supported | [macos/](../macos/) |
| Windows | Only the empty Flutter template. Not supported | [windows/](../windows/) |
| Linux | Only the empty Flutter template. Not supported | [linux/](../linux/) |
| Web app | Only the empty Flutter template. Not supported | [web/](../web/) |

The websites (landing, public, admin) are separate. They are not the Flutter web app. See
[WEBSITES.md](WEBSITES.md).

**Why only Android first?** Most of our members in India use Android, and one platform done well is better than
two done halfway.

---

## Android

| | |
|---|---|
| App ID | `com.gauharalam.nikah`. **It can never change after the first Play Store release** |
| Name on the phone | MyQalb |
| Version | In `pubspec.yaml`, for example `1.0.0+12`. The number after `+` is the build |
| Java | 17 |

**Important files**

| File | What it is |
|---|---|
| `android/app/google-services.json` | Connects the app to Firebase. Git ignores it. Without it the app shows "missing configuration" |
| `android/key.properties` | Where the release key is. Git ignores it. **Not made yet** |
| `android/app/build.gradle.kts` | The build settings |
| `android/app/src/main/AndroidManifest.xml` | Permissions, and the `/p/` link that opens the app |
| `MainActivity.kt` | Blocks screenshots when the app asks for it. Says if the date and time are automatic, for the live photo |

**Permissions, and why**

| Permission | Why |
|---|---|
| Internet | Everything |
| Rough location | If the member taps *Use current location* for their city, or takes a live photo |
| Notifications | Push |
| Fingerprint or face | Only for the app lock |

**Signing.** Until there is a release key, builds use the computer's debug key. **Keep a copy of that key.** Without
it, people who installed the app cannot update it. The backup is in `~/Documents/Nikah-signing-key-backup`.

### To build it

```sh
flutter run                                         # demo data on your phone
flutter run --dart-define=BACKEND=emulator          # with a local Firebase
flutter build apk --release --dart-define=BACKEND=firebase ...   # for testers
tool/build_release.sh                               # for the Play Store
```

The full commands with all links are in [DEPLOYMENT.md](DEPLOYMENT.md).

### To release a new test build

1. Raise the build in `pubspec.yaml` **and** `AppConfig.build` in `lib/config/app_config.dart`. They must be the
   same; a test checks.
2. Add what changed to [CHANGELOG.md](../CHANGELOG.md).
3. Run `flutter analyze` and `flutter test`.
4. Build the APK and send it to testers.
5. If the server changed, deploy the functions, rules and indexes **before** the app.

## iPhone (iOS)

The texts for the camera, photos, location and Face ID are written. The screenshot protection is written too, but it
has never run.

**What is missing to start iOS:**

1. A Mac with full Xcode and CocoaPods.
2. An Apple developer account (paid each year).
3. `GoogleService-Info.plist` from Firebase.
4. A push key from Apple.
5. Apple payments: three secrets, and `APPLE_BILLING=true`. The server code for checking Apple purchases is
   already there, and off.
6. Testing every page on a real iPhone.

The steps are in [DEPLOYMENT.md](DEPLOYMENT.md), in the part "iOS".

## macOS, Windows, Linux and web

Flutter makes these folders by itself when a project starts. Nobody has worked on them. They have no Firebase setup,
so a real build would not work. Only the name, text and colours in `web/` are ours.

You can delete these four folders if you are sure you will never need them. `flutter create .` makes them again.

## Build choices

These are passed with `--dart-define=NAME=value`:

| Name | What it does | If you leave it out |
|---|---|---|
| `BACKEND` | `demo`, `emulator` or `firebase` | Debug builds use demo, release builds always use Firebase |
| `EMULATOR_HOST` | Where the local Firebase is | `10.0.2.2`, right for an Android emulator |
| `APP_LINK` | Where "get the app" goes | A fake example link |
| `SHARE_SITE` | The website for shared profiles | `https://nikah-prod.web.app` |
| `SUPPORT_EMAIL` | The help email | `myqalbapp@gmail.com` |
| `TERMS_URL`, `PRIVACY_URL` | The legal pages | A fake example link |
| `BLOCK_SCREENSHOTS` | `true` blocks screenshots | Screenshots allowed |

`tool/build_release.sh` refuses to build while any link is a fake example.
