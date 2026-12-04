# Remove a book from the library

UX flow, states and copy for removing a book. Written for the redesign
(design-canvas board G-DetailsRemove; Figma Book details, node `159:479`).

**Status:** proposal. The behaviour is shipped and does not change here.
Only copy and small presentation details change, each with a reason.

**Sources:** PRD §2 and FR-LIB-07, FR-ANNOT-06, FR-SET-03;
UI/UX spec §7.1, §7.7, §7.8, §10, §11, §12; DATABASE_SCHEMA.md §5.4–§5.8,
§7, §7.1, §7.2; `lib/features/library/presentation/book_actions.dart`,
`book_details_screen.dart`, `library_screen.dart`,
`lib/services/library/book_removal_service.dart`,
`lib/data/database/tables.dart`,
`lib/features/vocabulary/presentation/vocabulary_list.dart`.

**Placeholder book:** *Crime and Punishment* by Fyodor Dostoevsky, EPUB,
34% read.

**Decisions (user, 2026-12-03):**

1. The confirm button reads **Remove book**, not "Remove".
2. The dialog always says "It will leave any collections it’s in.",
   whether or not the book is in a collection.
3. The dialog does not suggest making a backup before removing.
4. After a removal from Book details, people land on the Library tab,
   wherever Details was opened from. Accepted for the MVP; still to be
   checked on a device.
5. Dialog buttons sit **side by side** at normal text size, Cancel then
   Remove book. At large text they stack, with Remove book on top.
6. "File missing" is marked in the danger colours: a status chip reading
   "File missing" under the author on Book details.
7. Book details with the file missing has **no main action**: no
   Continue reading bar. It shows the chip, a short explanation in muted
   caption text, and Remove from library (state D-M, §5).
8. Removing books from Settings (PRD FR-SET-03, "Remove imported books")
   is **out for now**. There is no Settings entry point in the MVP.

---

## 1. What removal does (fixed, as built)

Removal is one action. It deletes the library entry and Reado's own copy
of the file together (DATABASE_SCHEMA.md §7.2, MVP decision). It cannot
be undone.

