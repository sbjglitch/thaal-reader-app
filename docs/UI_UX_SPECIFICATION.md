# UI/UX Specification

**Project:** Offline-first EPUB and PDF reader  
**Platforms:** Android first, iOS second  
**Framework:** Flutter  
**Visual direction:** Clean, minimal, modern  
**Themes:** Light and dark  
**Status:** MVP design specification  
**Design principle:** Build a usable, restrained first version that is easy to redesign without changing business logic.

---

## 1. Design vision

Create a calm reading application that puts the user's books and reading content first.

The interface should feel:

- **Minimal:** Show only the information and controls needed for the current task.
- **Modern:** Use clear typography, consistent spacing, subtle surfaces, and restrained iconography.
- **Quiet:** Avoid unnecessary decoration, gradients, excessive borders, and persistent visual noise.
- **Readable:** Prioritise comfortable reading, strong hierarchy, and accessible contrast.
- **Adaptable:** Use reusable components and semantic design tokens so the visual system can be changed later without rewriting feature logic.

The app should feel like a personal reading space rather than a content marketplace or social platform.

## 2. Design principles

### 2.1 Content first

- Book covers and titles should be the primary elements in the library.
- Reading content should occupy most of the reader screen.
- Keep controls hidden or compact when they are not needed.
- Avoid unnecessary cards around every item.

### 2.2 Progressive disclosure

- Show essential actions first.
- Put secondary actions in overflow menus, bottom sheets, or contextual toolbars.
- Avoid presenting every reader setting at once.
- Use clear labels for important actions; do not rely on unfamiliar icons alone.

### 2.3 Consistency over decoration

- Use a small set of spacing, typography, radius, and colour tokens.
- Reuse common buttons, list rows, dialogs, and empty states.
- Avoid one-off styling values in individual screens.
- Keep interaction patterns consistent across light and dark themes.

### 2.4 Redesign-friendly implementation

The first UI is a foundation, not a permanent visual identity.

- Keep design tokens separate from feature logic.
- Keep reusable UI components separate from screens.
- Keep domain models and repository code independent of widgets.
- Avoid hardcoding colours, dimensions, and text styles throughout the app.
- Prefer simple layouts that can be rearranged without changing data flows.
- Do not build a large custom design system before the product needs one.

## 3. Visual direction

<text color="secondary" size="sm">Reference direction: editorial, understated, spacious, and functional. Avoid highly decorative dashboard patterns.</text>

### 3.1 Light theme

<box border radius="lg" padding={3} gap={3} theme="light">
  <row align="center" justify="between">
    **Light theme direction**
    <badge color="secondary">Light</badge>
  </row>
  <box background="#FFFFFF" border={{size:1,color:"#E5E7EB"}} radius="md" padding={3} gap={2}>
    <row align="center" justify="between">
      <text color="#111827" weight="semibold">Library</text>
      <row gap={2}>
        <icon name="search" color="#4B5563"/>
        <icon name="plus" color="#4B5563"/>
      </row>
    </row>
    <text color="#6B7280" size="xs">Continue reading</text>
    <row gap={3}>
      <box background="#E8E3D8" radius="sm" width="48px" height="68px" align="center" justify="center">
        <icon name="book-open" color="#514B42" size="lg"/>
      </box>
      <box flex="1" gap={1} justify="center">
        <text color="#111827" weight="semibold">The Design of Everyday Things</text>
        <text color="#6B7280" size="xs">Don Norman</text>
        <box background="#E5E7EB" height="4px" radius="full">
          <box background="#30343B" width="42%" height="4px" radius="full"/>
        </box>
        <text color="#6B7280" size="xs">42% read</text>
      </box>
    </row>
    <divider color="#E5E7EB"/>
    <text color="#6B7280" size="xs">YOUR LIBRARY</text>
    <row gap={3}>
      <box background="#DCE6E2" radius="sm" width="48px" height="68px" align="center" justify="center">
        <icon name="book-open" color="#405B50"/>
      </box>
      <box flex="1" gap={1} justify="center">
        <text color="#111827" weight="medium">A Sample Publication</text>
        <text color="#6B7280" size="xs">EPUB · Author name</text>
      </box>
      <icon name="more-horizontal" color="#6B7280"/>
    </row>
  </box>
  <caption color="secondary">White canvas, near-black text, soft neutral dividers, and muted secondary text.</caption>
</box>

### 3.2 Dark theme

<box border radius="lg" padding={3} gap={3} theme="dark">
  <row align="center" justify="between">
    **Dark theme direction**
    <badge color="secondary">Dark</badge>
  </row>
  <box background="#17191C" border={{size:1,color:"#30343A"}} radius="md" padding={3} gap={2}>
    <row align="center" justify="between">
      <text color="#F4F4F5" weight="semibold">Library</text>
      <row gap={2}>
        <icon name="search" color="#A1A1AA"/>
        <icon name="plus" color="#A1A1AA"/>
      </row>
    </row>
    <text color="#A1A1AA" size="xs">Continue reading</text>
    <row gap={3}>
      <box background="#514B42" radius="sm" width="48px" height="68px" align="center" justify="center">
        <icon name="book-open" color="#F1EDE5" size="lg"/>
      </box>
      <box flex="1" gap={1} justify="center">
        <text color="#F4F4F5" weight="semibold">The Design of Everyday Things</text>
        <text color="#A1A1AA" size="xs">Don Norman</text>
        <box background="#3B3F45" height="4px" radius="full">
          <box background="#D4D4D8" width="42%" height="4px" radius="full"/>
        </box>
        <text color="#A1A1AA" size="xs">42% read</text>
      </box>
    </row>
    <divider color="#30343A"/>
    <text color="#A1A1AA" size="xs">YOUR LIBRARY</text>
    <row gap={3}>
      <box background="#405B50" radius="sm" width="48px" height="68px" align="center" justify="center">
        <icon name="book-open" color="#E4EEE8"/>
      </box>
      <box flex="1" gap={1} justify="center">
        <text color="#F4F4F5" weight="medium">A Sample Publication</text>
        <text color="#A1A1AA" size="xs">EPUB · Author name</text>
      </box>
      <icon name="more-horizontal" color="#A1A1AA"/>
    </row>
  </box>
  <caption color="secondary">Deep charcoal surfaces rather than pure black, soft white text, and subtle separators.</caption>
