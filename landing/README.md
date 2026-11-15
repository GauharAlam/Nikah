# Nikah landing page

The marketing page for the app. Plain HTML, CSS and a little JavaScript: no framework and no build
step. It is separate from `public/`, which holds the privacy policy, terms and account deletion page.

## Brand

Every colour in `styles.css` is a token from `lib/theme/app_theme.dart`, under the same name
(`--green` is `AppTheme.green`, and so on). The hero uses `AppTheme.brandWash` and the phone mockup
uses `AppTheme.deckPhotoScrim`. The font is Plus Jakarta Sans, the same files the app bundles
(`fonts/OFL.txt` is its licence). If the app's theme changes, change the tokens at the top of
`styles.css` to match.

## Preview

```sh
cd landing && python3 -m http.server 5180
```

Then open http://127.0.0.1:5180.

## Live

https://nikah-landing.web.app, since 2026-11-15. The contact address is set in `index.html` (four
`mailto:` links). The deploy refuses to run if `support@example.com` ever comes back.

The footer links to `https://nikah-prod.web.app/privacy`, `/terms` and `/delete-account`. They work
only once the `public` site is deployed, which waits for the legal review.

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
npx firebase deploy --only hosting:landing
```

It goes to https://nikah-landing.web.app. A custom domain is added in the Firebase console under
Hosting.

## What the page may say

The same rule as the app (`test/unit/truthful_copy_test.dart`): only what the app really does.
No member counts, testimonials, ratings, review times, "ranks higher" or "supervised" claims, and
nothing that suggests it is on Google Play before it is. The mockup is labelled as an example
profile and shows no real person.