| Data | What happens | Source |
|---|---|---|
| Reado's copy of the file (and its cover) | Deleted | `BookRemovalService`: the files go to staging, then are deleted |
| Reading progress | Deleted | `reading_progress` cascade |
| Reading status | Deleted (it is part of the book's entry) | `books` row |
| Bookmarks | Deleted | `bookmarks` cascade |
| Highlights, and the notes on them (EPUB only) | Deleted | `highlights` cascade; a note is a field of a highlight |
| Quotes | **Deleted** | `quotes` cascade (schema §5.7) |
| Collection membership | The book leaves every collection it was in. The collections stay, even if they become empty. | `collection_books` cascade |
| Vocabulary words | **Kept.** The word keeps the book's title as it was when the word was saved. It shows as "Crime and Punishment (removed)" and has no book action any more. | `vocabulary_words.book_id` is set to null (schema §5.8, UI/UX §7.7) |
| Reader settings for that book (e.g. PDF dark style) | Deleted (stored on the book's entry) | `books.pdf_dark_style` |
| The original file on the device | **Never touched.** Reado only ever had a copy. | CLAUDE.md §5, schema §7.2 |
| Backups already saved | Not touched. They are files the person saved somewhere else. | BACKUP_FORMAT.md |

If the database delete fails, the files are moved back and nothing has
changed. In a rare double failure the files cannot be moved back. The
entry then stays, but its file is missing, so the book shows as "File
missing". It can be removed again. See state E2.

The shipped confirmation leaves out quotes. It does not say that vocabulary
words are kept, or that the book leaves its collections. The copy below
fixes this.

---

## 2. Who removes books, and why

Audiences come from PRD §2. Each motive is an **assumption** unless the
PRD says it.

### 2.1 Everyday reader tidying up (primary audience)

- **Who:** someone with a personal collection, "possibly hundreds of
  documents" (PRD §2, User characteristics).
- **Goal, in their words:** "I've finished this and I don't want it
  cluttering my shelf." "I imported the wrong edition." "That one's a
  duplicate." "My phone's running out of space."
- **Situation:** a quick tidy-up in the Library grid, often a few books in a
  row. They're usually holding the phone in one hand. They are not reading.
  (**Assumption**)
- **What makes them hesitate or give up:**
  - "Will this delete the file in my Downloads folder too?" The answer is
    no, so say so.
  - "Can I get it back?" The answer is no, so say so plainly, once.
  - A long, alarming dialog for what they see as routine. If the warning
    feels out of proportion, people either stop removing books or stop
    reading the dialog. Keep the dialog short.
  - Having to confirm many books one by one. This is out of scope (see the
    suggestions at the end).

### 2.2 Student clearing course material (secondary audience)

- **Who:** someone reading course PDFs and EPUBs, with bookmarks,
  highlights, notes and quotes (PRD §2).
- **Goal:** "The module's over; I want these out of my library."
- **Situation:** end of term, removing several documents at once.
  (**Assumption**)
- **What makes them hesitate or give up:**
  - "Will I lose my highlights, notes and quotes?" Yes, so the dialog must
    say so. Today it leaves out quotes, which is the gap most likely to
    surprise this group.
  - "Will the words I saved go too?" No, and they will want to know that.
  - If they want to keep their highlights, the only route in the MVP is to
    keep the book, or to make a full backup first. The copy doesn't
    mention backups (decision 3, 2026-12-03).

### 2.3 Someone with a missing file

- **Who:** anyone whose book shows "File missing". This happens, for
  example, after a library-only restore (BACKUP_FORMAT.md) or when app
  storage was cleared.
- **Goal:** "This book can't be opened; get rid of it." Or: "Do I remove
  it, or import the file again?"
- **Situation:** they reach Details by tapping the book in the Library,
  or from a bookmark, quote or word. The missing-file notice there tells
  them to import the same file again to keep their reading data.
- **What makes them hesitate:** the shipped dialog says "its copy in Reado
  will be deleted", but there is no copy. A variant of the dialog body
  covers this case (§5).

**What would confirm these assumptions:** add a task to the UI/UX §16
checks: "Remove a book you've finished. Then tell us: is the file on
your phone still there? What about your highlights and saved words?"
Watch for hesitation at the dialog. Note whether people can say what
was kept.

---

## 3. Entry points

| # | Where | Control | Notes |
|---|---|---|---|
| A | Library, grid tile | "More actions for {title}" button → book menu → **Remove from library** | Icon-only button, 48 × 48 dp |
| A | Library, list row | Same menu button | |
| A | Library, Continue reading card | Long press → same menu | No visible cue. Not the main way in. |
| A | Collection screen, book row | Same menu. Here it also lists **Remove from this collection** above **Remove from library**. | The two must stay clearly different (§6) |
| B | Book details | **Remove from library**, the last item on the screen | Shown whether or not the file is available |

There is no entry point in the reader, and none in Settings. FR-SET-03 asks
for one in Settings, but that is out for now (decision 8, 2026-12-03). Both
entry points call the same confirmation.

### 3.1 Collection screen around entry A

The collection screen is where the book menu offers both remove actions
(M2) and where S4 appears. Its app bar is as built (UI/UX spec §7.8). This
flow adds nothing to it.

- **Title:** the collection's name, on one line, then "…".
- **Add books:** an icon-only action. It opens the Add books sheet, which
  lists library books with a checkbox each and a search field.
- **More:** an icon-only overflow menu with **Rename** and **Delete**.
  Delete asks "Delete collection?" and says the books stay in the library.
  After a delete, the screen closes back to Collections.
- **Rows:** the Library's book list item, each with its "More actions for
  {title}" button, in the order the books were added.
- **Empty (S4):** "No books in this collection" with **Add books**.

Strings are in the copy table, rows 35–38.

---

## 4. Flow

### 4.1 From the book menu (entry A)

1. **Library (or a collection).** The person taps "More actions" on
   *Crime and Punishment*. A bottom sheet opens with the book's title at
   the top and its actions. **Remove from library** is last, in the danger
   colour with a bin icon.
2. **They tap Remove from library.** The sheet closes, and the confirmation
   dialog opens over the same screen (state C1, or C2 if the file is
   missing).
3. **Decision:**
   - **Remove book:** go to step 4.
   - **Cancel**, system back, or tapping outside the dialog: the dialog
     closes. Nothing changes and there is no message. They're back on
     Library (or the collection), at the same scroll position (state X).
4. **Removing.** The dialog closes straight away and removal runs (state
   P). Usually there is nothing to see.
5. **Outcome:**
   - **Success (S):** the book disappears from the grid or list. The snackbar
     says "Removed “Crime and Punishment”." The scroll position stays as
     close as possible. If it was the last book, the Library shows "Your
     library is empty" (S2). If a search or filter is on and nothing else
     matches, it shows "No matching books" (S3). In a collection that
     becomes empty, it shows "No books in this collection" (S4).
   - **Error (E1):** the book stays and the snackbar explains. They can try
     again from the same menu.

### 4.2 From Book details (entry B)

1. **Book details** for *Crime and Punishment*. The person scrolls to the
   end and taps **Remove from library**.
2. **Confirmation dialog** over Details (C1 or C2). This is the
   G-DetailsRemove board.
3. **Decision:**
   - **Cancel**, back, or tapping outside: they stay on Details, unchanged.
   - **Remove book:** go to step 4.
4. **Removing (P).**
5. **Outcome:**
   - **Success:** Details closes and they land on the **Library** tab. The
     snackbar "Removed “Crime and Punishment”." shows there. Details is
     nested under Library in the router, so back from Details always goes
     to Library. This is also true when Details was opened from a bookmark,
     quote, word or collection. This is accepted for the MVP (decision 4,
     2026-12-03). Check it on a device.
   - **Error (E1):** they stay on Details. Nothing has changed and the
     snackbar explains.

### 4.3 Afterwards

- **Saved → Bookmarks and Quotes:** the book's entries are gone.
- **Saved → Vocabulary:** words saved from the book stay. Their source line
  reads "Crime and Punishment (removed) · 28 Nov". The word's sheet has no
  Open in book or Book details action.
- **Collections:** each collection's count drops by one.
- **Importing the same file again** adds it as a new book. It is not
  treated as a duplicate (the entry is gone), and its reading progress,
  bookmarks, highlights and quotes do not come back.

### 4.4 Flowchart

```mermaid
flowchart TD
    L[Library or collection] -->|More actions for title| M[Book menu]
    M -->|Remove from library| C{Confirm dialog<br/>C1 file present / C2 file missing}
    D[Book details] -->|Remove from library| C
    C -->|Cancel, back or tap outside| X[Dialog closes<br/>nothing changes<br/>stay where you were]
    C -->|Remove book| P[Removing<br/>no visible progress<br/>repeat taps ignored]
    P -->|ok| S{Started from}
    S -->|menu| SL[Same screen, book gone<br/>snackbar: Removed title]
    S -->|details| SD[Details closes, Library<br/>snackbar: Removed title]
    SL --> E0{Anything left?}
    E0 -->|no books| ES[Your library is empty]
    E0 -->|no matches| EM[No matching books]
    E0 -->|collection now empty| EC[No books in this collection]
    P -->|fails| ER[Book stays<br/>snackbar: could not be removed]
    ER -->|try again| C
```

---

## 5. State inventory

### C1: Confirm (the file is in Reado)

| Field | Content |
|---|---|
| Trigger | Remove from library is tapped from the menu or Details, and the book's file is available |
| What the person sees | A modal dialog over the current screen, which is dimmed. A title, a body of up to three short paragraphs, and two buttons. The destructive button uses the danger colour. At normal text size the buttons sit side by side: **Cancel** on the left, **Remove book** on the right. At large text they stack: **Remove book** on top, **Cancel** below (decision 5, 2026-12-03). |
| Copy | Title: **Remove from library?** Body (EPUB): “Crime and Punishment” and its copy in Reado will be deleted, along with its reading progress, bookmarks, highlights, notes and quotes. This cannot be undone. ¶ It will leave any collections it’s in. Words you saved to your vocabulary are kept. ¶ The original file on your device is not affected. Body (PDF): the same, but the first list reads "its reading progress, bookmarks and quotes" (§6, row 6). |
| Primary action | **Remove book** |
| Recovery | Cancel, system back, or tapping outside closes it with nothing changed |
| Notes | The data list follows the book's format, so a PDF never mentions highlights or notes, which PDF doesn't support (CLAUDE.md §13). The dialog must scroll at the largest system text size rather than clip. Check that the `AlertDialog` content scrolls (`scrollable: true` or equivalent). Focus starts on the title. When the dialog closes, focus returns to the control that opened it (on cancel or error). |

### C2: Confirm (the file is missing)

| Field | Content |
|---|---|
| Trigger | As C1, but the book shows "File missing" |
| What the person sees | The same dialog as C1 with a different body |
| Copy | Title: **Remove from library?** Body (EPUB): “Crime and Punishment” and its reading progress, bookmarks, highlights, notes and quotes will be deleted. This cannot be undone. ¶ To keep them instead, import the same file again. ¶ It will leave any collections it’s in. Words you saved to your vocabulary are kept. Body (PDF): the same, with "reading progress, bookmarks and quotes". |
| Primary action | **Remove book** |
| Recovery | As C1 |
| Notes | There is no copy to delete, so the C1 line "and its copy in Reado" would be untrue here. The line about the original file is left out because the file isn't involved. "To keep them instead, import the same file again" repeats the advice in the Details missing-file notice. It is the one real alternative to removing. This needs the call site to know `fileAvailable`. `confirmAndRemoveBook` gets a `Book` today, not a `LibraryItem` (implementation note, no behaviour change). |

### D-M: Book details with the file missing (lead-in to C2)

| Field | Content |
|---|---|
| Trigger | Book details opens for a book whose file is missing. Examples: after a library-only restore, when app storage was cleared, or after E2. |
| What the person sees | The usual hero: cover, title and author. Under the author is a status chip in the danger colours, reading **File missing** (decision 6). Under the chip is one short centred paragraph in muted caption text. There is no Continue reading bar and no other main action (decision 7). Change cover and the details (format and size, added, last opened, description) stay as usual. The redesign's Book details (Figma `159:479`) draws no reading-status control, so none is specified here. **Remove from library** is still the last item. |
| Copy | Chip: **File missing**. Explanation (EPUB): It can’t be opened until you import the same file again. Its reading progress, bookmarks, highlights, notes and quotes are kept. Explanation (PDF): It can’t be opened until you import the same file again. Its reading progress, bookmarks and quotes are kept. |
| Primary action | None on screen (decision 7). The way back is outside this screen: Library → Import. |
| Recovery | Importing the exact same file matches it by checksum and puts it back for this book, with its data. The Library confirms "Restored the file for 1 book." Or the person removes the book (C2). |
| Notes | This replaces the shipped `_MissingFileNotice` text, which left out quotes and notes and mentioned highlights for PDFs. The chip is read as part of the book's heading group ("Crime and Punishment, Fyodor Dostoevsky, File missing"), not as a separate stop. The explanation is plain text, read next. The word carries the meaning, not the colour. "Kept" is true only while the book stays in the library. C2's body says what removing would delete. "The same file" means the identical file: a different edition or a re-saved copy won't match and would import as a new book. That nuance stays out of the copy to keep it short. |

### X: Cancelled

| Field | Content |
|---|---|
| Trigger | Cancel, system back, or tapping outside the dialog. Also closing the book menu without choosing anything. |
| What the person sees | The screen they were on, unchanged, at the same scroll position |
| Copy | None. A message would be noise. |
| Primary action | None |
| Recovery | Not needed. Nothing was changed. |
| Notes | Nothing starts until Remove book is tapped, so cancelling cannot leave partial data. There's no need to say so: there is nothing to worry about. |

### P: Removing (processing)

| Field | Content |
|---|---|
| Trigger | Remove book is tapped |
| What the person sees | **Nothing extra.** The dialog closes and the outcome follows almost at once. |
| Copy | None in the MVP. A reserved string is in the copy table in case measurements show otherwise. |
| Primary action | None |
| Recovery | Not applicable |
| Notes | **A loading state isn't needed.** Removal is local: it moves the files into staging on the same storage (a rename, whatever the file size), deletes one database row, then deletes the staged files. Showing a spinner for that would only flash. **Repeat taps must still be blocked:** while removal runs, the Details **Remove from library** button and the book's menu entry should do nothing. The dialog's own buttons are gone once it closes. If testing on a slow device shows removal taking more than about 1 second, use the same short modal progress dialog as Change cover, with the reserved copy, and announce it to screen readers (UI/UX §12). |

### S: Success

| Field | Content |
|---|---|
| Trigger | Removal finished |
| What the person sees | **From the menu:** the same screen without the book. The rest of the grid or list closes up the gap. If the book was on the Continue reading card, the card goes, or shows the next in-progress book if the app picks one. **From Details:** Details closes and the Library tab shows. In both cases a snackbar appears at the bottom. |
| Copy | **Removed “Crime and Punishment”.** |
| Primary action | None. Undo is not offered because removal cannot be undone. |
| Recovery | Not needed. To read the book again, import the file again. It comes back as a new book. |
| Notes | The snackbar is announced by screen readers. It must survive Details closing: it belongs to the app-wide messenger, as built. Very long titles wrap to two lines at most and then end with "…". The snackbar must not grow taller than two lines. After a menu removal, focus moves to the next book in the list, or the previous one if it was the last. |

### S2 / S3 / S4: Success that empties a view

| State | Trigger | Copy (existing, unchanged) | Primary action |
|---|---|---|---|
| S2 Library empty | The last book was removed | **Your library is empty** / Import EPUB or PDF files from your device. They are copied into the app and work offline. | **Import books** |
| S3 No matches | A search or filter is on and the removed book was the only match | **No matching books** / Try a different search or clear the filters. | **Clear search and filters** |
| S4 Collection empty | The removed book was the only one in the collection being viewed | **No books in this collection** / Add books from your library. | **Add books** |

The "Removed …" snackbar shows above each of these. The empty states keep
their existing copy: it is still true and gives a clear next step.

### E1: Error (nothing changed)

| Field | Content |
|---|---|
| Trigger | Removal failed and the files were moved back. The library is exactly as it was. |
| What the person sees | The same screen, with the book still there. From Details, Details stays open. A snackbar appears. |
| Copy | **The book could not be removed. Nothing was changed. Try again.** |
| Primary action | None in the snackbar. They try again from the same control. |
| Recovery | Tap Remove from library again. The confirmation shows again because it is a new attempt. |
| Notes | No technical detail and no blame. The shipped text is kept and "Try again." is added, because errors should say what to do next. This matches the existing "Your library has not been changed. Try again." on Details. A "Try again" action in the snackbar isn't recommended: it would remove the book without showing what will be lost again. |

### E2: Error (the files could not be put back; rare)

| Field | Content |
|---|---|
| Trigger | The database delete failed, and moving the files back out of staging also failed (`removal.restore_failed`). The entry stays, but the book now shows as **File missing**. Its reading data is intact. |
| What the person sees | **Today:** the same snackbar as E1, which says "Nothing was changed". That is not true in this case. |
| Proposed copy (only if the service can report this case; see report) | **The book could not be removed, and its file is now missing. Remove it again to finish.** It fits 2 lines at normal text size. Details then shows state D-M, which says the reading data is kept. |
| Primary action | Remove from library again (C2 then applies) |
| Recovery | Removing it again completes the removal. Startup cleanup deletes the stranded staging files. Importing the same file again restores the book with its data. |
| Notes | Very rare. Listed so the copy never claims "Nothing was changed" when something did. It needs a distinct error from `BookRemovalService`, which is a code change, so it is a proposal, not part of this spec's required copy. |

### Edge cases

| Case | Behaviour |
|---|---|
| One book vs many | No difference to the flow. Removal is always one book at a time. |
| Very long title (e.g. 200 characters) | The menu header shows two lines, then "…" (as built). In the dialog body the full title wraps and the dialog scrolls. In the snackbar it is cut to two lines (S). |
| Very short title (e.g. "Ra") | Reads fine. The quotation marks keep it clearly a title. |
| No author | No effect. The author isn't used in this flow. |
| Large text (200%) | Dialog content scrolls. The buttons stack, with Remove book on top and Cancel below (decision 5). Every touch target stays at least 48 dp. The Details **Remove from library** button must not sit under the sticky Continue reading bar drawn in Figma: the list needs bottom padding equal to the bar's height. |
| Removing the book the Continue reading card shows | The card disappears with the book |
| A book that is in collections | The C1/C2 line "It will leave any collections it’s in" covers it. It is always shown, not only when the book is in a collection, so the copy stays fixed and testable (decision 2, 2026-12-03). |
| App sent to background mid-removal | Removal finishes or rolls back on its own (staging plus startup cleanup). There is no state for the person to see. |
| Offline | Not relevant. Removal never uses the network, and the flow's own copy never mentions the network. The shipped empty-library text in S2 ("…work offline") is a reassurance, not a network message. |

---

## 6. Copy table

`{title}` is the book's current title, inside curly quotes “ ”, as shipped.
Sentence case and British spelling throughout.

| # | Screen | Element | Copy | Screen-reader label (if different) | Limit | Notes |
|---|---|---|---|---|---|---|
| 1 | Library / collection | Book menu button (icon only) | — | More actions for {title} | — | Shipped. 48 × 48 dp. |
| 2 | Book menu | Header | {title} | — | 2 lines, then "…" | Shipped |
| 3 | Book menu | Remove action | Remove from library | — | 24 characters | Shipped. Danger colour plus bin icon, so colour isn't the only cue. The icon is hidden from screen readers. |
| 4 | Book menu (collection screen only) | Leave-collection action | Remove from this collection | — | 28 characters | Shipped. It sits above row 3, and the two must stay visually distinct. Only row 3 uses the danger colour. |
| 5 | Book details | Remove button | Remove from library | — | 24 characters | Shipped. Last item on the screen. At least 48 dp tall. |
| 6 | Confirm dialog | Title | Remove from library? | — | 24 characters | **Kept.** It matches the control that opened it, and the body names the book. Read first when the dialog opens. |
| 7 | Confirm dialog (C1, EPUB) | Body, paragraph 1 | “{title}” and its copy in Reado will be deleted, along with its reading progress, bookmarks, highlights, notes and quotes. This cannot be undone. | — | Scrolls | **Changed:** adds "notes and quotes". Quotes are deleted by cascade (schema §5.7), and the shipped copy didn't say so. Notes are named because people think of them separately from highlights, although a note is stored on its highlight. |
| 8 | Confirm dialog (C1, PDF) | Body, paragraph 1 | “{title}” and its copy in Reado will be deleted, along with its reading progress, bookmarks and quotes. This cannot be undone. | — | Scrolls | **Changed:** PDFs have no highlights or notes (PRD, schema §5.4), so they aren't mentioned. |
| 9 | Confirm dialog (C1, C2) | Body, paragraph 2 (C1) or 3 (C2) | It will leave any collections it’s in. Words you saved to your vocabulary are kept. | — | Scrolls | **New.** It says what happens to collections and that saved words are kept (schema §5.8, FR-ANNOT-06), so students aren't put off by a false fear. "Vocabulary" is the Saved tab's term. Always shown (decision 2, 2026-12-03). There is no backup hint (decision 3). |
| 10 | Confirm dialog (C1) | Body, last paragraph | The original file on your device is not affected. | — | Scrolls | **Kept as shipped.** It answers the most likely worry. |
| 11 | Confirm dialog (C2, EPUB) | Body, paragraph 1 | “{title}” and its reading progress, bookmarks, highlights, notes and quotes will be deleted. This cannot be undone. | — | Scrolls | **New variant.** There is no copy in Reado to delete. |
| 12 | Confirm dialog (C2, PDF) | Body, paragraph 1 | “{title}” and its reading progress, bookmarks and quotes will be deleted. This cannot be undone. | — | Scrolls | New variant |
| 13 | Confirm dialog (C2) | Body, paragraph 2 | To keep them instead, import the same file again. | — | Scrolls | New. It matches the Details missing-file notice. |
| 14 | Confirm dialog | Destructive button | Remove book | — | 16 characters | **Changed from "Remove"** (decision 1, 2026-12-03). A verb plus its object still makes sense when a screen reader reads the button alone ("Remove book, button"). Opened from a collection, it can't be mistaken for "Remove from this collection". Danger colour. Not the default focus. |
| 15 | Confirm dialog | Dismiss button | Cancel | — | 10 characters | Shipped. A standard label: nothing is lost, so no verb-and-object is needed. |
| 16 | Snackbar | Success | Removed “{title}”. | — | 2 lines, then "…" | **Kept.** No Undo action. |
| 17 | Snackbar | Error E1 | The book could not be removed. Nothing was changed. Try again. | — | 2 lines | **Changed:** adds "Try again." so the error says what to do next. Same pattern as Details' load error. |
| 18 | Snackbar | Error E2 (proposal) | The book could not be removed, and its file is now missing. Remove it again to finish. | — | 2 lines; 90 characters | Only if the service reports this case. Shortened to meet the 2-line snackbar rule. "Its reading data is kept" moved to Details (row 27/28), which is shown right after. |
| 19 | Progress dialog (reserved, not used in MVP) | Label | Removing “{title}”… | Removing {title} | 1 line, then "…" | Use only if removal is measured at more than about 1 second (state P). Announced when it appears. |
| 20 | Book details | Back (icon only, Figma) | — | Back | — | 48 × 48 dp |
| 21 | Book details | Edit (icon only) | — | Edit details | — | Shipped tooltip |
| 22 | Saved → Vocabulary | Word source after removal | {title as saved} (removed) | — | Row: 1 line | Shipped (`vocabularySourceText`). Listed here because removal triggers it. |
| 23 | Library (S2) | Empty state | Your library is empty / Import EPUB or PDF files from your device. They are copied into the app and work offline. / Import books | — | — | Shipped, unchanged |
| 24 | Library (S3) | No matches | No matching books / Try a different search or clear the filters. / Clear search and filters | — | — | Shipped, unchanged |
| 25 | Collection (S4) | Empty collection | No books in this collection / Add books from your library. / Add books | — | — | Shipped, unchanged |
| 26 | Book details (D-M) | Status chip | File missing | — (read within the heading group: "{title}, {author}, File missing") | 16 characters, 1 line | Danger colours (decision 6). Same words as the Library tile and row status, so the term is used consistently. |
| 27 | Book details (D-M, EPUB) | Explanation | It can’t be opened until you import the same file again. Its reading progress, bookmarks, highlights, notes and quotes are kept. | — | 160 characters; 3 lines at normal size | Muted caption, centred. **Replaces** the shipped notice ("The file for this book is missing, so it cannot be opened. Import the same file again to restore it; its reading progress, bookmarks and highlights are kept."). The chip now says "missing", and the data list now matches C2. |
| 28 | Book details (D-M, PDF) | Explanation | It can’t be opened until you import the same file again. Its reading progress, bookmarks and quotes are kept. | — | 160 characters; 3 lines at normal size | No highlights or notes for PDF |
| 29 | Book menu | Close (icon only) | — | Close | — | The redesign's Sheet header (`Show close` on). The shipped sheet has a drag handle instead. 48 × 48 dp. Swiping down or system back also closes the sheet. |
| 30 | Book menu | Details action | Details | — | 24 characters | Shipped, unchanged |
| 31 | Book menu | Edit action | Edit details | — | 24 characters | Shipped, unchanged |
| 32 | Book menu | Cover action | Change cover | — | 24 characters | Shipped, unchanged |
| 33 | Book menu | Collection action | Add to collection… | — | 24 characters | Shipped, unchanged. The "…" means a sheet follows. |
| 34 | Book menu | All action icons | — | Hidden; each row is read by its label | — | Decorative |
| 35 | Collection screen | App bar title | {collection name} | — | 1 line, then "…" (names up to 80 characters) | Shipped, unchanged (UI/UX §7.8) |
| 36 | Collection screen | Add books (icon only) | — | Add books | — | Shipped, unchanged. 48 × 48 dp. |
| 37 | Collection screen | Overflow (icon only) | — | More for {collection name} | — | Shipped, unchanged. 48 × 48 dp. |
| 38 | Collection screen | Overflow menu items | Rename / Delete | — | 12 characters | Shipped, unchanged. Delete opens the existing "Delete collection?" confirmation, which is outside this flow. |

### Full dialog text, as it reads (C1, EPUB, placeholder book)

> **Remove from library?**
>
> “Crime and Punishment” and its copy in Reado will be deleted, along with
> its reading progress, bookmarks, highlights, notes and quotes. This cannot
> be undone.
>
> It will leave any collections it’s in. Words you saved to your vocabulary
> are kept.
>
> The original file on your device is not affected.
>
> [Cancel] [Remove book]

### Full dialog text (C2, EPUB, file missing)

> **Remove from library?**
>
> “Crime and Punishment” and its reading progress, bookmarks, highlights,
> notes and quotes will be deleted. This cannot be undone.
>
> To keep them instead, import the same file again.
>
> It will leave any collections it’s in. Words you saved to your vocabulary
> are kept.
>
> [Cancel] [Remove book]

---

## 7. Accessibility checklist for this flow

- The dialog is announced as a dialog. The title is read first, then the
  body, then the buttons in visual order.
- The bin icons are decorative and hidden from screen readers. Each label
  already says "Remove".
- The danger colour is never the only cue: each control also has a word
  and an icon.
- Success and error snackbars are announced. Neither has an action, so they
  can time out without anyone missing an action.
- Every control is at least 48 × 48 dp, including the dialog buttons
  (side by side or stacked) and the Figma text-style Remove from library
  row.
- At 200% text: the dialog scrolls, the buttons stack with Remove book on
  top, and the Details button stays clear of the sticky Continue reading
  bar.
- With the file missing (D-M), "File missing" is read within the book's
  heading group, and the explanation follows as plain text.
- Focus after cancel or error returns to the control that opened the
  dialog. After a menu removal, focus moves to the neighbouring book.
