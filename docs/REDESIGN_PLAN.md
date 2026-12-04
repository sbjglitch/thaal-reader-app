# Redesign Plan: moving the app to the Reado design

**Status:** decisions made 2026-12-04 (§4). Nothing has been built yet.
**Platform:** Android only for now. iOS is on hold (since 2026-11-07), so every
iOS check below is deferred, not passed.

## 1. Goal

Make the Flutter app look and behave like the Reado design. The look is
already decided (2026-12-01): orange accent, Geist for the interface,
Literata for reading text, a cover-first library, an icon-only tab bar and
round reader controls.

The redesign changes presentation only: tokens, component themes and
widgets. Repositories, domain entities, the database, the backup format and
the reader adapter stay as they are (UI/UX §2.4, §9). If a screen needs new
data or behaviour, it is listed as a decision in §4, not slipped in.

## 2. Sources of truth

In order of authority:

1. **Figma file "Reado"** (`evLCRS3UEMsBHEVqAMKoX4`)
   - Foundations `102:2`: variables (Color in Light and Dark; Reader in Light, Sepia and Dark), spacing, radius, text styles, effect styles.
   - Icons `106:2`: 33 Hugeicons (stroke rounded).
   - Components `107:8`: about 50 components, plus the "Snackbar messages" board (`240:966`).
   - Screens `141:2`:
     - Batch 1 `141:3`: Splash, Library (Home, Empty, Importing), Reader (Controls shown, Text selection, Finished a book).
     - Batch 2 `159:478`: Book details, Reading settings, Saved — Bookmarks, Collections, Settings, Library — Home (Dark).
   - Page 8 `174:4278`: the newer reader work.
     - Reader controls `196:4619`.
     - On-tap card view `225:1831`.
     - Reading settings `218:1706`.
     - Book thumbnail `225:2022`.
2. **HTML previews** in `design/ui/`, with `_shared/tokens.css` as the CSS copy of the Figma tokens. Values marked "user decision" in `tokens.css` override Figma until Figma is updated:
   - `accent/fill` is `#C2410C`
   - `reader/backdrop`
   - the grid cover corners: 2 px on the spine side, 4 px on the right
3. **`docs/UI_UX_SPECIFICATION.md`** for behaviour, states and accessibility. Its visual sections (§3, §4, §5, §8 and §9) still describe the old warm-paper look with Inter and Fraunces. They are rewritten as part of this plan (phase 7).

## 3. Where the app is today

- **Theme:** `lib/app/theme/` has:
  - warm cream and brown colours
  - Inter and Fraunces
  - radius 6, 10 and 14
  - spacing from 2 to 48
  - per-component themes in `app_component_themes.dart`

  Reader page colours live in `reading_page_colors.dart`.
- **Icons:** about 97 distinct Material icons across 24 files. The four tab icons are hand-drawn in `core/widgets/app_icons.dart`.
- **Screens:**
  - Library: grid, list, the Continue reading card and the import progress
  - Book details and Edit book
  - Collections and Collection details
  - Saved: Bookmarks, Quotes and Vocabulary
  - Settings, with backup and restore
  - Reader: EPUB and PDF, settings sheet, contents, search, look-up and the PDF text selection
- **Work in progress:** branch `milestone-7/hardening` has about 57 uncommitted files. These need to land first, or the redesign will conflict with them everywhere.

## 4. Decisions

Decided by the user on 2026-12-04.