</box>

### 3.3 Colour tokens

Use semantic tokens rather than assigning raw colours directly inside feature widgets.

The palette is warm paper and ink, from the library design (Paper file, "01 Library" artboard, 11 Nov 2026), applied to the whole app. It replaces the earlier neutral grey palette; the illustrations in §3.1 and §3.2 show the original direction and are kept for history.

| Token | Light theme | Dark theme | Usage |
|---|---|---|---|
| `background` | `#F8F4EB` | `#1A1512` | Main app background (paper) |
| `surface` | `#EFEAE0` | `#241E1A` | Secondary surfaces, search field |
| `surfaceElevated` | `#FFFCF6` | `#2C2520` | Sheets, menus, dialogs, bottom navigation |
| `textPrimary` | `#2A211D` | `#F4EBDD` | Main text (ink) |
| `textSecondary` | `#6E665D` | `#B9AE9F` | Metadata and supporting text |
| `textTertiary` | `#7D746A` | `#958A7D` | Hints and low-emphasis labels |
| `border` | `#D7D0C2` | `#3D352F` | Dividers and outlines |
| `accent` | `#2A211D` | `#F4EBDD` | Primary action and selected states |
| `onAccent` | `#F8F4EB` | `#2A211D` | Text/icons on accent |
| `accentWarm` | `#CB795E` | `#D98B70` | Decorative only: the selected tab's pill (at 22%) and the filters-on badge |
| `success` | `#2F7350` | `#7CC79E` | Successful operations |
| `warning` | `#8C5A14` | `#E5B868` | Warnings |
| `danger` | `#A8372F` | `#EE8C80` | Destructive/error states |

Text tokens keep at least 4.5:1 on `background` (secondary is 5.1:1 in light), except `textTertiary`, which is for hints only. `accentWarm` never carries text or is the only cue for a state.

### 3.4 Reader page colours

The reader content surface may use a separate reading theme from the application theme.

Initial reader themes:

- **Light:** warm or neutral paper background with dark text.
- **Dark:** dark charcoal background with soft light text.
- **System:** follows the application/system theme where supported.
- **Sepia:** warm paper background (`#F4ECD8`) with brown text (`#5B4636`).
- **Twilight:** dim blue-grey background (`#2A2D36`) with warm grey text (`#CFCAC0`), softer than dark for low light.

Light and dark use the app's `background` and `textPrimary` tokens, so they took on the warm paper and ink with the palette change; sepia and twilight have fixed colours that do not change with the app theme. Every reading theme keeps text contrast of at least 7:1. Reading themes apply to EPUB only; the PDF engine draws pages as they are.

In reader settings, themes are shown as chips with a small swatch of the page and text colours, and a text label so colour is never the only cue.

Do not assume the app's dark theme must force every publication into dark reading mode. Provide a reader-specific theme preference if supported by the engine.

## 4. Typography

Use a restrained type scale with clear hierarchy.

Recommended starting point:

| Style | Size | Weight | Usage |
|---|---:|---|---|
| Display | 34 | Semibold | Tab screen titles (Library, Collections, …) |
| Heading 1 | 24 | Semibold | Screen title |
| Heading 2 | 20 | Semibold | Section title |
| Heading 3 | 16 | Semibold | Book title / dialog title |
| Body | 14–16 | Regular | Main UI content |
| Body small | 13 | Regular | Metadata and descriptions |
| Label | 12 | Medium | Small section labels |
| Caption | 11–12 | Regular | Supporting information |

Guidelines:

- Display, Heading 1 and Heading 2 use **Fraunces** (a serif); everything else uses **Inter**. Both are bundled in the app as variable fonts (`assets/fonts/`), under the SIL Open Font License, which is shown under Settings → Open-source licences. Nothing is fetched at run time.
- Fraunces' optical size follows the font size, so small titles get sturdier strokes. Display is tightened by −2% letter spacing.
- The drawn book covers (§8) also set their title in Fraunces.
- Use a dedicated typography token file.
- Support system text scaling in app UI.
- Keep metadata visibly secondary without making it too faint.
- Reader typography controls should be independent of application UI typography.

## 5. Spacing, shape, and elevation

### Spacing scale

Use a 4-point base spacing system.

| Token | Value |
|---|---:|
| `space2` | 2 |
| `space4` | 4 |
| `space8` | 8 |
| `space12` | 12 |
| `space16` | 16 |
| `space20` | 20 |
| `space24` | 24 |
| `space32` | 32 |
| `space40` | 40 |
| `space48` | 48 |

Use 16–24 px as the usual screen-edge spacing, adjusted for platform safe areas and device width. As built, `screenEdge` is 16, following the library design.

### Radius scale

| Token | Value | Usage |
|---|---:|---|
| `radiusSmall` | 6 | Compact controls |
| `radiusMedium` | 10 | Inputs and buttons |
| `radiusLarge` | 14 | Sheets and larger surfaces |
| `radiusFull` | 999 | Pills and circular controls |

Keep shadows minimal. Prefer surface contrast and subtle borders over floating cards and heavy elevation.

## 6. Layout and navigation

