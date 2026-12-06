# University logos

The badge at the top left of a profile photo shows the university's logo when
the app has one, and a crest with the university's short code when it does not.

## Adding a logo

1. Find the university's badge code in `lib/widgets/university_badge.dart`
   (`University.codes`), for example `IIT B` for IIT Bombay.
2. Name the file after the code, with every space or other sign turned into `_`:
   `IIT B` → `IIT_B.png`, `U of T` → `U_of_T.png`, `IIM A` → `IIM_A.png`.
3. Put it in `assets/universities/`. PNG, WebP or JPEG; square, about 256 × 256
   pixels, on a transparent or white background.
4. Record where it came from in `docs/UNIVERSITY_LOGO_SOURCES.md`
   (see below), then rebuild the app. No code change is needed.

## Permission

University logos are trademarks. Shown small, to say where a member studied,
the risk is low, but some institutions object to their logo in commercial
apps. Prefer logos you have permission for. Logos from Wikimedia Commons are
under a free copyright licence, which does not cover trademark rights. If an
institution asks, remove its file: the badge goes back to the crest.

## Sources

Every logo file is listed with its source and licence in
`docs/UNIVERSITY_LOGO_SOURCES.md`. Licences that ask for credit (CC BY, CC BY-SA)
are credited in the app under About → Logo credits.
