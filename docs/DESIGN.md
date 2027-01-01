# Design

Colours, fonts, the logo and the main building blocks, so every new page looks like MyQalb.

---

## The feeling

Calm, modest and serious. It is for nikah, not for dating. So: much empty space, one clear action on a page, calm
teal, a little gold, no loud badges, and kind words.

## Colours

**Teal and gold.** Dark teal does the work, gold shines on it, and a warm red is kept for proposals and hearts.

### One class for all of it

Every colour, font and text style is in one class, `AppTheme`, in [app_theme.dart](../lib/theme/app_theme.dart).
**No other file has a colour code.** So a new palette is a change of that one file.

- **Most pages need nothing.** `AppTheme.lightTheme` is given to the app once, in [main.dart](../lib/main.dart). The background
  of a page, buttons, text fields, switches, sliders, dialogs and top bars take their colours from it by themselves.
- **A page that draws something special takes a name**, for example `AppTheme.gold`. Never a code.

```dart
// Good: teal with white words, from the theme.
FilledButton(onPressed: send, child: Text(tr('Send')))

// Good: something special, by its name.
Icon(Icons.star_rounded, color: AppTheme.goldAccent)

// Wrong: this one stays behind when the palette changes. A test stops it.
Icon(Icons.star_rounded, color: Color(0xFFE3AC45))
```

