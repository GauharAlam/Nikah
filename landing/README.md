# MyQalb landing page

The marketing site for the app: nine pages in plain HTML, CSS and a little JavaScript, with no
framework. Six explain the app and three are legal pages. It is separate from `public/`, which serves
shared links and the APK. The simple overview of all our websites is in
[docs/WEBSITES.md](../docs/WEBSITES.md).

## Structure

| Path | What |
|---|---|
| `src/layout.html` | The shared head, header, **Download the app** section and footer, written once |
| `src/pages/*.html` | One file per page. The first line names it: `<!-- page: x \| title: y \| description: z -->` |
| `styles.css`, `script.js`, `fonts/`, `img/` | Shared by every page |
| `img/app/*.webp` | Real screens of the app, made by `tool/landing/make_screens.py`. Do not edit them by hand |
| `build.mjs` | Puts each page inside the layout and writes `dist/`. No dependencies |
| `dist/` | The built site. Git ignores it; the deploy rebuilds it |

Pages, and the address each has: Home `/`, Inside the app `/app`, How it works `/how-it-works`,
Family `/family`, Safety `/safety`, FAQ `/faq`. Legal pages: Privacy Policy `/privacy`, Terms `/terms`, and
Delete your account `/delete-account`.

**A refresh on a menu page** (Inside the app, How it works, Family, Safety, FAQ) opens the home page. A link or a typed address still
opens the page itself. The legal pages stay where they are on a refresh. It is the small script in the head of `src/layout.html`; a
new menu page is added to the list there.

The legal pages are copies of `public/privacy.html` and `public/terms.html`, updated for partner
preferences, the staff website and the Mumbai region, and published **as drafts**: each shows a
draft notice, and every gap still to fill is marked "To be confirmed" (the operator's legal name and
address, the grievance officer, retention periods, liability and governing law). A lawyer must
review them, and the notices and gaps must be gone, before the Play Store listing. Keep `public/`
and these pages in step until one of them is retired.

`/delete-account` really deletes accounts. It signs in by SMS or Google, then calls
`requestAccountDeletion`, the same function the app uses. Sign-in on it works only after
`nikah-landing.web.app` is added under Firebase Authentication → Settings → Authorized domains. To add a page, add a file in `src/pages` and a
link in the header and footer of `src/layout.html`.

## Brand

Teal and gold, the same as the app. Every colour in `styles.css` is a token, with the name it has in
`lib/theme/app_theme.dart` (`--brand` is `AppTheme.brand`, `--rose` is
`AppTheme.rose`, and so on). The hero uses `AppTheme.brandWash`. Text is Plus Jakarta Sans and
headings are DM Serif Display, the same files the app bundles (`fonts/OFL.txt` and
`fonts/OFL-DMSerifDisplay.txt` are their licences). If the app's theme changes, change the tokens
at the top of `styles.css` to match.

The phones show the app's own screens. `python3 tool/landing/make_screens.py` draws them with Flutter
(`tool/landing/app_screens.dart`) and writes `img/app/*.webp`. The people are examples; their photos are soft shapes,
blurred. Run it again when a screen that the site shows changes. If Today moves, change the crop in that script together
with `.demo-deck`, `.demo-left` and `.hit` in `styles.css`, which sit on top of the picture.

The large logo on the page is written stroke by stroke. `{{mark:name}}` in a page becomes that drawing: `build.mjs` cuts
the letters, the dots and the gold stroke out of `img/nikah-mark-gold.svg`. The two `data-pen` lines there follow the
middle of the strokes. If the logo changes, draw those two lines again.

`img/nikah-icon.svg`, `img/favicon.svg` (the browser tab), `img/nikah-mark-gold.svg` and `img/share.png` are written by
`python3 tool/brand/render_brand.py --sites`, along with the app icons and the two icons in `admin/public/`, so
the logo is the same everywhere. Do not edit them by hand.

## Preview

```sh
node landing/build.mjs
npx --prefix functions firebase emulators:start --only hosting:landing --project nikah-prod
```

Then open http://127.0.0.1:5002. The hosting emulator serves the clean addresses (`/app`, `/faq`)
the way Firebase does, and only serves local files.

## Live

https://myqalbapp.com, and https://nikah-landing.web.app since 2026-11-15. The contact address is in `src/layout.html` and in
the home and FAQ pages. The deploy refuses to run if `support@example.com` ever comes back.

**Early access is by email on purpose, not an APK link.** The test APK is signed with a development
key, so anyone who installed it would have to uninstall it before the Play Store version; anyone
could join while the policies are drafts; and Play billing does not work in a side-loaded app.
People who write in are added as testers in Firebase App Distribution instead.

The footer links to this site's own `/privacy`, `/terms` and `/delete-account`.

## How the page moves

- At the top, the word قلب is written from right to left and the gold stroke closes it into a heart. Then it moves up and
  the phone rises below it. This plays once in a visit, and again on a refresh.
- That phone is a small demo. It goes through the three examples once by itself, then waits. The heart and the cross are
  real buttons over the picture; a swipe up shows the next one. *4 left today* counts down like the app.
- The biodata is copied from phone to phone as the page scrolls, then every copy folds back into the app.
- The story keeps the phone on screen, turns it a little at each step, and shows the step in the middle of the window. Under 900 px there is no fixed
  phone: each step has its own part of the picture (`.shot-*`).
- *Both yes* has two buttons. Each one draws half of a heart. Only when both are pressed do the halves close and turn into
  the logo.
- The gold stars behind the dark parts are drawn on a canvas, and only while they are on the screen.
- "Inside the app" (`/app`) keeps the phone on screen while the page scrolls through four screens.
- Everything is CSS and `script.js`; no libraries. With reduced motion turned on nothing moves by itself, and without
  JavaScript every part can still be read.

## Deploy

The site `nikah-landing` already exists. To publish a change:

```sh
npx --prefix functions firebase deploy --only hosting:landing
```

It goes to https://nikah-landing.web.app. A custom domain is added in the Firebase console under
Hosting.

## What the page may say

The same rule as the app (`test/unit/truthful_copy_test.dart`): only what the app really does.
No member counts, testimonials, ratings, review times, "ranks higher" or "supervised" claims, and
nothing that suggests it is on Google Play before it is. The people in the pictures are examples, the page says so,
and none of them is real. Leave out what is not released yet.
