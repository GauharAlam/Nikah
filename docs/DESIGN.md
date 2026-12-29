# Design

Colours, fonts, the logo and the main building blocks, so every new page looks like Nikah.

---

## The feeling

Calm, modest and serious. It is for nikah, not for dating. So: much empty space, one clear action on a page, soft
green, no loud badges, and kind words.

## Colours

The palette is five colours: `#F4FFF7`, `#298F06`, `#000000`, `#CBEFA3`, `#FFFFFF`.

**Never write a colour code in a screen.** Use a name from
[app_theme.dart](../lib/theme/app_theme.dart), so one change fixes the whole app.

| Name | Colour | Use it for |
|---|---|---|
| `paper` | `#F4FFF7` | The page background |
| `ivory` | `#FFFFFF` | Cards |
| `brand` | `#298F06` | Main buttons, links, the active tab |
| `brandSoft` | `#E6F8D6` | Soft panels, selected rows |
| `gold` | `#CBEFA3` | Light green pills and highlights |
| `goldAccent` | `#4FAE1E` | Borders and small highlights on dark green |
| `goldDeep` | `#1E6A04` | Text on light green |
| `night` | `#0B2E04` | Page titles, dark panels |
| `midnight` | `#155A04` | The second dark green |
| `slate900` to `slate100` | black to very light grey-green | Text, borders, quiet fills |
| `success`, `warning`, `danger`, `info` | green, brown, red, blue | Messages. Each has a light `…Bg` version |
| `warningInk`, `dangerInk` | `#7D5600`, `#B23030` | Small text on the light `…Bg` of the same kind, dark enough to read |
| `brandWash` | dark green gradient | Big panels at the top of a page |

> **Some names are older than the colours.** `gold` is light green, `rose` is green, `midnight` is dark green. The
> app was first blue, gold and rose. We changed the colours and kept the names, so nothing broke.

Red (`danger`) is only for deleting, ending and real warnings.

## Fonts

| Font | Use | In code |
|---|---|---|
| **DM Serif Display** | Page titles and names | `AppTheme.serif(32)` |
| **Plus Jakarta Sans** | Everything else | `AppTheme.ts(14, FontWeight.w600)`, or `h3`, `body`, `bodySmall`, `caption` |

Both are inside the app, in `assets/fonts/`, so they work without internet. Hindi and Arabic letters use the
phone's own font.

Page titles on the tabs are size 32 in the serif.

## The logo

Two pointed arches that overlap. Where they meet they make a door: two people, two families, one home.

**Never edit a logo file by hand.** One script makes them all:

```sh
python3 tool/brand/render_brand.py           # the app's logo and icons
python3 tool/brand/render_brand.py --sites   # also the landing and admin websites
```

It needs Google Chrome. The drawings (SVG) go to `tool/brand/out/`, for a designer.

In the app, use `NikahLogo`, `NikahLogoMark` or `NikahWordmark` from [app_brand.dart](../lib/widgets/app_brand.dart). The arch
is only in the logo: no photo, icon or card is cut to it.

## Shapes

| What | Shape | Use |
|---|---|---|
| A large photo (profile page) | A card with round corners of 26 | `ClipRRect` |
| A person in a list, or an expert | A circle, with the first letter when there is no photo | `PersonCircle` |
| An icon | A square with round corners | `IconTile` |

A photo or a letter is never on a square, so people and icons are easy to tell apart. Small light green circles behind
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

If a colour changes in the app, change the landing website too.

### The admin website

It is a work tool, so it does not copy the app. It has its own quiet greys, and **colour says which job you are
doing**:

| Colour | Work | Pages |
|---|---|---|
| Green (the brand) | Review | Dashboard, Profile reviews, Documents, Ask a scholar |
| Magenta | Safety | Reports, Fraud & risk, Bans |
| Indigo | People | Members, Team, Scholars |
| Orange | Business | Payments, Products, Announcements |
| Slate | System | Settings, Audit log, Legal records |

- The menu, page icon and charts of a page all use its colour. It is set once, in [nav.ts](../admin/src/nav.ts).
- **Red, amber and green tags are for states only** (rejected, waiting, approved), and always have words. Red
  buttons inside lists are pale. The window that asks "are you sure" has the strong red one.
- **One ornament:** the crossing arches of the logo. Only on the sign-in page, the dashboard banner, the
  announcement preview and empty lists.
- **Letters:** Plus Jakarta Sans everywhere. DM Serif Display only for the name, the greeting and the sign-in page.
- **Light and dark** follow the computer. The button at the top right changes it, and the browser remembers.
- Text has a contrast of at least 4.5 to 1 in both. The three chart colours were checked for colour blindness.

## Old design files

[stitch/](../stitch/) has the first design drafts (HTML and pictures), from before the app was built.
`tools/stitch_preview.html` shows them side by side. They are history. The pictures are still used by the demo
build, so do not delete them.
