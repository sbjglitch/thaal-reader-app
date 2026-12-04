# Remove a book: components and tokens

Which Reado design-system parts the "Remove a book" flow uses, state by state,
so the HTML previews can be built without inventing anything.

- **Flow, states and copy:** `docs/ux/remove-book.md`. This file never repeats
  copy; it points at the copy table rows there (#1–#38 as of 2026-12-03; rows
  26–28 are state D-M, Book details with the file missing).
- **Figma:** file `evLCRS3UEMsBHEVqAMKoX4`, checked live on 2026-12-03.
  Node IDs below are from that check.
- **User decisions (2026-12-03), treated as final here:** the destructive button
  says "Remove book"; the collections line is always shown; no backup hint;
  after removing from Details, people land on the Library tab.
- **User decisions on this spec (2026-12-03), recorded in §7.1:** dialog
  buttons side by side at normal text size (Q1); "File missing" uses the danger
  colours, so P1 and P2 are approved (Q2); Dialog gets `Show divider`, so P3 is
  approved (Q3); Details has no main action when the file is missing (Q4).
  Also decided that day: Light `accent/fill` becomes `#C2410C`; removal from
  Settings (FR-SET-03) is out for now; the Tab bar active-state cue is left
  for later (Q10 stays open). The UX file's decisions 5–7 are the same
  decisions as Q1, Q2 and Q4 (mapping in §7.1).
- **Status:** specification. Proposals marked **approved for preview — not yet
  in Figma** are to be built in the HTML previews now; the user still has to
  add them to Figma. Other proposals still need the user's yes. Open questions
  are in §7.2.

Token names are the Figma variable names (`bg/surface`, `space/16`).
`design/ui/_shared/tokens.css` (created by the UI designer) mirrors them as CSS
custom properties with the slash turned into a hyphen (`--bg-surface`,
`--space-16`); tokens not yet in Figma are commented there as proposed. Values Figma draws off-scale or unbound
are marked *off-scale*: copy them as the component draws them, as a
component-local custom property with a comment pointing at the Figma node, not
as a new global token.

---

## 1. Parts used

