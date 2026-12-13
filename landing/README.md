# Nikah landing page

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
| `build.mjs` | Puts each page inside the layout and writes `dist/`. No dependencies |
| `dist/` | The built site. Git ignores it; the deploy rebuilds it |

Pages, and the address each has: Home `/`, Inside the app `/app`, How it works `/how-it-works`,
Family `/family`, Safety `/safety`, FAQ `/faq`. Legal pages: Privacy Policy `/privacy`, Terms `/terms`, and
Delete your account `/delete-account`.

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

The green palette, the same identity as the app. Every colour in `styles.css` is a token from
`lib/theme/app_theme.dart`, under the same name (`--brand` is `AppTheme.brand`, `--rose` is
`AppTheme.rose`, and so on). The hero uses `AppTheme.brandWash`. Text is Plus Jakarta Sans and
headings are DM Serif Display, the same files the app bundles (`fonts/OFL.txt` and
`fonts/OFL-DMSerifDisplay.txt` are their licences). If the app's theme changes, change the tokens
at the top of `styles.css` to match.

The phone mock-ups show the app's Today screen: a light card with the photo in the arch of the logo,
"Not for me" and "Send proposal". Keep them in step with `lib/screens/discovery_screen.dart`.

`img/nikah-icon.svg`, `img/nikah-mark-gold.svg` and `img/share.png` are written by
`python3 tool/brand/render_brand.py --sites`, along with the app icons and `admin/public/logo.png`, so
the logo is the same everywhere. Do not edit them by hand.

## Preview

```sh
node landing/build.mjs
npx --prefix functions firebase emulators:start --only hosting:landing --project nikah-prod
```

Then open http://127.0.0.1:5002. The hosting emulator serves the clean addresses (`/app`, `/faq`)
the way Firebase does, and only serves local files.

## Live

https://nikah-landing.web.app, since 2026-11-15. The contact address is in `src/layout.html` and in
the home and FAQ pages. The deploy refuses to run if `support@example.com` ever comes back.

**Early access is by email on purpose, not an APK link.** The test APK is signed with a development
key, so anyone who installed it would have to uninstall it before the Play Store version; anyone
could join while the policies are drafts; and Play billing does not work in a side-loaded app.
People who write in are added as testers in Firebase App Distribution instead.

The footer links to this site's own `/privacy`, `/terms` and `/delete-account`.

## How the page moves

- The hero phone "opens" once on load (rises, splash, then Discover), then tilts with the pointer.
- Its deck is a small working demo: example profiles slide up like reels, and visitors can swipe,
  use the arrow keys, or tap the three buttons. Autoplay stops when they interact or scroll away.
- "Inside the app" keeps the phone on screen while the page scrolls through four screens.
- Everything is CSS 3D and `script.js`; no libraries. With reduced motion turned on, nothing moves
  and every part is still visible.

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
nothing that suggests it is on Google Play before it is. The mockup is labelled as an example
profile and shows no real person.