| # | Question | Decision |
|---|---|---|
| D1 | **Icons** | **Add the `hugeicons` package** (it also brings in `flutter_svg`). Pin both to exact versions. Before adding them, check the installed API, the licence of the free stroke-rounded set (MIT) and what each package adds to the app size. Credit both on the licences page. |
| D2 | **Fonts** | **Replace** Inter and Fraunces with Geist and Literata (both SIL OFL). The old fonts are removed. |
| D3 | **Light theme colours** | **Follow the design:** white and neutral greys. The warm look stays in the reader's Sepia theme. |
| D4 | **Reader themes** | **Use Figma's Sepia** (`#F5ECD9`/`#3B2F20`) in place of the app's. **Keep Twilight** with its current colours until Twilight reader colours are added to Figma. |
| D5 | **Library shelf** | **A "Reading now" shelf** with every in-progress book replaces the single Continue reading card. |
| D6 | **"Finished a book" sheet** (`142:449`) | **Not part of the redesign.** Plan it as its own small feature afterwards. |
| D7 | **On-tap card view** (`225:1831`) | **Spike first** (phase 5b). Build it if it works well; otherwise use the round controls from `196:4619`. |
| D8 | **Screens with no design** | **Build them from the new shared components.** Make an HTML preview first only for a screen whose layout changes. |
| D9 | **Splash and launcher icon** | **Splash only:** orange, with the logo, through Android's own splash screen setup (no package). The launcher icon stays as it is. |
| D10 | **Figma open questions** | Dark `bg/page` is **`#000000`**, as the variable says (the dark board's `#111113` is not used). Text styles: the app uses **consistent names of its own** (for example `headingSm`, `bodyStrong`), mapped to the Figma values as they are, including the 23 px line height of `UI/Body/Body Large`. Renaming in Figma can come later. The stray "State3" Tab item variant is ignored. |

## 5. Phases

Each phase is one pull request (or a few), small enough to review. Every
phase ends with these checks:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```

It also ends with a check on an Android device in Light and Dark, with
system text at 100% and 200%.

### Phase 0 — Prepare

- Land or shelve the `milestone-7/hardening` work, then branch `redesign/foundations` from `main`.
- Take "before" screenshots of every screen in Light and Dark for comparison.
**Done when:** a clean branch exists.

### Phase 1 — Foundations (tokens, fonts, theme)

- **Fonts:** bundle Geist and Literata (variable fonts plus their OFL texts) and remove Inter and Fraunces. Then update `pubspec.yaml` and the licences page.
- **Colours:** rewrite `app_color_tokens.dart` from the Figma Color collection:
  - `bg/*` and `text/*`
  - `accent/*`, with `accent/fill` = `#C2410C`
  - `border/*`, `danger/*` and `success/*`
  - `tab/*`, `scrim/*` and `inverse/*`
  - `control/selected` and `highlight/*`

  Map them onto `ColorScheme` in `app_theme.dart`.
- **Reader colours:** rewrite `reading_page_colors.dart` from the Reader collection: page, chrome, control, text, muted, accent, border and backdrop. Sepia takes Figma's values; Twilight keeps its current ones (D4).
- **Text styles:** rewrite `app_text_tokens.dart` with the `UI/*` (Geist) and `Reading/*` (Literata) styles from Figma, and keep system text scaling.
- **Spacing and radius:** spacing 4, 8, 12, 16, 20, 24, 32 and 48; radius sm 6, md 8, lg 12, xl 16, 2xl 20, 3xl 24 and full.
- **Shadows:** add them as tokens: Card, Cover, Cover Tile, Floating, Dialog, Page, FAB, Reader Card and Book Thumbnail.
- **Component themes:** update the Material defaults in `app_component_themes.dart`:
  - buttons, text fields and checkboxes
  - segmented buttons and the navigation bar
  - bottom sheets, dialogs and snackbars
  - list tiles and dividers
- **Tests:** token and theme tests, and a contrast test that checks every text and background pair at 4.5:1 (3:1 for large text and icons).

**Done when:** the whole app takes the new colours and fonts with no screen code changed, the tests pass, and spec §3–§5 and §9 are updated.

### Phase 2 — Icons

- Add `hugeicons` and `flutter_svg` at exact versions (D1), after checking the installed API and licences.
- Build `AppIcons` with one named entry for each icon the app uses, all from the free stroke-rounded set. Start from the 33 in Figma and add the missing ones from the same set. Widgets use `AppIcons`, never the package directly, so the icon source can change in one place.
- Replace every `Icons.*` use, and the hand-drawn tab icons, with the new icons.
- Every icon-only button keeps a tooltip and a semantic label.

**Done when:** no `Icons.` reference is left in `lib/` (a test or analyzer check enforces it), and Hugeicons and `flutter_svg` are credited on the licences page.

### Phase 3 — Shared components

Match each Figma component to a Flutter widget or theme. Most are covered by
the phase 1 themes. The rest become small widgets in `lib/core/widgets/` or
the feature's `widgets/` folder.

| Figma component | Flutter |
|---|---|
| Button, Text button, Icon button, FAB | component themes, plus `AppIconButton` (48 px target, label required) |
| Segmented control, Segment | themed `SegmentedButton` |
| Checkbox, Checkbox row, Text field, Search field | component themes plus `AppSearchField` |
| Status chip | `StatusChip` |
| Tab bar, Tab item | themed `NavigationBar`, with icons only on screen but labels kept for screen readers |
| App bar, Page header, Home header, App logo, Section header | `TabAppBar` (exists) updated, `AppHeader` and `SectionHeader` |
| Underline tab(s) | themed `TabBar` |
| List row, Settings row, Settings group, Detail row | `SettingsGroup`/`SettingsRow` and `DetailRow` |
| Sheet header, Bottom sheet, Dialog, Snackbar | themes plus `SheetHeader` |
| Empty state | `AppEmptyState` (exists) restyled |
| Import banner | `ImportBanner`, replacing the current import progress |
| Book cover tile, Book grid tile, Book list item, Fan cover | `BookCover` reworked to the 225:2022 treatment: corners 2 px on the spine side and 4 px on the right, edge and spine lines, the thumbnail shadow. Also the grid tile, list item and fan cover. |
| Bookmark card, Quote card, Word card, Collection card | one card widget each |
| Reader top bar, control, tooltip, slider, bottom bar, Theme option, Text size stepper, Highlight swatch | in phase 5 |

- **Drawn covers** for books without a cover image keep the current approach: a colour picked from the book's id, plus the title in Literata. They take the new thumbnail treatment.
- **Tests:** widget tests for each new widget in Light and Dark, covering their states (pressed, disabled, selected, error).

**Done when:** every component in the table exists, has tests, and appears on a debug-only gallery screen to compare against Figma. The gallery is left out of release builds.

### Phase 4 — App screens

Do these in this order, one pull request each. Update each screen's widget
tests in the same pull request.

1. **Library:**
   - Home header: logo, Search, Import
   - the Reading now shelf (D5)
   - All Books in grid and list, with the layout switch
   - Empty
   - Importing, with the import banner and Cancel
   - the book menu and the Remove flow, matching the `design/ui/remove-book` previews
2. **Book details:** the hero cover with the colour wash, Change cover, Description, the detail rows, Remove from library, and the Continue reading bar. **Edit book** uses the same parts (D8).
3. **Collections:** the cards with fan covers, the FAB, the "···" menu, and Collection details (D8).
4. **Saved:** underline tabs for Bookmarks, Quotes and Vocabulary, bookmark cards grouped by date ("Last 7 days", "Earlier"), quote cards and word cards. Check that date grouping only needs data the app already has.
5. **Settings:** Appearance (Theme), Data (the three backup rows), About (Privacy, Dictionary, Open-source licences, Version). Any setting the app has that the design doesn't show keeps its place in the same style. Restore dialogs follow the Dialog component.

For each screen:

- Cover every state in the spec: loading, empty, error, missing file and success. Where Figma has none, use the components and note the gap.
- Use the snackbar text on the Figma "Snackbar messages" board.

**Done when:** each screen matches its Figma frame on a phone in Light and Dark, all its states are covered, and its tests pass.

### Phase 5 — Reader

**5a. Reader chrome** (the design in `196:4619` and `218:1706`):

- Round floating top-bar buttons: Back, Contents, Bookmark.
- The bottom bar: the redesigned scrubber with page ticks, which widens while dragging, plus Search, Aa and Highlight.
- The page tooltip.
- The text selection menu (Highlight, Note, Copy, Look up, Save quote) and the highlight swatches.
- The Reading settings sheet:
  - brightness and Auto
  - Theme options
  - Font: Original, Serif, Sans
  - the text size stepper
  - More options
- Applies to both EPUB and PDF. The PDF-only parts follow the same components.

**Check:** the Serif and Sans choices can use Literata and Geist inside the EPUB. This means giving the Readium web view the bundled fonts through the installed `flutter_readium` 0.9.0 API, checked against its source, not assumed. If it can't, the reader keeps the engine's own fonts and the limit is documented.

**5b. Spike: the on-tap card view** (`225:1831`, D7):

- Find out whether the native EPUB view can be scaled into the card smoothly, and whether neighbouring pages can be shown. Snapshots are one option. The PDF pages are Flutter widgets, so PDF is likely easier.
- Write the result in `docs/READER_ENGINE_SPIKE.md`, then build it or fall back to the 5a controls.

**Done when:**

- Reader controls match Figma in Light, Sepia and Dark. Twilight keeps its current colours (D4).
- The reader lifecycle tests still pass.
- Reading position restores as before.
- Turning pages is unchanged.

### Phase 6 — Splash, motion and polish

- **Splash:** the orange splash with the logo through Android's splash screen resources (D9). The launcher icon is not changed.
- **Motion:** check transitions and the reduced-motion setting.
- **Haptics:** check they follow UI/UX §10.
- **Comparison:** go through the "before" and "after" screenshots screen by screen.

### Phase 7 — Documentation and release check

- **UI/UX spec:** rewrite §3, §4, §5, §8 and §9 for the new look, and update the screen sections in §7 where layouts changed.
- **Other docs:** add the redesign as a milestone in `IMPLEMENTATION_PLAN.md`, and refresh the README screenshots.
- **Accessibility pass:**
  - contrast
  - labels on icon-only controls, including the tabs
  - 48 px touch targets
  - text scaling at 200%
  - TalkBack on the main journeys
- **Test journeys:** run the critical journeys in `TESTING_STRATEGY.md` on an Android phone.

## 6. Risks

| Risk | Effect | How to handle it |
|---|---|---|
| Uncommitted hardening work | Conflicts in almost every presentation file | Phase 0 lands it first |
| Many widget tests find widgets by icon or text | Tests break as screens change | Update tests in the same pull request as each screen; prefer semantic labels over icons in finders |
| Native EPUB view (D7, fonts in 5a) | Some design ideas may not work inside Readium | Spikes before building; document limits rather than faking them |
| Design gaps (D8) | Screens drift from each other | Build only from shared components; HTML preview first for new layouts |
| Contrast of orange and pale greys | Fails WCAG AA in places | Contrast test in phase 1; `accent/fill` `#C2410C` for white text |
| iOS on hold | Shared features can't be called complete | Mark every iOS check as deferred in each pull request |

## 7. Suggested order and size

| Phase | Size | Depends on |
|---|---|---|
| 0 Prepare | small | — |
| 1 Foundations | medium | 0 |
| 2 Icons | medium | 1 |
| 3 Components | large | 1, 2 |
| 4 App screens | large (5 PRs) | 3 |
| 5a Reader chrome | large | 3 |
| 5b Card view spike | medium | 5a |
| 6 Polish | small | 4, 5 |
| 7 Docs and release check | medium | all |

Phases 4 and 5a can run side by side once phase 3 is in, because they touch
different files.
