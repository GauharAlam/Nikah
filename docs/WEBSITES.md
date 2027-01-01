# Websites

We have **three** websites. All are on Firebase Hosting, and each has its own folder.

| Website | Address | Folder | For |
|---|---|---|---|
| **Landing** | https://myqalbapp.com | [landing/](../landing/) | Everyone. Explains the app, and has the legal pages |
| **Public** | https://nikah-prod.web.app | [public/](../public/) | Links shared from the app, and the APK download |
| **Admin** | https://nikah-prod-admin.web.app | [admin/](../admin/) | Our team only. See [ADMIN_GUIDE.md](ADMIN_GUIDE.md) |

Which folder goes to which address is in `firebase.json` and `.firebaserc`.

---

## Landing website

**What it is.** Plain HTML, CSS and a little JavaScript. No framework. It loads fast and is easy to change.

| Page | Address | Content |
|---|---|---|
| Home | `/` | What MyQalb is. The logo is written by hand, and the app rises below it. See below |
| Inside the app | `/app` | Four screens shown while you scroll |
| How it works | `/how-it-works` | The steps from joining to nikah |
| Family | `/family` | How family can help |
| Safety | `/safety` | How we protect people |
| FAQ | `/faq` | Questions and answers |
| Privacy Policy | `/privacy` | **Draft.** A lawyer must check it |
| Terms | `/terms` | **Draft.** A lawyer must check it |
| Delete account | `/delete-account` | **Really deletes an account.** Google Play requires this page |

**The home page, from top to bottom**

| Part | What it does |
|---|---|
| The opening | The word قلب is written and a gold stroke closes it into a heart. A phone rises below it with the real *Today* screen. The heart and the cross work |
| The biodata | It is copied from phone to phone as you scroll, then every copy goes back into the app. Then who MyQalb is for |
| The story | Sara meets Yusuf, in six real screens. On a computer the phone stays and the screens change as you scroll. On a phone each step has its own picture |
| Both yes | The visitor plays both sides. One yes changes nothing for the other. Each yes is half of a heart. Two close it, and it turns into the logo |
| Slow on purpose | Five free proposals a day, four conversations, and no paid places |
| Family, what others see, safety, scholars, questions | One short part each, with a link to its page |

**The pictures are the real app.** Nobody in them is a member. When a screen changes in the app, make them again:

```sh
python3 tool/landing/make_screens.py    # writes landing/img/app/*.webp
```

It draws the app's own screens with example people, so the website never shows a screen that does not exist. Look at the
pictures before you publish.

**How it is built**
1. `src/layout.html` has the header, the "Download the app" part and the footer, written once.
2. Each page in `src/pages/` has only its own content. Its first line is its title and description.
3. `node landing/build.mjs` puts them together into `landing/dist/`.

**To change a text:** edit the file in `landing/src/pages/`, then build. To change the header or footer,
edit `layout.html` once and every page gets it.

**To see it on your computer**

```sh
node landing/build.mjs
npx --prefix functions firebase emulators:start --only hosting:landing --project nikah-prod
```

Open http://127.0.0.1:5002. To check all pages on desktop and phone by machine: `node landing/check.cjs`.

**Not on the website yet:** the live photo, the pages for experts, and the wali rule in a new chat. They are live since build 19, so they
can be added. The wali rule only when its setting is on.

**To publish:** `npx --prefix functions firebase deploy --only hosting:landing`. It builds again by itself, and refuses if a fake
email address is still there.

**What the pages may say:** only what the app really does. No member counts, no reviews, no "number one", and
no claim that it is on Google Play before it is. Everyone shown is an example and the page says so. When a limit or a rule
changes in the app (such as five proposals or four conversations), change it on the home page too.

More: [landing/README.md](../landing/README.md).

## Public website

**What it is.** Small pages that the app's links open.

| Page | Address | What it does |
|---|---|---|
| `p.html` | `/p/<id>` | A shared profile. It shows **nothing** about the person, only *Open in MyQalb* and a download button |
| `ref.html` | `/ref/<code>` | An invite. Shows the code and how to get the app |
| `index.html` | `/` | A short home page |
| `privacy.html`, `terms.html`, `delete-account.html` | `/privacy` and so on | Old copies. The landing website has the real ones |
| `download/nikah.apk` | `/download/nikah.apk` | The test app. Git ignores this file, because it is big |
| `.well-known/assetlinks.json` | | Lets a link open the app directly. **Not filled in yet** |

**Known problems**, all in [OPEN_ITEMS.md](OPEN_ITEMS.md): the legal pages exist twice, and the home page says every profile is checked *before* anyone can see it, which is not how
it works now.

**To publish:** `npx --prefix functions firebase deploy --only hosting:public`. To share a new APK, copy it to
`public/download/nikah.apk` first. **Look that the file is there before every publish.** Git does not
keep it, so from a fresh copy of the project the download would disappear.

## Admin website

React and TypeScript, built with Vite.

```sh
cd admin && npm install
npm run dev:emulators   # with a local Firebase, safe to try anything
npm run dev             # with the real data, be careful
npm test
npm run build
```

**To publish:** `npx --prefix functions firebase deploy --only hosting:admin`. It builds by itself first.

What each page does is in [ADMIN_GUIDE.md](ADMIN_GUIDE.md). How to set it up is in
[admin/README.md](../admin/README.md).

## The same look everywhere

All three have the same fonts and logo. The logo files are made by one script, never by hand. See [DESIGN.md](DESIGN.md).

The landing and public websites are teal and gold like the app, since 29 December 2026. The admin website has its own quiet colours,
with the logo of the app.