**To change a colour:** change its code in `AppTheme`, then run `flutter test test/unit/theme_test.dart`. It checks that no page has a
code of its own, and that every text can still be read. Android's start screen, the web page and the logo script cannot read the
class, so they have a copy; the same test says which copy is old. Then draw the logo again, see [below](#the-logo).

### The names

| Name | Colour | Use it for |
|---|---|---|
| `paper` | `#F7FBFA` | The page background |
| `ivory` | `#FFFFFF` | Cards |
| `ivoryWarm` | `#FDF5E3` | Cream panels: Premium, and quiet gold messages |
| `brand` | `#0B6B65` | Teal. Main buttons, links, chosen things. White words on it |
| `brandSoft` | `#E3F3F0` | Soft panels, selected rows |
| `night` | `#06302F` | Page titles, dark panels, words on gold |
| `midnight` | `#12625D` | The second dark teal |
| `gold` | `#F7CB73` | Words and icons on dark teal, and pills |
| `goldAccent` | `#E3AC45` | The open tab, done steps, thin borders, small dots |
| `goldDeep` | `#0B5550` | Teal words on `gold` |
| `goldInk` | `#06302F` | The darkest words on `gold` and `goldAccent` |
| `rose`, `roseSoft` | `#B9441F`, `#FCEADF` | Warm red: hearts, proposals, the number on an icon. Nothing else |
| `slate900` to `slate100` | almost black to very light grey | Text, borders, quiet fills |
| `success`, `warning`, `danger`, `info` | green, brown, red, blue | Messages. Each has a light `…Bg` version |
| `warningInk`, `dangerInk` | `#7D5600`, `#B23030` | Small text on the light `…Bg` of the same kind, dark enough to read |
| `seen`, `seenOnLight` | `#7CCBFF`, `#1C7ED6` | The two blue ticks of a message that was read |
| `brandWash` | dark teal gradient | Big panels at the top of a page |
| `brandGradient` | teal gradient | Behind a white icon or white words: chosen pills, the pay button |

**White words never go on gold**, they cannot be read. Use `goldInk` or `goldDeep`.

Red (`danger`) is only for deleting, ending and real warnings.

## Fonts

| Font | Use | In code |
|---|---|---|
| **DM Serif Display** | Page titles and names | `AppTheme.serif(32)` |
| **Plus Jakarta Sans** | Everything else | `AppTheme.ts(14, FontWeight.w600)`, or `h3`, `body`, `bodySmall`, `caption` |

Both are inside the app, in `assets/fonts/`, so they work without internet. Hindi and Arabic letters use the
phone's own font.

Page titles on the tabs are size 32 in the serif.

## The name

- The app is **MyQalb**: one word, capital M and capital Q. On Google Play: *MyQalb: Muslim Nikah App*. It is the same in Hindi and
  Hinglish, in English letters.
- In Arabic it is **قلبي**, *my heart*, under the name on the About page. It is written with ق, never ك: *kalb* is a dog.
- The word *nikah* means marriage, and stays where it means that: *Nikah Journey*, *Before nikah*, *Five steps to a nikah*.
- The name was *Nikah* up to build 19. Names nobody sees have not changed: `nikah_app`, `NikahApp`, `NikahLogo`, `nikah-logo.png`, the
  Firebase project `nikah-prod`, and the app id. Files in [history](history/) keep the old name too.

## The logo

The Arabic word **قلب** (*qalb*, heart). Its last letter and a gold stroke close into a heart, so the name and the picture say the
same thing. White and gold on dark, teal and gold on light.

Under about 40 px the letters cannot be read. There only the **heart** is used: browser tabs (`favicon`) and the phone's status
bar (`ic_notification`). Never use the full logo that small, and never add a letter or a dot to it.

**Never edit a logo file by hand.** One script makes them all:

```sh
python3 tool/brand/render_brand.py           # the app's logo and icons
python3 tool/brand/render_brand.py --sites   # also the landing and admin websites
```

It needs Google Chrome. The drawings (SVG) go to `tool/brand/out/`, for a designer.

In the app, use `NikahLogo`, `NikahLogoMark` or `NikahWordmark` from [app_brand.dart](../lib/widgets/app_brand.dart). The two
arches of the old logo are still on the landing page, as a door. No photo, icon or card is cut to an arch.

## Shapes

| What | Shape | Use |
|---|---|---|
| A large photo (profile page) | A card with round corners of 26 | `ClipRRect` |
| A person in a list, or an expert | A circle, with the first letter when there is no photo | `PersonCircle` |
| An icon | A square with round corners | `IconTile` |

A photo or a letter is never on a square, so people and icons are easy to tell apart. Small light teal circles behind
an icon, as on the welcome pages, are fine. Both widgets are in [frames.dart](../lib/widgets/frames.dart).

## Building blocks

Use these before making something new. All are in [lib/widgets/](../lib/widgets/).

| Block | File |
|---|---|
| Buttons | [app_buttons.dart](../lib/widgets/app_buttons.dart) |
| Cards, section titles and choice chips | [app_card.dart](../lib/widgets/app_card.dart) |
| Text fields, the code box and the two-way switch | [app_inputs.dart](../lib/widgets/app_inputs.dart) |
| Switch rows | [app_switch.dart](../lib/widgets/app_switch.dart) |
| Short messages at the bottom | [app_snacks.dart](../lib/widgets/app_snacks.dart) |
| Information banners | [app_banners.dart](../lib/widgets/app_banners.dart) |
| Empty page | [empty_state.dart](../lib/widgets/empty_state.dart) |
| Loading and error | [load_states.dart](../lib/widgets/load_states.dart) |
| A fact with an icon | [icon_facts.dart](../lib/widgets/icon_facts.dart) |
| Pickers that open from the bottom | [picker_sheets.dart](../lib/widgets/picker_sheets.dart) |
| Photos | [app_images.dart](../lib/widgets/app_images.dart) |
| The quiet skyline drawing | [skyline.dart](../lib/widgets/skyline.dart) |
| Space under a page so the tab bar hides nothing | [tab_bar_inset.dart](../lib/widgets/tab_bar_inset.dart) |

## Rules for every page

1. **One main button.** Other actions are quieter.
2. **Space.** 16 to 22 at the sides, 12 to 20 between groups.
3. **Small phones and big text.** Every page must work on a screen 320 wide, and with the text size of the phone
   turned up. A test checks this.
4. **Every state.** Loading, empty, error and success each need a design.
5. **Three languages.** Every text goes through `tr('…')`. Hindi is often longer than English, so never fix the
   width of a text.
6. **Motion is optional.** If the phone asks for less motion, nothing moves.
7. **Easy to tap.** Every button needs a touch area of at least 48 × 48. The same test checks it.
8. **True words only.** Never promise what the app does not do. `truthful_copy_test.dart` checks many of these.

## The websites

- **Landing:** the colours are at the top of [styles.css](../landing/styles.css), with the same names (`--brand` is
  `AppTheme.brand`).
- **Admin:** the colours are at the top of [styles.css](../admin/src/styles.css). See below.

If a colour changes in the app, change the landing website and [site.css](../public/site.css) of the public one too. Then run
`render_brand.py --sites` and `python3 tool/landing/make_screens.py`, for the logo and the pictures of the app.

### The admin website

It is a work tool, so its pages do not copy the app. The brand is the same teal and gold, and **colour says which job you
are doing**:

| Colour | Work | Pages |
|---|---|---|
| Teal (the brand) | Review | Dashboard, Profile reviews, Documents, Ask a scholar |
| Magenta | Safety | Reports, Fraud & risk, Bans |
| Indigo | People | Members, Team, Scholars |
| Orange | Business | Payments, Products, Announcements |
| Slate | System | Settings, Audit log, Legal records |

- The menu, page icon and charts of a page all use its colour. It is set once, in [nav.ts](../admin/src/nav.ts).
- **Red, amber and green tags are for states only** (rejected, waiting, approved), and always have words. Red
  buttons inside lists are pale. The window that asks "are you sure" has the strong red one.
- **Gold** is only used on dark teal: the menu, the dashboard banner and the sign-in page.
- **One ornament:** the star with eight points. As a pattern it is behind the menu, the banner, the sign-in page and the top of
  every page. Alone it holds the page icon, and it stands for a member in the charts. It is `Lattice` and `Star` in
  [icons.tsx](../admin/src/components/icons.tsx), and `--star` in the styles. Do not add a second ornament.
- **Letters:** DM Serif Display for titles: the page, the cards, the windows and empty lists. Plus Jakarta Sans for all the
  rest. Numbers in lists are never in the serif.
- **Charts** say their numbers in words too, and a screen reader gets a table or a list. Today is a dashed line, because the day is not over.
- **Movement** is short, and plays once when a page opens. Someone who asked their computer for less movement gets none.
- **On a phone** a row of a list becomes a card. A number alone needs a `data-label` on its cell, or nobody knows what it is.
- **Light and dark** follow the computer. The button at the top right changes it, and the browser remembers.
- Text has a contrast of at least 4.5 to 1 in both. The three chart colours were checked for colour blindness.

## Old design files

[stitch/](../stitch/) has the first design drafts (HTML and pictures), from before the app was built.
`tools/stitch_preview.html` shows them side by side. They are history. The pictures are still used by the demo
build, so do not delete them.