| Part | Figma node | Used for |
|---|---|---|
| Dialog | `111:135` (`Actions=Row` `111:100`, `Actions=Stacked` `111:114`) | C1, C2 |
| Button | `107:61` (`Style=Danger` `107:35`, `Style=Secondary` `107:22`, `Style=Primary` `107:9`) | Dialog actions, Empty state action, Details bottom bar |
| Snackbar | `111:137` | S, S2–S4, E1, E2 |
| Bottom sheet | `111:68` | Book menu (entry A) |
| Sheet header | `111:60` | Book menu header |
| List row | `109:58` (`Tone=Default` `109:46`, `Tone=Danger` `109:52`) | Book menu actions |
| Text button | `156:657` (`Tone=Danger` `156:653`, `Tone=Accent` `156:649`) | Details "Remove from library", "Change cover" |
| App bar | `156:613` | Book details, collection screen |
| Detail row | `156:645` | Book details facts |
| Status chip | `108:59` | Book list item status; File missing via `Tone=Danger` (P1, **approved for preview — not yet in Figma**) |
| Book grid tile | `140:606` | Library grid; File missing via `State=File missing` (P2, **approved for preview — not yet in Figma**) |
| Book list item | `132:295` | Library list view, collection screen |
| Book cover tile | `215:1509` | Library "Reading now" shelf (the UX spec's "Continue reading card") |
| Empty state | `111:141` | S2, S3, S4 |
| Home header | `138:591` | Library |
| Section header | `138:608` | Library sections |
| Tab bar | `109:23`, Tab item `109:22` | Library, Collections screens |
| Status bar | `138:573` | Every screen |
| Icon button | `107:76` (`Style=Plain`) | Back, Edit, More, Close |
| Icons | `Icon/Delete02` `106:67`, `Icon/InformationCircle` `106:117`, `Icon/PencilEdit02` `106:153`, `Icon/Image01` `106:110`, `Icon/Library` `106:137`, `Icon/MoreHorizontal` `106:142`, `Icon/ArrowLeft01` `106:28`, `Icon/Cancel01` `106:54`, `Icon/BookOpen01` `106:42`, `Icon/Search01` `106:170`, `Icon/Book02` `106:36`, `Icon/PlusSign` `106:158` | As listed per state |
| Base screens | Book details `159:479`, Library — Home `141:9`, Library — Empty `141:175`, Library — Home (Dark) `161:912` | Backgrounds for every state |

Not in Figma and composed here: the collection screen (G6), the Library with
a search or filter on (G5), the Details screen with the file missing (G1).

---

## 2. Shared building blocks

Specified once; the state maps in §3 refer back to them.

### 2.1 Confirm dialog (C1, C2)

**Component:** Dialog `111:135`. The Dialog's buttons are exposed, so set
their style and label on the instance.

| Region | Component / variant | Properties | Tokens |
|---|---|---|---|
| Scrim | none (full-screen layer under the dialog, over everything including the Tab bar or Bottom bar) | — | `scrim/dialog` (Light `#111113` at 45%, Dark `#000000` at 60%) |
| Container | Dialog, `Actions=Row` at default text size (decided 2026-12-03, Q1); `Actions=Stacked` at large text (G3) | `Show divider` off when everything fits, on when the content scrolls (P3, **approved for preview — not yet in Figma**; line `border/strong`) | `bg/surface`, 1 px `border/default`, `radius/xl`, `Shadow/Dialog`. Width = screen − 2 × `space/20` (362 at 402); at most 640 (UI/UX spec §6.3, as built). Centred vertically. Padding: `Row` draws 16 (unbound, Open question Q5); `Stacked` uses `space/24`. Gap between title, body and actions: 10 (*off-scale*, from `111:100`). |
| Title | Dialog title text | Copy #6 | `UI/heading/Heading`, `text/primary` |
| Body | Dialog body text | C1: copy #7 or #8, then #9, then #10. C2: #11 or #12, then #13, then #9. | `UI/Body/Body`, `text/primary`. Paragraphs are separate paragraphs, `space/12` apart (usage note **Proposal P4**). The title in the body is never truncated. |
| Actions | Actions row of the Dialog | `Row`: top padding 12, gap 8 (both unbound). `Stacked`: top padding 12, gap 16. | — |
| Dismiss button | Button `Style=Secondary, State=Default` | Label copy #15 "Cancel"; `Show icon` off | `bg/soft`, `UI/Button`, `text/primary`, `radius/lg`, height 48 |
| Destructive button | Button `Style=Danger, State=Default` | Label copy #14 "Remove book"; `Show icon` off | `danger/fill`, `UI/Button`, `text/on-accent`, `radius/lg`, height 48 |

**Button order:**

- `Actions=Row`: Cancel on the left, Remove book on the right. Both fill half
  the row. This is the Dialog's own Row layout and the platform order.
- `Actions=Stacked`: Remove book on top, Cancel below, both full width. This is
  the Dialog's own Stacked layout (action above Close) and the G-DetailsRemove
  board's order. Only when the labels don't fit side by side (large text, G3):
  the board's stacked layout at normal text size is superseded by the user's
  decision of 2026-12-03 (Q1).

**Format and file:** the dialog shell never changes. Only the body text changes
(EPUB or PDF, file present or missing).

### 2.2 Book menu (entry A)

| Region | Component / variant | Properties | Tokens |
|---|---|---|---|
| Scrim | none (full-screen layer, covers the Tab bar) | — | `scrim/sheet` (Light `#111113` at 35%, Dark `#000000` at 50%) |
| Sheet | Bottom sheet `111:68` | Content frame filled with the rows below | `bg/surface`, `radius/3xl` top corners, no shadow; handle `border/strong` 36 × 5 (as drawn); bottom padding 34 for the home indicator (as drawn) |
| Header | Sheet header `111:60` | Title = copy #2 `{title}`, at most 2 lines then "…"; `Show subtitle` off; `Show close` on (Icon button label "Close") | `UI/heading/sm`, `text/primary` |
| Row: Details | List row `Tone=Default` | Title "Details"; `Show subtitle` off; icon `Icon/InformationCircle` | `UI/Body/md`, `text/primary`; row min height 56, `space/24` sides, `space/16` icon gap |
| Row: Edit details | List row `Tone=Default` | icon `Icon/PencilEdit02` | as above |
| Row: Change cover | List row `Tone=Default` | icon `Icon/Image01` | as above |
| Row: Add to collection… | List row `Tone=Default` | icon `Icon/Library` (the Collections tab's icon) | as above |
| Row: Remove from this collection (collection screen only, copy #4) | List row `Tone=Default` | icon: **none fits in the icon set, see G4** | as above |
| Row: Remove from library (copy #3, always last) | List row `Tone=Danger` | icon `Icon/Delete02` | `UI/Body/md`, label and icon `danger/text` |

No divider under the header (the Figma Bottom sheet has none; the shipped app
draws one, see §6). At large text the rows keep their 56 minimum and the sheet
content scrolls.

### 2.3 Snackbar

| Region | Component / variant | Properties | Tokens |
|---|---|---|---|
| Snackbar | Snackbar `111:137` | `Show action` **off** in every state of this flow (no Undo: removal cannot be undone). Message = copy #16, #17 or #18. At most 2 lines, then "…" (UX §5 S). | `inverse/bg`, `radius/lg`, `Shadow/Floating`; message `UI/Body/Body`, `inverse/text`; min height 48; padding 16 left, 8 right, 4 top and bottom (unbound) |
| Placement | — | Horizontal inset `space/16` (370 wide at 402). Bottom: `space/16` above the Tab bar on Library and collection screens; `space/16` above the Bottom bar on Book details; `space/16` above the bottom safe area where neither is shown. | — |

### 2.4 Book details screen (base for entry B)

Copy the Book details screen `159:479`, with one fix (G3, bottom padding).

| Region | Component / variant | Properties | Tokens |
|---|---|---|---|
| Page | — | — | `bg/page` |
| Status bar | Status bar `138:573` | — | follows `text/primary` |
| App bar | App bar `156:613` | `Show title` off; Back = Icon button Plain `Icon/ArrowLeft01`, label "Back" (copy #20); `Show action 1` on = `Icon/PencilEdit02`, label "Edit details" (copy #21); `Show action 2` off | `space/4` top, `space/16` sides |
| Hero | as drawn in `159:506` | Cover (placeholder art), title, author, Change cover | Title `UI/heading/Heading` `text/primary`; author `UI/Body/Body` `text/muted`; `space/4` between them |
| Change cover | Text button `Tone=Accent` | `Show icon` on, `Icon/Image01` | `UI/Label`, `accent/text` |
| Description | as drawn in `166:3817` | — | label `UI/Caption` `text/muted`, value `UI/Caption` `text/primary`, `space/8` gap |
| Facts | Detail row `156:645` × 3 | Format, Added, Last opened | 44 high, bottom 1 px `border/default` |
| Remove from library | Text button `Tone=Danger` | Label copy #5; `Show icon` on, `Icon/Delete02` (18) | `UI/Label`, `danger/text`; 48 high; `space/8` above |
| Bottom bar | as drawn in `159:540` (not a component, §6) | Button `Style=Primary`, full width, "Continue reading". File present only; removed when the file is missing (decided 2026-12-03, Q4; see G1). | `bg/surface`, top 1 px `border/default`, 12 top / `space/24` sides / 34 bottom |
| Scroll content bottom padding | — | **Fix:** at least the Bottom bar's height (95) plus `space/16`, so Remove from library scrolls clear of the bar (UX §5 edge cases). Figma `159:479` currently draws Remove from library 22 px under the bar. | — |

### 2.5 Library screen (base for entry A and for S after Details)

Copy Library — Home `141:9` (Light) and `161:912` (Dark).

| Region | Component / variant | Properties | Tokens |
|---|---|---|---|
| Status bar | Status bar | — | — |
| Header | Home header `138:591` | `Show actions` on (Search, Import books) | — |
| Reading now | Section header + Book cover tile `215:1509` `Property 1=Default` | `Show progress` on | — |
| All Books | Section header + Book grid tile `140:606` `State=Default` (grid) or Book list item `132:295` (list view) | Grid tile More button = Icon button Plain `Icon/MoreHorizontal`, label copy #1 "More actions for {title}"; list item More: the same | — |
| Tab bar | Tab bar `109:23` | Library tab active: Tab item `State=Active`; others idle: `State=State4`, `State=State6`, `State=State8` (see §6: the drawn screens show every tab active). Each tab needs a text label in code: Library, Collections, Saved, Settings. | `tab/bar`, top 1 px `tab/bar-border`, `tab/active`, `tab/idle` |

---

## 3. Component map per state

Every state in `docs/ux/remove-book.md` §5 that needs a visual. States with no
visual of their own say so and point to the screen to show.

### M1. Book menu open over the Library (entry A, flow step 1)

| Region | Component | Notes |
|---|---|---|
| Background | §2.5 Library | The tapped tile stays where it is |
| Scrim + sheet | §2.2 Book menu | Rows: Details, Edit details, Change cover, Add to collection…, Remove from library |

### M2. Book menu open over a collection (entry A)

| Region | Component | Notes |
|---|---|---|
| Background | G6 collection screen composition | — |
| Scrim + sheet | §2.2 Book menu | Adds "Remove from this collection" (List row `Tone=Default`) directly above "Remove from library" (`Tone=Danger`). Only the last row is Danger. |

### C1. Confirm, file present

Three previews: over Details (the board's case), over the Library (from the
menu), and the PDF body.

| Region | Component | Notes |
|---|---|---|
| Background | §2.4 Book details, or §2.5 Library after the sheet has closed | No sheet under the dialog: the sheet closes first (UX §4.1 step 2) |
| Scrim | `scrim/dialog` | Over the App bar, Bottom bar or Tab bar too |
| Dialog | §2.1, `Actions=Row` (decided 2026-12-03, Q1): Cancel left, Remove book right | Body: copy #7 (EPUB) or #8 (PDF), #9, #10 |
| Focus | — | Focus starts on the title; neither button is the default focus |

### C2. Confirm, file missing

| Region | Component | Notes |
|---|---|---|
| Background, over Details | §2.4 changed by **G1**: Status chip `Tone=Danger` "File missing" (P1) and the explanation line in the hero; no Bottom bar and no other main action (Q4) | P1 approved for preview — not yet in Figma |
| Background, over the Library | §2.5 with the book's tile in Book grid tile `State=File missing` (P2), or in the list view the Book list item's status slot holding Status chip `Tone=Danger` (P1) | P1, P2 approved for preview — not yet in Figma |
| Scrim + Dialog | §2.1, `Actions=Row` (Q1) | Body: copy #11 (EPUB) or #12 (PDF), #13, #9. No "original file" line. |

### X. Cancelled

No visual of its own. Show the screen it came from, unchanged: §2.4 or §2.5 at
the same scroll position. No snackbar.

### P. Removing

No visual of its own (UX §5 P). The dialog has closed; the screen looks as it
did before the dialog. Repeat taps are blocked without a visual change: see
**G2**.

### S. Success

**S from the menu:**

| Region | Component | Notes |
|---|---|---|
| Background | §2.5 Library without the book | The grid or list closes the gap; if the book was on the Reading now shelf, its Book cover tile goes too |
| Snackbar | §2.3, copy #16 "Removed “{title}”." | `space/16` above the Tab bar |

**S from Details:** the same, with the Tab bar's Library tab active (user
decision: Details closes and the Library tab shows).

### S2. Library empty

| Region | Component | Notes |
|---|---|---|
| Background | Library — Empty `141:175` | Home header `Show actions` off (as its description says) |
| Empty state | Empty state `111:141` | Icon `Icon/BookOpen01`; title, message and action from copy #23; action = Button `Style=Primary`, `Show icon` on, `Icon/PlusSign`, "Import books" |
| Snackbar | §2.3, copy #16 | `space/16` above the Tab bar; it does not overlap the Empty state at 402 × 874 |

The drawn screen also has a hand-made "Restore a backup" link under the Empty
state; it is not in the UX copy for S2. See §6.

### S3. No matching books

| Region | Component | Notes |
|---|---|---|
| Background | §2.5 Library with search open: Home header, then Search field `108:42` `State=Filled` showing the query, `space/16` sides | Composition: no Figma screen shows search or filters on (G5) |
| Empty state | Empty state `111:141` | Icon `Icon/Search01`; copy #24; action = Button `Style=Primary`, `Show icon` off, "Clear search and filters" |
| Snackbar | §2.3, copy #16 | Above the Tab bar |

### S4. Collection empty

| Region | Component | Notes |
|---|---|---|
| Background | G6 collection screen | — |
| Empty state | Empty state `111:141` | Its defaults already are this state: icon `Icon/Book02`, copy #25, Button `Style=Primary` with `Icon/PlusSign` "Add books" |
| Snackbar | §2.3, copy #16 | Above the Tab bar |

### E1. Error, nothing changed

| Region | Component | Notes |
|---|---|---|
| Background | §2.4 Details (still open) or §2.5 Library, unchanged, book still there | — |
| Snackbar | §2.3, copy #17 | On Details: `space/16` above the Bottom bar. On the Library: above the Tab bar. No action. |

### E2. Error, file now missing (proposal in the UX spec)

| Region | Component | Notes |
|---|---|---|
| Background | As E1, but the book now shows File missing: Details as in C2's background (G1: chip, explanation line, no Bottom bar), Library tile `State=File missing` (P2) or list chip `Tone=Danger` (P1) | P1, P2 approved for preview — not yet in Figma. On Details the snackbar now sits above the bottom safe area, since the Bottom bar is gone. |
| Snackbar | §2.3, copy #18 | Copy #18 was shortened by the UX designer (90 characters) and fits 2 lines at normal text size in the 370-wide snackbar (about 1.8 lines at its 346 px text measure). The usual 2-lines-then-"…" rule applies. The "reading data is kept" message now lives on Details (copy #27/#28, state D-M). |

### Edge cases that need a preview

| Case | What to show |
|---|---|
| Very long title (200 characters) | Sheet header: 2 lines then "…". Dialog body: full title, wraps; dialog scrolls (G3). Snackbar: 2 lines then "…". |
| Large text (200%) | G3: `Actions=Stacked`, Remove book on top, content scrolls, `Show divider` on (P3, `border/strong`). Details: Remove from library clear of the Bottom bar (§2.4 fix). |
| Dark | Every state above with the Dark modes of the Color collection. No per-theme edits: all colours are tokens. Dark `bg/page` is `#000000` (Open question Q8). |

---

## 4. Usage rules that apply

1. **Destructive confirm:** Dialog with Button `Style=Danger` for the action and
   `Style=Secondary` for Cancel (Button description: "Danger for destructive
   confirms", "Secondary for Cancel/Close"). No Primary (accent) button in the
   dialog.
2. **One primary per screen:** Details has one Primary ("Continue reading").
   The remove action there is a Text button `Tone=Danger`, never a second
   filled button. When the file is missing, Details has no Primary and no
   other main action (decided 2026-12-03, Q4; G1).
3. **Danger only for the destructive action:** in the book menu only "Remove
   from library" is `Tone=Danger`; "Remove from this collection" is Default.
   Danger is never the only cue: each Danger control also has a word and
   `Icon/Delete02`, and the icon is hidden from screen readers.
4. **Button order in Dialog:** `Row` at normal text size (decided 2026-12-03,
   Q1): Cancel left, action right. `Stacked`: action on top, Cancel below.
   Switch to `Stacked` only when either label would not fit on one line in
   half the row (in practice: large text, G3).
5. **Dialog placement:** centred, `space/20` from the screen sides, over
   `scrim/dialog`. Tapping the scrim or system back = Cancel.
6. **Sheets:** Bottom sheet + Sheet header over `scrim/sheet`; the sheet closes
   before the dialog opens; dialog and sheet are never on screen together.
7. **Snackbar:** `Show action` off for both success and error (UX: no Undo, no
   "Try again" action). `space/16` above the Tab bar, else above the Bottom
   bar, else above the bottom safe area. One snackbar at a time.
8. **Empty states:** Empty state with exactly one action (Button
   `Style=Primary`).
9. **Icon-only controls** are Icon buttons with labels: "More actions for
   {title}", "Back", "Edit details", "Close".
10. **Touch targets:** every control at least 48 × 48 (`size/tap-target`).
    Dialog buttons, Text buttons and Icon buttons are 48 high by construction;
    List rows are 56.
11. **No raw values:** every colour, type style, radius and shadow above is a
    token or style. Placeholder cover art is the only exception. Off-scale
    values the components draw are copied as component-local values (see the
    top of this file), not invented.

---

## 5. Where the system has no answer

### G1. Missing-file indicator on Details (and on the Library)

**Need:** when the book's file is missing, Details must say so and explain the
way out ("import the same file again"), and must not offer Continue reading.
The Library tile and row must show "File missing" so the menu path to C2 makes
sense.

**Reuse check:**

| Searched | Found | Fits? |
|---|---|---|
| Status chip `108:59` | Tones Accent, Success, Neutral. Description: "Reading status on book rows and details." | Shape and place fit; no tone for a problem. Neutral grey would rank "file missing" with "not started". |
| Import banner `140:607` | `accent/soft` banner with icon, title, detail, Cancel and a progress bar; only text properties | No way to hide the progress bar or Cancel; it means "import in progress". No. |
| Empty state `111:141` | Full-screen empty message | Wrong scale; the book still has a page of data. No. |
| Snackbar `111:137` | Transient | The state is lasting. No. |
| Colour variables | `danger/fill`, `danger/text`, `danger/soft`, `success/*`. No warning family. Foundations groups danger and success as "Status". | `danger/text` + `danger/soft` are the system's status colours for a problem. |
| Icons page `106:2` | `Icon/InformationCircle`, `Icon/File01`; no warning or alert glyph | — |
| Screens `141:2` | No screen shows a missing file | — |
| `tokens.css` | Checked again after it was created: mirrors the Figma danger and status tokens; no warning family | — |
| Shipped app | `_MissingFileNotice` in `book_details_screen.dart`: amber-bordered box with a warning icon, replacing the Continue reading button; grid status line "File missing" in the warning colour (UI/UX spec §7.1) | Behaviour to keep; its colour has no Figma token. |

**Decision:** add one variant to two existing components, then compose. No new
component. The user chose the danger colours on 2026-12-03 (Q2), so P1 and P2
are approved for the previews.

**Proposal P1: Status chip, add `Tone=Danger`.** Approved for preview — not
yet in Figma (2026-12-03, Q2).

| Field | Spec |
|---|---|
| Name | Status chip `Tone=Danger` (joins Accent, Success, Neutral) |
| Purpose | A problem with the book that stops it opening. Today only "File missing". Not for reading status. |
| Anatomy | Same as the other tones: container 24 high, 9 side padding (*off-scale*, as the other tones), `radius/lg`; label `UI/Caption Small` |
| Tokens | Container `danger/soft`; label `danger/text` |
| Light / Dark | Light `#FEF2F2` / `#B91C1C`, about 6.4:1. Dark `#450A0A` / `#F87171`, about 5.8:1. Both pass 4.5:1. |
| States | Static only (not interactive) |
| Accessibility | The word carries the meaning, not the colour. Read as part of the book's label ("File missing"), not as a separate stop. |
| Used on | Book details hero (C2, E2); Book list item status slot (library list view, collection screen), where it replaces the reading-status chip |
| Description to add | "Danger for a problem with the book (File missing). Never for reading status." |

**Proposal P2: Book grid tile, add `State=File missing`.** Approved for
preview — not yet in Figma (2026-12-03, Q2).

| Field | Spec |
|---|---|
| Name | Book grid tile `State=File missing` (joins Default, Importing) |
| Purpose | The grid's version of the File missing status, where a chip does not fit under a 109-wide cover |
| Anatomy | As `State=Default`: cover (full opacity, it still opens Details), meta row, More button. Meta text "File missing". |
| Tokens | Meta text `UI/Caption Small`, `danger/text` (Light 6.5:1 on `bg/page`, Dark 7.7:1 on `#000000`) |
| States | Same as Default; More button unchanged ("More actions for {title}") |
| Accessibility | The cover button's label ends with "File missing" (UI/UX spec §7.1, as built) |
| Why a variant | Recolouring the meta text on an instance would be an unbound override |

**Composition: Details with the file missing** (UX state D-M). Everything else
as §2.4.

| Region | Change from §2.4 | Tokens |
|---|---|---|
| Hero, after the author | Status chip `Tone=Danger`, copy #26 "File missing", centred, `space/8` above | P1 |
| Hero, after the chip | One short paragraph, centred, `space/8` above: copy #27 (EPUB) or #28 (PDF). Up to 3 lines at normal size; wraps freely at large text, never truncated. | `UI/Caption`, `text/muted` |
| Change cover | Unchanged (choosing an image still works) | — |
| Bottom bar | **Removed, and no other main action replaces it** (decided 2026-12-03, Q4). Continue reading cannot work and unsupported controls are not shown (CLAUDE.md §13). | — |
| Content bottom padding | Bottom safe area (34) + `space/24` | — |
| Remove from library | Unchanged, still the last item | — |

Rejected: a new "Inline notice" component (icon + text on a tinted panel). It
would have one use today. Revisit if a second need appears (for example
restore warnings).

### G2. Blocking repeat taps while removing

**Need:** while removal runs (state P), "Remove from library" on Details and in
the menu must do nothing (UX §5 P). The UX spec asks for **no visual change**,
because removal is local and a busy look would only flash.

**Reuse check:**

| Searched | Found |
|---|---|
| Button `107:61` | `State=Disabled` (40% opacity). Not used: the dialog's buttons are gone once it closes. |
| Text button `156:657` | Tones only; no Disabled or busy state |
| List row `109:58` | Tones only; no Disabled state |
| Dialog `111:135` | Row, Stacked, Single; no progress variant |
| Spinner | Only as a layer inside Book grid tile `State=Importing` (`140:602`); not a component |

**Decision:** behaviour only; no Figma change and no preview state.

- The Details Text button and the menu's List row keep their normal look; taps
  are ignored until the outcome. In HTML previews this needs nothing drawn; if
  an interactive preview wants to show it, set `aria-disabled="true"` on the
  control without changing its style.
- **Reserved, not in the MVP** (UX copy #19): if removal is measured at over
  about 1 second, the progress dialog is composed from existing parts: Dialog
  container (§2.1 container tokens, `scrim/dialog`), no title, no actions; a
  row of the spinner graphic from `140:602` (28) and copy #19 in
  `UI/Body/Body` `text/primary`, `space/12` apart. If that is ever adopted,
  propose then a Dialog variant for it and a Spinner component (the shipped
  Change cover progress dialog has no Figma design either).

### G3. The dialog at large text sizes

**Need:** at 200% text, the dialog must scroll rather than clip, the buttons
must stack with the destructive one first, and every target must stay at least
48 (UX §5 C1 notes, edge cases).

**Reuse check:**

| Searched | Found |
|---|---|
| Dialog `111:135` | `Actions=Stacked` exists: full-width buttons, action above Close, gap 16. No max height, no scroll behaviour, no sign that content continues. |
| Bottom sheet, Settings group, other containers | None define scrolling or an overflow divider |
| Shipped app | `AlertDialog` without `scrollable: true` (UX spec asks to check it) |

**Decision:** use the existing `Actions=Stacked` variant plus a usage rule, and
add one boolean property for the overflow cue.

Usage rule (add to the Dialog description):

- Max height = screen height − 2 × `space/24`. Width rule unchanged
  (`space/20` sides).
- Title and body scroll together; the Actions stay pinned at the bottom of the
  dialog.
- Use `Actions=Stacked` when either button label would not fit on one line in
  half the row. Destructive button on top (`Style=Danger`), Cancel below
  (`Style=Secondary`). Buttons grow in height with the text and never go below
  48.

**Proposal P3: Dialog, add boolean `Show divider`.** Approved for preview —
not yet in Figma (2026-12-03, Q3).

| Field | Spec |
|---|---|
| Name | `Show divider` (boolean, default off), on Dialog `111:135`, all three Actions variants; follows the file's `Show …` boolean naming |
| Purpose | Shows that the title and body continue under the actions when they scroll |
| Anatomy | A 1 px full-width line at the top of the Actions area, inside the container |
| Tokens | `border/strong` (changed 2026-12-03 from `border/default`, see below) |
| States | Off when everything fits; on when the content scrolls |
| Light / Dark | Token-driven: `#C4C4CC` / `#3A3A40` on `bg/surface` `#FFFFFF` / `#26262B` |
| Why `border/strong` | `border/default` measured about 1.18:1 (Light) and 1.06:1 (Dark) against the dialog surface, which makes the line nearly invisible, in Dark especially. `border/strong` is the strongest existing border token, about 1.7:1 / 1.3:1, and already marks controls on surfaces (sheet handle, Outline button border). No new token; the user's P3 approval covers the line, not a specific token. The line stays decorative, so it does not need 3:1. |
| Preview mapping | In `tokens.css`, `--dialog-divider` should alias `var(--border-strong)` (owner `ui-designer`) |
| Accessibility | Decorative; screen readers reach the scrolled text in reading order |
| Used by | Every Dialog at large text; in this flow C1 and C2 |
| Why | Without a cue, a clipped body at 200% can look complete, and the body here carries the warning that matters ("This cannot be undone"). |

**Proposal P4 (usage note, no change to the component): multi-paragraph
Dialog body.** Separate paragraphs by `space/12`. The Dialog's body is one text
layer drawn with one paragraph; C1 and C2 have three. Not yet confirmed by the
user; the previews use it because it needs no new part and only an existing
token.

### G4. Icon for "Remove from this collection" (found while mapping M2)

**Reuse check:** the Icons page `106:2` has 33 icons. None means "take out of a
list": `Icon/Cancel01` is the sheet's Close and would read as "close";
`Icon/Delete02` is the bin and would blur the line between the two remove
actions that the UX spec asks to keep distinct.

**Proposal P5:** add one Hugeicons stroke icon (1.5 px) for leaving a list, named
`Icon/<HugeiconsName>` like the rest. The user picks the glyph; a minus-in-a-square
style glyph matches the shipped `playlist_remove`. Not approved yet: as of
2026-12-03 the HTML preview leaves the icon slot as a marked placeholder
rather than borrowing another icon.

### G5. Library with search or filters on (needed for S3)

No Figma screen. Compose: Library (§2.5) with Search field `108:42`
`State=Filled` under the Home header, `space/16` sides. How search opens from
the Home header's Search button, and where sort and filter controls live in the
redesign, is not designed. Owner: `ux-designer`.

### G6. Collection screen (needed for M2 and S4)

No Figma screen (Book list item's description names "collection details" as a
use). Compose: Status bar; App bar `156:613` with `Show title` on, Title = the
collection's name (`UI/heading/sm`, one line then "…"); Book list item rows,
each with its More Icon button ("More actions for {title}"); Tab bar with
Collections active: Library tab `State=Idle`, Collections `State=State3`, Saved
`State=State6`, Settings `State=State8`. Any App bar actions for the
collection are not designed. Owner: `ux-designer` (content) then `user` (Figma
screen).

---

## 6. Drift

| What | Where | Owner |
|---|---|---|
| "Remove from library" is drawn 22 px under the Bottom bar (Text button at y 753–801, bar from y 779); the content has no bottom padding for the bar | Figma Book details `159:479` (`166:3807`, `159:540`) | `user` |
| The Details Bottom bar is a hand-built frame, not a component | `159:540` | `user` |
| The Description block is a hand-built frame named "Detail row" with a stacked layout, not an instance or variant of Detail row | `166:3817` | `user` |
| Details sections use 18 vertical padding (off-scale, unbound) | `159:522`, `166:3802` | `user` |
| Dialog: Row padding 16 unbound while Stacked/Single use `space/24`; title-body-actions gap 10 off-scale; Actions top padding 12 and gaps 8/16 unbound | `111:100`, `111:114`, `111:127` | `user` |
| Dialog radius is `radius/xl` (16); the Foundations sheet says "dialogs use radius/2xl" | `111:135` vs `102:367` | `user` |
| Light `accent/fill` is `#EA580C` (white on it about 3.6:1). **Decided 2026-12-03:** Light `accent/fill` becomes `#C2410C`, the value Dark already uses. The user changes the Figma variable; the previews mirror it now. Until the Figma change lands, Figma and `tokens.css` differ on purpose. | Color collection, `accent/fill` (Light) | `user` (Figma), `ui-designer` (`tokens.css`) |
| Foundations sheet values differ from the live variables and styles: `accent/fill` shown `#C2410C` (live `#EA580C`; matches once the decision above is applied); UI/Body 15/22 (live 16/22); UI/Caption 13/18 (live 14/20); UI/Body Large 16/23 (live 18/23) | `102:3` | `user` (known: sheet needs refreshing) |
| Tab bar on the Library screens draws all four tabs in the active colour; tabs have no labels, though Tab item's description mentions "the SemiBold label" and the `UI/Tab` style exists | `141:143`, `141:224`, `109:22` | `user` |
| Tab item has eight variants: Active, Idle and `State3`–`State8`, which are the other three tabs' active and idle looks | `109:22` | `user` (known: stray variants; now six) |
| "Restore a backup" on the empty Library is hand-built (`UI/Button` 15/600, `accent/text`, 16 side padding) instead of Text button (`UI/Label` 14/500, no side padding), and is a second action beside the Empty state's one | `141:222` | `user`, `ux-designer` |
| Book cover tile is a set with `Property 1=Default` / `Variant2` and identical descriptions; the `books` set uses `Property 1=Variant2`…`Variant7` | `215:1509`, `144:3078` | `user` |
| Snackbar description says "16 px above the tab bar or the bottom edge"; screens with a Bottom bar (Details) are not covered | `111:137` | `user` |
| Pages not in the system notes: "Cover" `196:4689`, "Page 8" `174:4278` (reader work in progress) | Figma | — |
| UX calls it the "Continue reading card"; Figma calls the section "Reading now" and uses Book cover tiles | UX §3, §5 vs `141:56` | `ux-designer` |
| **Resolved for the UX spec.** UX C1 used to follow the board (stacked). Decided 2026-12-03 (Q1 = UX decision 5): side by side at normal size, stacked at large text; UX §5 C1 now says so. Only the G-DetailsRemove board may still show stacked at normal size (not checked: it needs a sign-in). | Board vs `111:135` | `ui-designer` (board, if it still shows stacked) |
| UX P refers to "the same short modal progress dialog as Change cover"; Figma has no progress dialog | UX §5 P | `ux-designer` |
| **Resolved 2026-12-03 (was Q7).** Copy #18 (E2) used to wrap to 3 lines; the UX designer shortened it to 90 characters and it now fits 2. | UX §6 row 18 | — |
| The shipped missing-file notice says progress, bookmarks and highlights are kept (no quotes or notes; mentions highlights for PDFs too). The UX copy table now sets it (rows 26–28, closing Q6); the app text differs until the code is updated. | `book_details_screen.dart` `_MissingFileNotice` vs UX §6 rows 27–28 | code, later |
| UI/UX spec §7.1 and the app use a "warning" colour for File missing; Figma has no warning colour. **Decided 2026-12-03 (Q2): danger colours.** The spec and the app still say warning. | UI/UX spec §3.3, §7.1 vs Color collection | `user` (spec wording), code later |
| P1, P2, P3 are approved for the previews but not yet in Figma | Status chip `108:59`, Book grid tile `140:606`, Dialog `111:135` | `user` |
| App dialog: radius 14 (`AppRadius.large`), title `titleMedium`, TextButton actions, label "Remove", body lacks the collections/vocabulary line. Figma: `radius/xl` 16, `UI/heading/Heading`, filled Secondary/Danger 48-high buttons, "Remove book". | `lib/app/theme/app_component_themes.dart`, `book_actions.dart` | code, later |
| App snackbar radius 10 (`AppRadius.medium`) vs `radius/lg` 12 | `app_component_themes.dart` | code, later |
| App Details remove control is an outlined, bordered button; Figma uses the borderless Text button `Tone=Danger` | `book_details_screen.dart` | code, later |
| App book menu header is a ListTile plus a Divider; Figma uses Sheet header and no divider | `book_actions.dart` | code, later |
| App S3 action is a TextButton; Figma Empty state's action is a Primary Button | `library_screen.dart` | code, later |
| `tokens.css` now exists. Dark `inverse/*` repeats the Light values instead of Dark (`inverse/bg` `#EDEDEF`, `inverse/text` `#111113`, `inverse/accent` `#C2410C`), so the Dark snackbar is wrong | `design/ui/_shared/tokens.css` (Dark blocks, about lines 229–231 and 268–270) | `ui-designer` |
| `--dialog-divider` aliases `var(--border-default)`; P3 now uses `border/strong` | `design/ui/_shared/tokens.css` | `ui-designer` |

The G-DetailsRemove board could not be opened from this session (it needs a
claude.ai sign-in), so it was checked only through the brief's and the UX
spec's descriptions: stacked buttons, Remove then Cancel.

---

## 7. Decisions and open questions

### 7.1 Decided by the user, 2026-12-03

| # | Question | Decision (user's choice) | Effect in this file |
|---|---|---|---|
| Q1 | Dialog buttons at normal text size | "Side by side (Recommended)": `Actions=Row`, Cancel left, Remove book right. Stacked only at large text. | §2.1, C1, C2, rule 4. Supersedes the board's stacked layout at normal size. |
| Q2 | Colour family for "File missing" | "Danger colours (Recommended)": `danger/soft` + `danger/text`, no warning tokens | P1 (Status chip `Tone=Danger`) and P2 (Book grid tile `State=File missing`) approved for preview — not yet in Figma |
| Q3 | Dialog divider when content scrolls | "Yes, add it (Recommended)" | P3 (Dialog `Show divider`) approved for preview — not yet in Figma |
| Q4 | Main action on Details when the file is missing | "None (Recommended)": no Bottom bar, no replacement action | §2.4, G1 composition, C2, E2, rule 2 |
| — | Light `accent/fill` value (white on `#EA580C` is about 3.6:1) | "#C2410C (Recommended)". The user changes the Figma variable; the previews mirror it now. | §6 drift row. Affects every Primary Button in this flow (Continue reading, Empty state actions). |
| — | Remove a book from Settings (FR-SET-03) | "Out for now (Recommended)" | No Settings entry point is mapped in this file; entry points stay A (book menu) and B (Details). |
| Q10 (part) | Tab bar active-state cue (WCAG 1.4.1, use of colour) | "Decide later" | Q10 stays open (§7.2). |

Closed the same day without a user choice, by the UX designer's copy:

| # | Question | Closed by |
|---|---|---|
| Q6 | What the missing-file line on Details says | UX §6 rows 26 (chip), 27 (EPUB) and 28 (PDF), state D-M. The lists match the C2 body for each format. G1 composition updated. |
| Q7 | E2 snackbar copy (#18) running to 3 lines | UX §6 row 18, shortened to 90 characters; fits 2 lines. "Reading data is kept" moved to Details (rows 27–28). E2 map updated. |

**How these map to the UX file's decisions** (`docs/ux/remove-book.md`, list
at the top):

| This file | UX decision | Subject |
|---|---|---|
| — | 1 | Destructive button says "Remove book" |
| — | 2 | Collections line always shown |
| — | 3 | No backup hint |
| — | 4 | After removing from Details, land on the Library tab (MVP) |
| Q1 | 5 | Side by side at normal text size, stacked at large text |
| Q2 | 6 | Danger colours for "File missing" |
| Q3 | none | Dialog `Show divider` (design-system only; no flow change) |
| Q4 | 7 | No main action on Details when the file is missing |

Also as of 2026-12-03: P5 (new icon) is not approved; the preview keeps a
marked placeholder.

### 7.2 Still open

**Q5. (Known) Dialog Row padding is 16; Stacked and Single use 24. Which for
all variants?** This flow's default preview uses Row.
- (a) 24 everywhere (`space/24`). Recommended for one consistent shell.
- (b) Keep 16 for Row.

Q6 and Q7 are closed (§7.1).

**Q8. (Known) Dark `bg/page` is `#000000`; the dark board uses `#111113`.**
Affects the Dark previews of Details and Library in this flow. The previews use
the variable as it is until decided.

**Q9. (Known) Text style names are inconsistent** (`UI/heading/Heading`,
`UI/heading/sm`, `UI/Body/Body`, `UI/Body/md`). This file uses the names as
they are today.

**Q10. (Known, now larger) Tab item variants.** `State3`–`State8` carry the
other tabs' looks. Rename to `Tab=Library|Collections|Saved|Settings` ×
`State=Active|Idle`? Recommended: yes; and decide whether tabs keep text
labels on screen (they need them for screen readers either way).
On 2026-12-03 the user chose "Decide later" for the active-state cue: today
the active tab differs from idle tabs only by colour, which WCAG 1.4.1 does
not allow on its own. Options when it is decided: (a) show text labels
(`UI/Tab` exists), recommended; (b) a filled icon or an indicator shape for
the active tab; (c) both.