### 6.1 Primary navigation

Use a simple bottom navigation structure for the MVP:

1. **Library** — all imported publications and reading activity.
2. **Collections** — user-created groups of books.
3. **Saved** — what the user kept while reading, in sections:
   Bookmarks (saved reading locations), Quotes (saved passages) and
   Vocabulary (words saved with their meanings).
4. **Settings** — theme, reader defaults, backup, and app information.

The reader is opened from a book and is not a permanent bottom-navigation destination.

If early usability testing shows that four destinations feel excessive, simplify the navigation rather than preserving it for symmetry. Backup can live under Settings.

### 6.2 Navigation behaviour

- Preserve the user's library context when opening and closing a book.
- Use standard platform back behaviour.
- Keep destructive actions behind confirmation.
- Use bottom sheets for contextual actions that do not need a full screen.
- Use dialogs only for short decisions or confirmations.
- Avoid deeply nested navigation for simple tasks.

### 6.3 Responsive behaviour

- Support compact phones first.
- Use flexible layouts and safe-area insets.
- Avoid fixed widths for text-heavy regions.
- Keep primary actions reachable on larger phones.
- On tablets, allow more library columns and wider content margins without introducing a separate tablet design system for the MVP.

As built (29 Nov 2026):

- Text-heavy screens (settings, book details, edit book, the library list, the Saved lists, collections) and empty and error states keep to 640 points, centred, on wider screens (`ReadableWidth`). The list stays full width, so it scrolls from the margins and its scroll bar stays at the edge.
- Bottom sheets and dialogs are at most 640 points wide (Material 3's default).
- The library grid fits as many columns of about 110 points as the width allows, two to eight.
- In landscape, lists and the grid keep clear of a camera cutout at the side.

## 7. Core screens

The screen definitions below describe required content and behaviour, not pixel-perfect layouts. Keep the first implementation simple and use the design tokens and reusable components.

### 7.1 Library screen

**Purpose:** Let users find, resume, and manage imported publications.

**Primary content:**

- Screen title: Library.
- Search action/input.
- Import action.
- Continue reading section, shown only when there is a relevant in-progress book.
- Library list or grid.
- Sort and filter controls.
- Empty state when no books have been imported.

**Book item content:**

- Cover thumbnail, with a neutral fallback when unavailable.
- Title.
- Author, when available.
- Format label: EPUB or PDF.
- Reading status or progress, when available.
- Overflow action.

**Interactions:**

- Tap a book to open it.
- Tap Import to invoke the system document picker.
- Search by title and author.
- Sort by supported fields.
- Filter by reading status.
- Overflow menu: edit metadata if supported, add to collection, remove from library.

**As built (library redesign, 11 Nov 2026):**

- A large Fraunces "Library" title with a dark pill Import button (+) at the right. The other tabs use the same large title.
- One row of controls under it: a search icon at the left that opens into a search field (with a close button that clears it; it stays open while it holds a query), then sort and filter, and the list/grid switch at the right.
- The grid is the default layout; the user's choice is remembered. Columns fill the width at about 110 px or more each, at least two.
- Each grid cell is the book's cover (2:3), then a status line ("Not started", "43% read", "Reading", "Finished", or "File missing" in the warning colour) and a menu button. The title and author are on the cover; the whole cover is one button that announces the title, format, author and status.
- The list layout keeps its rows (small cover, title, format and author, status).
- The bottom navigation sits on `surfaceElevated` with drawn line icons; the selected tab has a soft `accentWarm` pill and every label stays in ink.

**Editing a book (as built, 12 Nov 2026):** "Edit details" in the book's menu and on its details screen opens a full-screen form with the title (required), one field per author with Add and Remove, and the language. Language is picked from a searchable list of common languages (English and native names, e.g. "Malayalam · മലയാളം") with "Not set"; it is stored as a language code. A more specific tag from the book (`en-US`) or one not in the list is shown and kept unless another language is picked. Save is enabled once something changed; leaving with unsaved changes asks "Discard changes?". Only these three fields change; the file, cover and reading data are untouched.

**Changing a cover (as built, 12 Nov 2026):** "Change cover" in the book's menu and under the authors on its details screen opens a sheet with "Choose an image" (the system photo picker, one image), "Use a page from the PDF" (PDF only, when the file is available), and "Remove custom cover" once a custom cover is set ("Go back to the title cover" for PDF, "Go back to the book’s own cover" for EPUB, which extracts it again from the file). The page chooser shows one drawn page at a time with previous/next buttons, "Page X of N", a slider for longer PDFs and "Use page N". Images over 32 MB are refused; covers are stored as PNG up to 1200 px on the longest side. A short progress dialog runs while the cover is written, then "Cover updated." or "Custom cover removed."; on any failure the old cover stays and the message says so. Password-protected PDFs explain that their pages cannot be used. Backups store whatever cover is current, so after a restore a custom cover counts as the book's own and cannot be removed.

**Keep minimal:**

- Do not show every metadata field in the library.
- Avoid a dashboard full of statistics.
- Do not show progress bars for books that have no meaningful progress value.

### 7.2 Import flow

**Purpose:** Add a publication to the local library.

**Flow:**

1. User taps Import.
2. System document picker opens.
3. User selects an EPUB or PDF.
4. App validates the file and copies it to app-private storage.
5. App extracts available metadata and cover.
6. App creates the library record.
7. Library updates and the new book becomes available.

**States:**

- Selecting.
- Importing.
- Processing metadata.
- Completed.
- Unsupported format.
- Invalid or corrupt file.
- Insufficient storage.
- Cancelled.
- Failed, with retry where appropriate.

**UX requirements:**

- Show progress for operations that take noticeable time.
- Prevent duplicate taps from starting overlapping imports of the same file.
- Do not block the whole app unnecessarily.
- Explain failures in plain language.
- Never delete or modify the original source file.

### 7.3 Reader screen — EPUB

**Purpose:** Provide a distraction-free reading experience.

**Default layout:**

- Publication content occupies the majority of the screen.
- A compact top bar appears when controls are visible.
- A compact bottom control area contains progress/navigation access.
- Controls can be shown or hidden with a tap, according to the reader engine's interaction model.
- The book opens with the controls hidden, so nothing covers the first
  lines of the page; a tap in the middle of the page shows them, with the
  page zoomed out (page overview, below).
- The status bar is hidden while reading and comes back with the
  controls (the user's request, 12 Nov 2026); the navigation gesture
  bar stays. The page keeps its size either way, so the book is not
  laid out again: it uses the status bar's strip, except where a camera
  cutout reaches down from the top, and when the status bar shows it
  sits over the top bar's area. Leaving the book brings it back.
- A dim footer under the page shows progress while reading (the user's
  request, 12 Nov 2026): "34% · Page 12 of 240" for PDF and "34% · Loc
  312 of 1,480" for EPUB, in the page's text colour at 45%, small
  (label size, not scaled with system text: the bottom bar shows the
  same, larger). EPUB uses Readium's location number, which stays with
  the text at any size (the user's choice over pages, which change with
  text size). Until the page or location is known, only the percentage
  shows. The app keeps a 28-point strip for it under the page, so it
  never covers text; it stays still while the page turns and fades out
  when the controls show, the page keeping its size.
- The bars take the reading theme's page and text colours (sepia,
  twilight and so on), and the status bar and gesture areas around the
  page use the page colour, so the screen reads as one surface. PDF keeps
  the app's colours, because PDF pages have no reading theme.

**Top controls:**

- Back.
- Book title, truncated when necessary.
- Table of contents.
- More/options menu.

**Bottom controls:**

- Current location or progress, where meaningful.
- Progress navigation control if supported: a slider across the whole
  publication that shows where it will open while dragging ("Page N of
  M" for PDF, a percentage for EPUB) and jumps once on release. It is
  hidden when the publication cannot be mapped.
- Access to bookmarks and reader settings.
- Search within the publication, where supported (EPUB): a sheet with a
  search field. The search runs on submit and lists the matches with
  the surrounding text (the match in bold) and the chapter, a match
  count, and "No matches" or a retryable error. Opening a match
  underlines it on the page.

**Secondary actions:**

- Add/remove bookmark.
- Search within publication.
- Reader appearance settings.
- Navigate to chapter.
- View publication details where needed.

**Text selection:**

- Use the reader engine's native selection behaviour.
- Offer highlight and note actions only when supported.
- Keep selection actions contextual rather than permanently visible.

**Turning pages (EPUB and PDF, paginated layouts; as built, phases E1 and E3):**

- A sideways swipe or flick turns the page: towards the left for the
  next page, towards the right for the previous one.
- A tap near the left or right side turns back or forward and hides the
  controls. The strips are the engine's own for EPUB (30% of the width
  at each side, at least 80 points) and 70 points for PDF. Because the
  app takes these taps, links and highlights inside the strips cannot
  be tapped (the user's choice, 12 Nov 2026); the middle of the page
  works as before, and a tap there shows or hides the controls.
- The app animates the turn itself: it lays a picture of the page over
  the reader, lets the engine turn underneath, and slides the picture
  out as the new page slides in, once the engine reports the new page.
  The bottom bar's arrows turn the same way.
- A sideways drag moves the page with the finger (phase E3), in reading
  mode and in the page overview. Let go past a quarter of the width, or
  with a quick flick towards the turn, and the page finishes turning;
  otherwise it slides back. While the finger is down, the incoming page
  is a picture of it when one is known (a PDF page, or an EPUB page seen
  in this session) and a blank page in the reading colours otherwise.
  PDF pages either side of the one shown are drawn ahead, so a tap or
  drag shows the right page under the turn at once.
  A drag that starts while a page is still turning turns the page once
  that turn ends, if let go far enough.
- EPUB: only a drag that starts moving within a quarter of a second
  turns the page, so a finger held still still selects text. While text
  is selected, drags and taps go to the selection; the next tap ends it.
- Scrolling layouts move with the engine and are not animated, and with
  system animations turned off the engine turns on its own.
- "Page turn animation" (phase E6) chooses how the page moves: Slide
  (the default), Cover, Curl or None. One setting for EPUB and PDF,
  shown in the reading settings under "Page turning" when it is set to
  Pages, and backed up. None replaces the page without moving it, once
  the new page is ready; a drag then turns the page when let go, as a
  swipe. The page overview slides its cards whatever is chosen.
- Cover (phase E4): going forward, the page slides off over the next one, which
  stays still; going back, the previous page slides in over the current
  one. The moving page casts a soft shadow on the page below (the page's
  text colour, faint, on light pages; a deeper shade of the page on dark
  ones). It follows the finger the same way. The page overview always
  slides its cards.
- Page curl (phase E5):
  going forward, the page rolls up from its right edge and away,
  showing its back (the paper, with the print showing through faintly),
  shaded along the roll and casting a soft shadow on the next page.
  Going back, the previous page unrolls over the current one. A PDF
  page (drawn ahead) unrolls at once; otherwise it needs a picture of
  that page, so a tap waits until the engine shows it, and a drag
  unrolls plain paper until then. It follows the finger the same
  way. The page overview always slides its cards. Where the curl cannot
  be drawn, Cover is used instead.

**Page overview (EPUB and PDF, paginated layouts; as built, phase E2):**

- The controls and the overview come together: a tap in the middle of
  the page zooms it out to a card between the top and bottom bars, with
  the pages before and after it at the sides; a tap on the card zooms
  back in and hides the bars. Scrolling layouts show the bars over the
  page as before.
- A swipe or a tap on a side card moves one page; the cards slide at
  once and the middle card becomes the live page when the engine has
  turned. Links and highlights cannot be tapped in the overview.
- PDF side cards show the real pages, drawn by Android's PDF renderer
  (the same drawing as "Use a page from the PDF") through the PDF theme's
  colour filter. EPUB side cards show pages seen earlier in this
  session (small pictures kept in memory only); pages not seen yet are
  blank cards in the page colour, because the engine draws only the
  page it shows.
- While the scrubber is dragged, the middle card shows where it would
  open: the PDF page, or the percentage on a blank EPUB page. Once the
  place has changed, a pin above the slider, at the place where the
  overview opened, goes back there ("Back to page 12 of 40").
- Colours: cards in the page colour on a slightly darker (or, on dark
  pages, lighter) surround, with a thin edge.

**Reader controls should not:**

- Permanently occupy large portions of the reading area.
- Add decorative cards around publication content.
- Recreate text rendering outside the reader engine.
- Assume every EPUB has identical layout or pagination.

### 7.4 Reader screen — PDF

Use the same overall reader shell as EPUB where possible, but adapt controls to PDF behaviour.

**Controls may include:**

- Back.
- Document title.
- Page position.
- Page navigation.
- Search, if supported.
- Zoom or fit controls, if supported.
- Bookmark.
- More/options menu.

Do not show EPUB-only controls such as chapter typography settings on PDF unless the engine supports an equivalent behaviour.

The settings button shows a text icon ("Tt") for EPUB and a tune icon for
PDF, whose settings are about pages rather than text.

### 7.5 Table of contents

**Purpose:** Navigate within a publication.

- Present a clear hierarchical list where the publication provides nested sections.
- Highlight the current section when the engine provides reliable location data.
  As built: the engine reports the current chapter by title, so the first
  entry with that title is marked (bold, a tinted row and "Reading") and
  scrolled into view.
- Tapping a section navigates to that location and closes the TOC surface.
- Handle publications with no usable TOC with a clear empty state.

Use a bottom sheet or side panel depending on platform space and reader-engine integration. Do not build a complex custom navigation tree for the MVP.

### 7.6 Reader settings

**Purpose:** Adjust the reading experience without cluttering the reader.

For EPUB, show only options supported by the engine, such as:

- Reader theme.
- Font size.
- Font family, if supported.
- Line spacing.
- Margins: "Side margins" (a percentage of the engine's default) and,
  separately, "Top and bottom margins" ("None" up to 64, in steps of 8).
  Top and bottom margins are space the app leaves above and below the
  page in the page colour, because the engine has no such setting
  (added 12 Nov 2026 after user feedback). Changing either reflows the
  book once, when the slider is released. Known limitation: because top
  and bottom margins resize the engine's view, the engine re-paginates
  from its saved place and can land one page later (emulator, 12 Nov
  2026); jumping back to the saved place afterwards lands on the same
  page, so the app does not try.
- Text alignment, if supported.

For both formats:

- Page turn animation: Slide, Cover, Curl or None, shown when pages
  turn (not when scrolling); see §7.3, turning pages.

For both formats, where the platform allows it (Android; iOS deferred):

- Brightness: a slider for the screen brightness while reading and a
  "Match system brightness" switch, on by default. The slider changes
  the screen as it is dragged and turns the switch off. The level
  applies only while a book is open; elsewhere the system decides. It
  is remembered on this device and not backed up. While the system
  decides, the slider is shown muted and its value reads "Auto";
  otherwise the chosen percentage is shown.

For PDF, show only supported viewing options, such as:

- Theme: Light (the pages as published) or Dark (added 12 Nov 2026).
  Dark recolours the engine's view in the app, so the page, the area
  around it and the reader bars turn black. Under Dark, "Pictures in
  this book" offers "Invert all" (every colour inverted) and "Keep
  colours" (lightness inverted, hues kept: pictures keep their colours
  but their light and dark parts swap), with a one-line explanation of
  the selected one. Text and pictures cannot be told apart on a rendered
  page, so no option leaves pictures untouched. The theme applies to all
  PDFs; the picture choice is saved with each book.
- Crop margins (added 27 Nov 2026; Pages layout only, on by default,
  hidden where the app cannot draw PDF pages): "Trims the blank border
  around the text, so it fills the screen." The page is shown cropped
  to its print, the same size on every page and never cutting print
  off (READER_ENGINE_SPECIFICATION.md §8.4). While it is on, Page fit is
  hidden, since a cropped page is always shown whole. Known limitation,
  accepted for now: links in the PDF do nothing while it is on.
- Page fit mode.
- Zoom: no controls; a pinch zooms the page. With margins cropped the
  zoom is the app's: up to 5 times, sharp once the page is still, moved
  with one finger while zoomed in (page turns are off then), and reset
  on the next page, the overview or a pinch back to normal size.
- Page layout options, if supported.

**UX requirements:**

- The settings sheet opens at half height over the undimmed page, so a
  change can be seen while choosing; it can be dragged up for the rest.
- Group related settings.
- Use sliders for continuous values and clear selectable rows for discrete options.
- Apply changes promptly where supported.
- Persist settings according to the product rule: global defaults and per-book preferences must have an explicit source of truth.
- Include a reset-to-default action.

### 7.7 Bookmarks screen

**Purpose:** Find and revisit saved locations.

Each bookmark row should show:

- Book title.
- Chapter/title or page information where available.
- Optional user label or short excerpt, if supported and privacy-appropriate.
- Date created, only if useful.

Interactions:

- Tap to open the book at the saved location.
- Delete through an overflow action or swipe action with undo where feasible.
- Group by book or sort by recently added.

Empty state should explain how to create a bookmark while reading.

Bookmarks are the first section of the **Saved** tab (§6.1), beside
Quotes and Vocabulary.

#### PDF selection

Added 28 Nov 2026; Android 15 and later, Pages layout only (the app
draws the page, whole or with margins cropped). Hidden where the PDF's
text cannot be read: before Android 15, in the Scroll layout, and on
pages without text (scans), where a long press does nothing.

- A long press selects the word under the finger, with a light haptic
  tick. Selected text is shaded in the warm accent (`accentWarm`, 30%),
  which shows on light and dark pages; a round handle in the same colour
  hangs below each end. Moving the finger before lifting it, or dragging
  a handle, extends the selection a whole word at a time. Handles keep
  their size when the page is zoomed in.
- The selection menu (the system's text toolbar, above the selection)
  offers **Look up**, **Save quote** and **Copy**: no highlights or
  notes for PDF. It hides while a handle is dragged.
- Look up opens the look-up sheet; a saved word keeps the sentence
  around it when it can be found. Save quote confirms "Quote saved.";
  Copy confirms "Copied." Each clears the selection.
- Quotes and words from a PDF are placed at their page; Open in book
  opens that page.
- While text is selected, swipes and side taps do not turn the page and
  one finger does not move a zoomed page; a tap anywhere on the page
  clears the selection instead of showing the controls.

#### Look up

Selecting text in an EPUB, or in a PDF (PDF selection above), offers
**Look up** first in the selection menu. A sheet opens over the page (about half height, draggable) with
the word as printed in the dictionary in the reading serif, then its
meanings grouped by word class (*noun*, *verb*, *adjective*, *adverb*)
in the order they first appear, most common first. Each meaning is
numbered and shows its definition, an example in quotes and italics
when there is one, and "Also: …" with words of the same meaning. A word
that is a form of others shows each ("better": better, good, well). The
sheet ends with "From Open English WordNet".

Beside each word shown is a save button ("Save to vocabulary"). It
saves that word with all its meanings, the sentence it was selected in
and its place in the book; it then shows as saved ("Remove from
vocabulary", accent colour), and tapping it again removes the word. A
word already saved shows as saved when it is looked up again. If the
change fails, the button turns into an error icon ("The vocabulary
could not be changed. Try again") that retries; a snackbar would be
hidden behind the sheet.

States: loading ("Looking up" for screen readers); "No definition found"
with "It covers English words only."; "Select a word" when the
selection is longer than a short phrase; "The dictionary could not be
opened" with Try again. Settings → About credits the dictionary.

#### Quotes

**Purpose:** Re-read passages saved while reading. In an EPUB or a PDF,
select text and choose **Save quote** in the selection menu; the reader
confirms with "Quote saved." The passage is not marked in the text.

Each quote row shows the passage in the reading serif (up to six lines)
and, below it, the book title, chapter or page, and the date saved.
Rows are newest first.

Tapping a quote opens a sheet with the whole passage (selectable) and
three actions:

- **Open in book** opens the reader at the quote's place. When the
  book's file is missing it reads **Book details** instead and opens
  the book's details.
- **Copy** copies the passage and confirms "Quote copied."
- **Delete** deletes it with an Undo snackbar.

The empty state explains how to save a quote while reading.

#### Vocabulary

**Purpose:** Learn words saved from the look-up sheet.

Each row shows the word in the reading serif, its first meaning (up to
two lines) and, below it, the book title, chapter or page, and the date
saved. A word whose book was removed keeps the title, shown as
"Title (removed)". Rows are newest first.

Tapping a word opens a sheet with the word, the sentence it was found
in (selectable, in quotes and italics), its source line, and all its
meanings laid out as in the look-up sheet. Actions:

- **Open in book** opens the reader at the word's place (or at the
  saved reading position when that place cannot be read). When the
  book's file is missing it reads **Book details** instead. When the
  book was removed there is no book action.
- **Delete** deletes the word with an Undo snackbar.

The empty state explains how to save a word: select it while reading,
choose Look up, then save it.

### 7.8 Collections screen

**Purpose:** Organise publications into user-created groups.

- Show collection name and book count.
- Provide a clear create action.
- Allow rename and delete.
- Allow adding/removing books.
- Deleting a collection must not delete its books.
- An empty collection should have a simple empty state.

Do not introduce complex nested folders or tags in the MVP.

As built:

- **Collections tab:** rows show the name and "N books", ordered by name; a
  row's overflow menu has Rename and Delete. The app bar and the empty state
  both offer **New collection**, which asks for a name (required, trimmed,
  up to 80 characters; duplicates are allowed).
- **Collection screen:** opened by tapping a row. The title is the collection
  name; the app bar has **Add books** and an overflow with Rename and Delete.
  Books are listed with the library row component, in the order they were
  added. The empty state offers Add books.
- **Add books** opens a tall sheet with a search field (title or author) and
  a checkbox per library book.
- **Book actions** gain **Add to collection…**, a sheet with a checkbox per
  collection (a book can be in several) and a New collection row that also
  adds the book. On a collection screen they also offer **Remove from this
  collection**, confirmed by a snackbar with Undo rather than a dialog,
  because the book stays in the library.
- Deleting a collection asks for confirmation and states that its books stay
  in the library. Membership changes save immediately.

### 7.9 Annotations screen

**Purpose:** Review highlights and notes created in EPUB publications.

Each annotation item may show:

- Book title.
- Selected text or short excerpt, if available.
- Note preview, if one exists.
- Highlight colour/style indicator.
- Location/chapter information where available.

Interactions:

- Tap to navigate to the annotation.
- Edit or delete a note where supported.
- Filter by book if useful.

Do not imply that annotations are supported for PDF unless the implemented reader engine explicitly supports the required behaviour.

### 7.10 Settings screen

Keep the settings screen short and grouped.

Suggested sections:

**Appearance**
- Theme: System / Light / Dark.

**Reading**
- Default reader theme.
- Default reading preferences.
- Progress or reading behaviour options, if exposed.

**Library**
- Default sort order.
- Default library layout, if the app offers more than one.

**Data**
- Create full backup.
- Create library-only backup.
- Restore backup.
- Storage usage, if reliable.

**About**
- App version.
- Open-source licences or acknowledgements where applicable.

As built, About shows the version and build number, a one-line privacy
note (offline, no accounts, data stays on the device unless a backup is
saved), and "Open-source licences", which opens Flutter's licence page.

Do not add account, cloud sync, subscription, or notification settings to the MVP.

### 7.11 Backup and restore screens

**Purpose:** Let users protect and recover local library data.

**Backup flow:**

1. Choose Full backup or Library-only backup.
2. Explain what each option includes.
3. Create the archive.
4. Let the user save/share it through the system destination picker.
5. Confirm completion and show the archive location/name when available.

**Restore flow:**

1. Select a `.readerbackup` file.
2. Validate the archive.
3. Show a concise summary of what will be restored.
4. Explain conflicts or replacement behaviour before proceeding.
5. Ask for confirmation before destructive replacement.
6. Restore with progress feedback.
7. Show completed, partial, or failed status with recovery guidance.

Never imply that a library-only backup contains the publication files.

## 8. Reusable UI components

Build only the reusable components needed by the first screens. Keep them generic and style them through tokens.

Suggested initial components:

| Component | Responsibility |
|---|---|
| `AppScaffold` | Shared safe-area and page layout |
| `AppTopBar` | Consistent screen title and actions |
| `PrimaryButton` | Main action |
| `IconButton` | Standard icon action with accessible label |
| `SearchField` | Library and in-publication search entry |
| `BookListItem` | Compact book row |
| `BookCover` | The publication's cover image or a drawn cover, shaped as a book (see below) |
| `SectionHeader` | Section title and optional action |
| `EmptyState` | Empty library/collection/bookmark states |
| `ErrorState` | Recoverable error presentation |
| `LoadingIndicator` | Consistent loading feedback |
| `AppBottomSheet` | Standard contextual sheet |
| `AppDialog` | Short confirmation and decision dialogs |
| `ProgressIndicator` | Reading/import/backup progress where relevant |

`BookCover`, as built: rounded corners (5), a darker spine on the left, and a soft shadow. Without a cover image it draws one in one of six cloth colours (butter, linen, ink, moss, umber, slate), picked from the book's id so a book always gets the same colour. When it is 80 px wide or more it shows the title (Fraunces), the first author and, for PDF, a small "PDF" tag; smaller covers are plain. Cover text keeps its size under large system text because the title is shown and announced elsewhere.

Avoid building a generic component for every small layout. Extract components when they are reused or have a meaningful interaction contract.

## 9. Design system implementation in Flutter

Keep design values centralised and semantic.

Suggested structure:

```text
lib/
├── app/
│   └── theme/
│       ├── app_theme.dart
│       ├── app_color_tokens.dart
│       ├── app_text_tokens.dart
│       ├── app_spacing_tokens.dart
│       ├── app_radius_tokens.dart
│       └── app_component_themes.dart
│
└── core/
    └── widgets/
        ├── app_scaffold.dart
        ├── app_top_bar.dart
        ├── app_button.dart
        ├── app_icon_button.dart
        ├── app_empty_state.dart
        └── app_error_state.dart
```

Implementation rules:

- Use Flutter `ThemeData` and `ColorScheme` for app-wide theming.
- Define semantic colour names such as `background`, `surface`, `textPrimary`, and `border`.
- Use theme-aware text styles rather than hardcoded colours.
- Use spacing and radius constants for repeated values.
- Prefer theme extensions only where Flutter's standard theme properties are insufficient.
- Avoid a separate styling framework unless a real need emerges.
- Ensure all shared components render correctly in both themes.
- Keep publication rendering/theme configuration separate from app chrome styling.

A future redesign should mostly require changes to tokens, component themes, and presentation widgets—not repositories, domain entities, or database code.

## 10. Interaction and feedback

### General interaction

- Use standard tap targets and platform gestures.
- Provide visible feedback after important actions.
- Use undo for reversible destructive list actions where practical.
- Use confirmation for irreversible deletion or restore replacement.
- Preserve scroll position when navigating back to the library.
- Avoid unnecessary animations.

### Motion

Keep motion subtle and functional:

- Short fades for lightweight state transitions.
- Standard platform navigation transitions.
- Small progress transitions where they improve comprehension.
- No decorative animated backgrounds. Page turns are animated by the app
  (§7.3, turning pages; the user's request, 12 Nov 2026).
- Respect system reduced-motion preferences where applicable.

### Haptics

Use haptic feedback sparingly for meaningful actions only. Do not make haptics required for understanding an interaction.

## 11. UI states and error handling

Every data-driven screen should account for relevant states:

| State | Expected behaviour |
|---|---|
| Loading | Show a restrained progress indicator or skeleton only when useful |
| Empty | Explain what is missing and provide one clear next action |
| Success | Show the content and a subtle confirmation for completed actions |
| Error | Explain what failed and offer a recovery action where possible |
| Unavailable file | Identify the missing publication and offer remove/relink if supported |
| Offline | Core local functionality remains available; avoid irrelevant network error messaging |
| Processing | Show progress and prevent unsafe duplicate actions |
| Cancelled | Return to a stable state without leaving partial data |

Error messages should be specific and actionable. Avoid displaying raw exceptions, stack traces, or plugin error text to users.

## 12. Accessibility

- Support TalkBack and VoiceOver for core navigation and actions.
- Give icon-only buttons meaningful semantic labels.
- Maintain logical focus order.
- Support system text scaling.
- Maintain sufficient contrast in both themes.
- Do not use colour alone to communicate reading status or errors.
- Ensure controls have comfortable touch targets.
- Announce import, backup, and restore progress/status changes accessibly.
- Test reader controls with assistive technology in addition to app chrome.

**As checked (28 Nov 2026).** Widget tests run Flutter's Android
guidelines (`test/support/accessibility.dart`) on the library (grid and
list), book details, collections, Saved (bookmarks, quotes, vocabulary),
the look-up and word sheets, the highlight editor, edit book, the cover
page chooser, settings, reading settings and the reader's controls in
the light, sepia and dark themes:

- Every touch target is at least 48×48 points. The library grid's
  "More actions" button and the highlight colours were raised to 48
  (the grid's status row is 48 points tall); the colours keep their
  40-point circles inside a 48-point touch area.
- Every touch target has a spoken name. A library or collection row
  reads as one item (title, format and author, status) that opens the
  book, with "More actions for <title>" beside it. The page overview's
  background is hidden from screen readers, which use its Previous
  page, Back to reading and Next page buttons instead.
- Text contrast meets 4.5:1 (3:1 for large text) on those screens.
- Spinners have spoken labels ("Drawing page" in the cover page
  chooser); the cover progress dialog is announced when it appears.
- Selectable text is exempt from the size check: its long press (to
  select) is not a button.
- Known gap: PDF text is selected with a long press and handles, which
  screen readers cannot do; EPUB selection is the engine's own.

## 13. Platform behaviour

Use shared UI where possible, but respect native platform behaviour.

- Use the system document picker for importing and selecting backup files.
- Respect Android and iOS safe areas, status bars, and system navigation.
- Use platform-appropriate back behaviour.
- Validate bottom-sheet, dialog, and keyboard behaviour on both platforms.
- Do not assume Android document URI behaviour matches iOS file-provider behaviour.
- Avoid platform-specific visual divergence unless it improves usability or is required by the native reader engine.

## 14. MVP design priorities

Implement in this order:

| Priority | Screen/area | Why |
|---|---|---|
| P0 | Library | Main entry point and book discovery |
| P0 | Import flow | Required to populate the app |
| P0 | EPUB reader shell | Core product experience |
| P0 | PDF reader shell | Core supported format |
| P0 | Reader controls and progress | Reading continuity |
| P1 | Reader settings | Reading comfort |
| P1 | Bookmarks | Core reading utility |
| P1 | Collections | Library organisation |
| P1 | Backup/restore | Data protection |
| P2 | Annotations list | Easier review of highlights and notes |
| P2 | Additional library layouts | Only if user testing demonstrates value |

The reader-engine technical spike must precede full reader UI implementation. This specification does not override native engine limitations.

## 15. What not to design yet

To keep the UI easy to redo, avoid premature design commitments:

- No elaborate branding system.
- No custom illustration system.
- No complex animation language.
- No highly customised navigation patterns.
- No extensive component library before reuse is proven.
- No advanced dashboard or reading analytics.
- No decorative cards around every section.
- No fixed visual dependence on a single accent colour.
- No custom EPUB/PDF rendering UI that duplicates engine responsibilities.

Use neutral defaults and refine the visual identity after the core reading experience is validated.

## 16. Usability validation

Before polishing, test the basic information architecture and flows with a small set of representative users.

Ask users to complete these tasks without guidance:

1. Import an EPUB.
2. Find a book in the library.
3. Open it and hide/show reader controls.
4. Find a chapter using the table of contents.
5. Change the reading theme or text size.
6. Add a bookmark and return to it.
7. Import and open a PDF.
8. Create a backup and identify what it contains.
9. Find the restore action in Settings.

Observe task completion, hesitation, errors, and whether labels match user expectations. Prioritise issues that block reading or data protection over cosmetic preferences.

## 17. Definition of done

A screen or interaction is ready when:

- It fulfils the relevant product requirement.
- It uses shared semantic design tokens.
- It works in light and dark themes.
- Loading, empty, error, and success states are handled where relevant.
- Important actions have accessible labels and feedback.
- It behaves correctly on Android.
- iOS behaviour is validated or tracked as remaining work.
- It does not introduce business logic into presentation widgets.
- It can be visually revised without changing domain or data-layer code.
- Widget or integration tests cover important behaviour.

---

## Appendix A — Initial visual checklist

Use this as a lightweight review checklist during implementation:

- [ ] Light theme uses a warm paper canvas, not pure white.
- [ ] Dark theme uses deep warm brown-black rather than harsh pure black everywhere.
- [ ] Text hierarchy is clear and restrained.
- [ ] Primary actions are visually obvious without being oversized.
- [ ] Secondary actions are quiet and discoverable.
- [ ] Book covers are consistent in size and have fallbacks.
- [ ] Library is easy to scan.
- [ ] Reader content receives the majority of screen space.
- [ ] Borders and shadows are subtle.
- [ ] No unnecessary gradients or decorative cards.
- [ ] Both themes maintain readable contrast.
- [ ] UI values are tokenised and not scattered through feature code.

## Appendix B — Design direction in one sentence

**A quiet, modern reading space with a simple library, an unobtrusive reader, neutral light and dark themes, and a presentation layer that can be redesigned without disturbing the app's underlying architecture.**
