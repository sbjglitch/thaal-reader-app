# Implementation Plan --- Offline-First Ebook Reader

**Document version:** 1.0\
**Date:** 7 November 2026\
**Status:** Proposed delivery plan\
**Platforms:** Android first, iOS second\
**Framework:** Flutter\
**Primary language:** Dart

------------------------------------------------------------------------

## 1. Purpose

This document translates the product requirements and technical
architecture into an incremental implementation plan for the MVP.

The plan is designed for a small team or solo developer using Claude
Code. Work is divided into milestones with: - A clear objective. -
Concrete implementation tasks. - Dependencies and risk notes. -
Acceptance criteria. - Test expectations. - A definition of done.

Implement and verify one milestone at a time. Do not ask a coding agent
to generate the entire application in one pass.

## 2. Product scope

### 2.1 MVP scope

1.  Local library management.
2.  EPUB import and reading.
3.  PDF import and reading.
4.  Reading progress persistence and restoration.
5.  Reading status and recently opened books.
6.  Bookmarks.
7.  EPUB highlights and notes, subject to verified reader-engine
    support.
8.  Reading preferences.
9.  Full backup and restore.
10. Library-only backup and restore.
11. Offline operation without accounts or a backend.

### 2.2 Explicitly out of scope

-   Accounts, authentication, backend, cloud sync.
-   Online bookstore, discovery, or social features.
-   DRM/LCP-protected publications.
-   Audiobooks and TTS.
-   OCR.
-   Advanced PDF highlighting or annotation.
-   Desktop and web apps.
-   Automatic cloud backup.
-   Subscription or payment functionality.

Any scope change must be recorded in the PRD and reviewed for
architecture impact.

## 3. Delivery strategy

### Android-first, cross-platform from the beginning

Android is the first release target, but the project must remain an
Android+iOS Flutter project from the start.

This means: - Configure both platform targets during the foundation
milestone. - Keep iOS compiling throughout development. - Validate the
reader plugin on an iOS simulator during the technical spike. - Keep
business logic, UI, data models, backup format, and database
implementation shared. - Isolate native/plugin behavior behind app-owned
interfaces. - Do not postpone all iOS validation until after Android
release.

### Milestone sequence

``` text
M0  Technical spike and dependency validation
 ↓
M1  Project foundation and development workflow
 ↓
M2  Local database and file storage foundation
 ↓
M3  Import pipeline and library experience
 ↓
M4  Reader integration and reading experience
 ↓
M5  Bookmarks, highlights, and preferences
 ↓
M6  Backup and restore
 ↓
M7  Android MVP hardening and release
 ↓
M8  iOS completion and release
```

M0 is a hard gate. Do not implement the complete application until the
EPUB/PDF engine has been validated on both platforms or an acceptable
fallback has been documented.

## 4. Milestone 0 --- Technical spike

**Objective:** Prove that the chosen Flutter Readium integration can
support the required reading workflows on Android and iOS.

**Why this milestone matters:** The reader engine is the highest-risk
dependency. A package feature list is not sufficient evidence that the
required APIs, lifecycle behavior, and platform parity work in the
actual app.

### Tasks

#### Project and dependency validation

-   [ ] Create a minimal Flutter project.
-   [ ] Configure Android and iOS targets.
-   [ ] Add the selected `flutter_readium` release.
-   [ ] Pin the exact tested package version.
-   [ ] Follow the package's current Android Gradle, Kotlin, Activity,
    iOS deployment target, and CocoaPods requirements.
-   [ ] Record the native Readium versions and required platform
    configuration.
-   [ ] Build and launch the empty app on Android.
-   [ ] Build and launch the empty app on an iOS simulator.

#### EPUB validation

-   [ ] Import a local EPUB through the system document picker.
-   [ ] Copy it into app-private storage.
-   [ ] Open and render the EPUB offline.
-   [ ] Verify EPUB 2 and EPUB 3 sample files.
-   [ ] Verify table of contents and internal links.
-   [ ] Verify pagination and scrolling behavior where supported.
-   [ ] Change font size and reading theme.
-   [ ] Retrieve and serialize a reading locator.
-   [ ] Close and reopen the publication at the saved position.
-   [ ] Create a bookmark.
-   [ ] Create an EPUB highlight and verify that it can be restored.
-   [ ] Verify text selection behavior.

#### PDF validation

-   [ ] Import a local PDF.
-   [ ] Open and render it offline.
-   [ ] Test page navigation.
-   [ ] Retrieve and restore the current page/location.
-   [ ] Test different page sizes and a large PDF.
-   [ ] Open and close multiple PDFs to check resource cleanup.

#### Platform and lifecycle validation

-   [ ] Repeat critical EPUB/PDF tests on an iOS simulator.
-   [ ] Test app backgrounding and resuming.
-   [ ] Test closing and reopening the reader.
-   [ ] Test process termination and progress recovery.
-   [ ] Record any API or feature differences between platforms.

### Deliverables

-   Minimal reader prototype.
-   `READER_ENGINE_SPIKE.md` with tested package version, setup
    requirements, supported behavior, limitations, and screenshots/logs
    where useful.
-   App-owned reader service interface proposal.
-   Decision to proceed, mitigate, or change the reader integration.

### Acceptance criteria

-   Local EPUB and PDF files open offline on Android.
-   Critical EPUB/PDF flows are validated on iOS simulator.
-   Reading position can be saved and restored.
-   Required MVP bookmarks and EPUB highlights are demonstrated or a
    documented mitigation is approved.
-   The app can release reader resources without repeated-open memory
    growth or lifecycle failures in basic tests.
-   No unresolved blocker exists for a core MVP requirement.

**Exit gate:** If the plugin cannot provide the required behavior, stop
and evaluate a native bridge, an alternative maintained reader
integration, or a change in MVP scope before proceeding.

## 5. Milestone 1 --- Project foundation

**Objective:** Establish a maintainable Flutter codebase and repeatable
development workflow.

### Tasks

#### Repository and tooling

-   [x] Create the Git repository.
-   [x] Add Flutter project and platform folders.
-   [x] Configure `.gitignore`.
-   [x] Add a `README.md` with prerequisites and setup instructions.
-   [x] Add `CLAUDE.md` with project-specific coding rules.
-   [x] Configure Dart formatting and lint rules.
-   [x] Configure CI or a repeatable local validation script for
    formatting, analysis, and tests. (`tool/check.sh`; no CI yet.)
-   [x] Record Flutter and Dart SDK versions used by the project.
-   [x] Pin package versions and commit the lockfile.

#### Application structure

-   [x] Create the feature-oriented folder structure from
    `TECHNICAL_ARCHITECTURE.md`. (Folders are added as layers gain code;
    `domain/` and `data/` arrive with Milestone 2.)
-   [x] Configure Riverpod providers and dependency wiring.
-   [x] Configure `go_router`.
-   [x] Create app bootstrap and error handling.
-   [x] Create the application theme and typography foundations.
-   [x] Add app-level loading, empty, and error state patterns.
-   [x] Add logging that avoids book contents, notes, selected text, and
    private file paths.

#### Platform build

-   [x] Confirm Android debug build.
-   [ ] Confirm iOS simulator build. **Deferred:** iOS work is on hold
    by user decision (7 Nov 2026).
-   [x] Add app identifiers and display name.
    (Display name Reado since 28 Nov 2026; the application ID
    `com.sbjglitch.thaal` and the Dart package `thaal` keep the first
    name.)
-   [x] Configure required permissions and document-picker integration
    only as needed. (None needed yet; the release manifest requests no
    permissions. The document picker arrives with import.)
-   [ ] Confirm both targets continue to build after dependency changes.
    (Android only while iOS is deferred.)

### Deliverables

-   Clean Flutter project.
-   Working app shell on Android and iOS simulator.
-   Repeatable build, analyze, and test commands.
-   Repository instructions for Claude Code.

### Acceptance criteria

-   `flutter analyze` passes.
-   `flutter test` runs successfully.
-   Android debug build launches.
-   iOS simulator build launches.
-   No business logic depends directly on widget code or reader-plugin
    classes.

## 6. Milestone 2 --- Database and local storage foundation

**Objective:** Implement durable local persistence and safe app-private
file management.

### Tasks

#### Drift database

-   [x] Add Drift and the required SQLite runtime.
-   [x] Configure database creation for Android and iOS. (Android
    validated on a physical phone; iOS deferred.)
-   [x] Implement `books`.
-   [x] Implement `reading_progress`.
-   [x] Implement `bookmarks`.
-   [x] Implement `highlights`.
-   [x] Implement `collections`.
-   [x] Implement `collection_books`.
-   [x] Add foreign keys, checks, unique constraints, and indexes.
-   [x] Add typed enum and JSON converters.
-   [x] Set the initial schema version.
-   [x] Add explicit migration strategy.
-   [x] Add database tests using an in-memory or temporary database.

#### Storage service

-   [x] Resolve the app-private support/document directory.
-   [x] Create `library/books`, `library/staging`, and temporary work
    directories. (Each operation gets its own `staging/<operation-id>/`.)
-   [x] Implement safe relative-path generation and validation.
-   [x] Implement file existence and file-size checks.
-   [x] Implement SHA-256 hashing.
-   [x] Implement safe copy, move, and cleanup helpers.
-   [x] Implement startup reconciliation for abandoned staging files.
-   [x] Ensure file operations do not block the UI isolate.

#### Domain and repositories

-   [x] Define domain entities independent of Drift.
-   [x] Define repository interfaces.
-   [x] Implement Drift-backed repositories.
-   [x] Map Drift rows to domain models.
-   [x] Expose observable library queries through streams where
    appropriate.

### Deliverables

-   Working local database.
-   Storage service.
-   Repository layer.
-   Database schema tests.

### Acceptance criteria

-   All six tables can be created and queried.
-   Foreign-key cascades behave as specified.
-   Data persists after app restart.
-   Android and iOS use the same schema and repository contracts.
-   Publication file bytes are never stored in SQLite.
-   A failed file copy does not leave a completed book record.

## 7. Milestone 3 --- Import pipeline and library experience

**Objective:** Allow users to import publications and manage their local
library.

### 3.1 Import pipeline

-   [x] Integrate a system document picker for EPUB and PDF.
-   [x] Support selecting one or multiple files if reliable on both
    platforms. (Android; iOS deferred.)
-   [x] Validate file extension and content where possible.
-   [x] Handle unsupported formats and malformed files.
-   [x] Copy selected files into app-private staging storage.
-   [x] Calculate file size and SHA-256 checksum.
-   [x] Extract metadata using the reader integration where supported.
-   [x] Extract or generate a cover where supported. (EPUB covers via
    `flutter_readium`; this briefly opens the publication, so Milestone 4
    must not run import inspection while a reader session is open.)
-   [x] Create a stable UUID for each imported book.
-   [x] Move validated files into final storage.
-   [x] Insert the book record only after the import is ready.
-   [x] Clean up partial files and records after failure.
-   [x] Detect same-checksum imports and show a duplicate warning.

### 3.2 Library UI

-   [x] Build the library home screen.
-   [x] Build book grid and list presentation. (Choice persists in
    SharedPreferences.)
-   [x] Display title, author, format, cover, and reading status.
-   [x] Implement recently added sorting.
-   [x] Implement recently opened sorting. (Never-opened books sort
    last; `last_opened_at` is set once the reader exists in Milestone 4.)
-   [x] Implement title and author search.
-   [x] Implement format and reading-status filters.
-   [x] Add empty library state and import entry point.
-   [x] Add loading, error, and missing-file states.
-   [x] Build book details screen. (Tapping a book opens details until
    the reader exists.)
-   [x] Add remove/delete confirmation and clear file-deletion
    semantics. (One action, "Remove from library": it deletes the
    record, its reading data and the app's private copy; the user's
    original file is never touched. Two actions would behave the same,
    per DATABASE_SCHEMA.md §7.2.)

### Deliverables

-   Functional offline library.
-   Reliable EPUB/PDF import.
-   Book details and library search/sort/filter.

### Acceptance criteria

-   A user can import EPUB and PDF files without an account.
-   Imported files remain available after app restart.
-   Imported books open from app-private storage even if the original
    source is moved or deleted.
-   Duplicate imports are handled explicitly.
-   Failed imports leave no misleading library record.
-   Library UI remains responsive with a representative large library.
-   Missing or deleted files are surfaced as recoverable states.

## 8. Milestone 4 --- Reader integration and reading experience

**Objective:** Deliver the core reading experience for EPUB and PDF.

Carried over from Milestone 3 and done in 4a: tapping a library book opens
the reader, `last_opened_at` is set on open, the "reading progress" library
sort exists, and import cover extraction is skipped while a reader session
is open.

Split: **4a** (done) reader contract, adapter, session controller, EPUB/PDF
reading, TOC, progress persistence. **4b** (done) reading preferences:
EPUB theme (system/light/dark from the colour tokens), text size (80–200%)
and pages/scroll; PDF pages/scroll and fit width/whole page; reset to
defaults. Preferences are global (SharedPreferences) with no per-book
overrides. A change is applied to the engine first and saved only if the
engine accepts it; after an EPUB reflow the reader returns to the last
known position (spike finding 10). Text selection
uses the engine's native selection; it is ticked after an on-device check.

Reading status: an unread book becomes "reading" when it is first opened
and "finished" when the engine reports the end of the publication.

### 4.1 Reader abstraction

-   [x] Define an app-owned `PublicationReaderService` interface.
-   [x] Define app-owned reader event, error, position, and preference
    models. (`lib/services/reader/publication_reader.dart`; the
    interface is named `PublicationReader`. Preference models arrive in
    4b with the settings.)
-   [x] Implement a `flutter_readium` adapter.
-   [x] Keep plugin-specific models inside the adapter.
-   [x] Define reader open/close lifecycle.
-   [x] Define event subscription and cleanup behavior.
-   [x] Handle unsupported features and plugin errors without crashing
    the app.

### 4.2 EPUB reader

-   [x] Open a locally stored EPUB.
-   [x] Render publication content.
-   [x] Display and navigate table of contents.
-   [x] Support next/previous navigation.
-   [x] Support pagination/scroll mode where available.
-   [x] Support font size and reading theme controls.
-   [ ] Support text selection.
-   [x] Retrieve and serialize the reader locator.
-   [x] Restore the last saved locator.
-   [x] Handle malformed or unsupported EPUBs with a clear error state.

### 4.3 PDF reader

-   [x] Open a locally stored PDF.
-   [x] Render PDF pages.
-   [x] Support page navigation.
-   [ ] Display current page and total page count where available.
    (Current page shown; the 0.9.0 locator carries no total page count.)
-   [x] Save and restore the current PDF position.
-   [ ] Handle large files and memory pressure.
-   [x] Handle corrupt or unsupported PDFs.

### 4.4 Progress persistence

-   [x] Persist locator JSON through `ReadingProgressRepository`.
-   [x] Store supplementary page number and progression where
    meaningful.
-   [x] Debounce frequent position events.
-   [x] Save after meaningful navigation.
-   [x] Save after inactivity.
-   [x] Save when app enters background.
-   [x] Save when reader closes.
-   [x] Restore only after publication navigator is ready.
-   [ ] Test recovery after process termination.
-   [x] Update `last_opened_at` and reading status consistently.

### Deliverables

-   Functional EPUB reader.
-   Functional PDF reader.
-   Reliable reading-progress restoration.
-   Reader shell integrated with the shared Flutter UI.

### Acceptance criteria

-   EPUB and PDF open offline.
-   User can navigate through content.
-   Reading preferences apply where supported.
-   Progress survives app restart and process termination.
-   Reader resources are released on close.
-   Reader-plugin implementation details do not leak into domain or
    database layers.

## 9. Milestone 5 --- Bookmarks, highlights, and preferences

**Objective:** Add the personal reading tools required by the MVP.

### 5.1 Bookmarks

-   [x] Create a bookmark at the current reader location.
-   [x] Save the serialized locator.
-   [x] List bookmarks for a book.
-   [x] Navigate to a selected bookmark.
-   [x] Rename or edit a bookmark label.
-   [x] Delete a bookmark.
-   [x] Restore bookmarks after app restart.

Implementation notes (Milestone 5a):

-   The reader's top bar has a bookmark toggle and a Bookmarks button.
    The toggle is filled when a bookmark matches the current position
    (same chapter and progression within 0.001 for EPUB; same page for
    PDF). Tapping it there removes that bookmark, with undo.
-   The in-reader list shows the open book's bookmarks oldest first;
    choosing one moves the reader there after saving the current
    position. A bookmark whose location cannot be found is kept and the
    reader explains.
-   The Bookmarks tab lists every bookmark newest first. Opening one
    opens the reader at it (`/reader/<bookId>?bookmark=<id>`), or the
    book's details when its file is missing. Rename (blank clears the
    label, 100 characters at most) and delete with undo are on each
    row's menu.
-   Undo re-inserts the deleted record with its original id and dates.
-   Persistence across restarts comes from the database; it is covered
    by tests but still needs a check on the phone.

### 5.2 EPUB highlights and notes

-   [x] Validate highlight creation through the reader engine.
-   [x] Capture the selected text and locator where available.
-   [x] Apply an app-owned highlight color.
-   [x] Persist the highlight record.
-   [x] Reapply saved highlights when reopening a publication.
-   [x] Add and edit a note.
-   [x] List highlights and notes for a book.
-   [x] Navigate from a highlight list item to its location.
-   [x] Delete a highlight.
-   [x] Handle stale or unresolvable locators without deleting user
    notes.

Implementation notes (Milestone 5b):

-   Selecting text in an EPUB adds **Highlight** and **Note** to the
    system text menu. Highlight saves a yellow highlight; Note saves one
    and opens the editor. PDFs show no highlight controls.
-   Tapping a highlight opens the editor: the saved passage, colour
    (yellow, green, blue, pink; each named and marked with a check, not
    by colour alone), a note of up to 5,000 characters, Copy text, and
    Delete with undo. Save errors show inside the sheet.
-   The reader's Highlights button lists the book's highlights oldest
    first with note previews; choosing one moves there after saving the
    current position. A location that cannot be found keeps the
    highlight and explains.
-   Highlights are kept in the app schema and rebuilt as plugin
    decorations on every change and when the reader becomes ready (spike
    finding 12). Ones whose locator cannot be read are listed but not
    drawn.
-   The tints are defined in `lib/app/theme/highlight_colors.dart`; the
    UI spec gives no values for them.
-   Snack bars from inside the bookmark and highlight lists now appear in
    the sheet, so Undo can be tapped there.

Verified on the Android phone (8 Nov 2026): creating a highlight and a
note, editing, deleting with undo, and redrawing after reopening.

Known limitations:

-   The engine does not clear the text selection after Highlight or Note
    (spike finding 13); there is no API for it in 0.9.0. Tapping
    elsewhere clears it.
-   A passage repeated with identical surrounding text is anchored at its
    first occurrence (spike finding 11).
-   The library-wide highlights list (PRD FR-ANNOT-03, UI spec §7.9,
    P2) is not built; where it lives in the navigation is undecided.

PDF text highlighting remains out of scope unless the technical spike
establishes a stable, low-risk implementation and the PRD is updated.

### 5.3 Reading preferences

-   [x] Implement system/light/dark app theme.
-   [x] Implement reading themes supported by the reader engine.
-   [x] Implement font size controls.
-   [x] Persist preferences locally.
-   [x] Apply preferences on the next reader launch.
-   [x] Decide which preferences are global and which are per-book.
-   [ ] Keep device-specific preferences out of portable backups unless
    explicitly approved. (Milestone 6.)

Reading themes, EPUB text size, page layout and PDF fit were built in
Milestone 4 as global settings (none are per-book). After phone testing
(8 Nov 2026), paginated PDFs show one fixed page that swipes turn, and the page fit
choice is hidden on Android because the engine ignores "whole page" (see
READER_ENGINE_SPECIFICATION.md §8.2).

Implementation notes (Milestone 5c):

-   Settings has an Appearance section with Theme: System / Light /
    Dark, stored as `app.theme` in SharedPreferences (default System;
    an unknown value reads as System). The app switches only after the
    value has been saved; a failed save keeps the current theme and
    says so.
-   The reader's "System" reading theme now follows the app's
    appearance rather than the device's (UI/UX §3.4: "follows the
    application/system theme"). Light and Dark reading themes are
    unchanged.
-   Other suggested Settings sections are not shown yet: reading
    defaults live in the reader settings sheet, backup arrives with
    Milestone 6, and app version needs a new dependency.

Verified on the Android phone (8 Nov 2026): switching System / Light /
Dark, and the choice kept after restarting the app.

### Deliverables

-   Bookmark management.
-   EPUB highlight and note management.
-   Persistent reading preferences.

### Acceptance criteria

-   Bookmarks and EPUB highlights survive app restart.
-   Selecting a bookmark/highlight navigates to the saved location when
    the locator remains valid.
-   Notes remain available even if a highlight cannot be reapplied.
-   Preference changes persist and apply consistently.


## 10. Milestone 6 --- Backup and restore

**Objective:** Give users a portable way to protect and migrate their
library.

Implement according to `BACKUP_FORMAT.md`.

### 6.1 Export

-   [x] Implement backup domain models independent of Drift.
-   [x] Implement JSON serializers for each dataset.
-   [x] Implement manifest generation.
-   [x] Implement full backup export.
-   [x] Implement library-only backup export.
-   [x] Include publication files and covers for full backups.
-   [x] Calculate SHA-256 and sizes for every declared entry.
-   [x] Build ZIP archives in a temporary workspace.
-   [x] Re-open and validate the completed archive.
-   [x] Export through the platform save/share flow.
-   [x] Clean up temporary files after success or cancellation.

Implementation notes (Milestone 6a):

-   Settings has a Data section with "Create full backup" and "Create
    library-only backup" (Android only, while iOS is on hold). Each
    explains what the backup includes and that it is not encrypted, and
    offers "Include settings" (default on).
-   The archive is built in a staging area: manifest first, then the
    datasets, then each publication and its cover, stored without
    compression (`archive` 4.6.0). Archive work and hashing run on a
    background isolate.
-   Publication files are archived straight from the library rather than
    copied into the workspace first (BACKUP_FORMAT.md §7.1 step 3). Each is
    hashed first and compared with the library's stored checksum; the
    finished archive is then reopened and every entry rehashed, so a file
    that changed during the export still fails the backup.
-   A full backup stops if any book's file is missing or no longer matches
    its stored checksum, and lists those books with an offer to create a
    library-only backup instead. Partial full backups are not supported.
-   Saving uses the system Save dialog (`ACTION_CREATE_DOCUMENT`) through a
    small channel in `MainActivity`; the app gets access to the chosen
    file only and needs no permission. A failed write removes the partial
    file where the provider allows it.
-   The archive verifier (`verifyBackupArchive`) is the same one restore
    will use: limits, entry types, paths, duplicates, manifest structure,
    and size and SHA-256 of every entry. Dataset contents are parsed in
    Milestone 6b.

Verified on the Android phone (8 Nov 2026): a full backup (2 books,
9.5 MB, about 5 s) and a library-only backup (7.9 KB) saved to Downloads
through the Save dialog with the `.readerbackup` name kept. Both pulled
files passed `verifyBackupArchive`, with the expected entries, counts and
allowlisted settings, and the staging area was empty afterwards.

Known limitations:

-   A backup that is being created cannot be cancelled except at the Save
    dialog.
-   If Android recreates the activity while the Save dialog is open, that
    backup is abandoned; its workspace is removed by startup staging
    cleanup.

### 6.2 Restore

-   [x] Select a backup through the system document picker.
-   [x] Inspect archive entries before extraction.
-   [x] Validate paths, duplicate entries, sizes, and resource limits.
-   [x] Validate manifest and format version.
-   [x] Verify entry sizes and SHA-256 hashes.
-   [x] Parse and validate all JSON datasets.
-   [x] Validate relationships and referenced book IDs.
-   [x] Stage publication files in app-private storage.
-   [x] Show a restore preview.
-   [x] Implement conservative merge conflict behavior.
-   [x] Implement replace mode only if safe recovery is complete;
    otherwise defer it. (Deferred: merge only.)
-   [x] Commit database and file changes using a recoverable workflow.
-   [x] Recover or roll back interrupted restore operations.
-   [x] Clean up staging files.

Implementation notes (Milestone 6b):

-   Settings > Data > Restore backup. The file is checked (archive,
    checksums, datasets, references) before anything changes, then a
    preview shows the backup type and date, what will be added, books
    already present, conflicts that will be skipped, and, for a
    library-only backup, that its books will show "File missing".
-   Merge rules (BACKUP_FORMAT.md §8.3, conservative): a book with the
    same id and file is kept and its new bookmarks, highlights and
    collection memberships are added; a book with the same id but a
    different file, or the same file under another id, is skipped and
    named. Collections with the same id but another name, and bookmarks
    or highlights whose id exists with different content, are skipped
    and counted. A book's current reading position is always kept.
    Nothing in the library is changed or removed.
-   Settings from the backup are applied only if the user ticks "Apply
    settings from the backup" (default off), and only allowlisted, valid
    values.
-   Commit: each new book's files are extracted into its own staging area
    and hashed again while written; a journal (`restore-journal.json`)
    lists those books; their directories are moved into `books/`, checked,
    and then every record is inserted in one transaction. A failure
    removes the moved directories. At startup, a leftover journal means
    the app stopped mid-commit: directories of books without a record
    are removed, so the library is as before or fully restored.
-   Relink: importing a file whose checksum matches a book with a missing
    file puts the file back for that book (and extracts a cover if it has
    none), keeping its reading data. The import reports "Restored the
    file for 1 book."

Verified on the Android phone (8 Nov 2026): choosing the full and the
library-only backups made in 6a passed every check (full: 0.6 s) and
showed "Nothing to restore", since both books were already in the
library; the library, staging area and journal were unchanged. After
removing the PDF book, restoring the full backup added it back with its
bookmark and reading position (inspect 0.2 s, restore 0.2 s): the file's
SHA-256 matched its record, the other book's highlight and progress were
untouched, and the staging area was empty with no journal left. A
library-only restore followed by a relinking import has not yet been run
on the phone.

Known limitations:

-   Replace mode is not offered.
-   The document picker copies the backup into the app cache before it is
    read, so a full restore temporarily needs space for the backup, its
    extracted books and the library.
-   Conflicting books cannot yet be imported as separate copies from the
    restore preview.
-   A restore cannot be cancelled once it has started.

### 6.3 Cross-platform verification

-   [ ] Create an Android full backup and restore it on Android.
-   [ ] Create an Android backup and restore it on iOS.
-   [ ] Create an iOS backup and restore it on Android.
-   [ ] Verify metadata, collections, progress, bookmarks, and
    highlights.
-   [ ] Verify publication file checksums.
-   [ ] Verify missing-file behavior for library-only backups.

### Deliverables

-   Full backup.
-   Library-only backup.
-   Validated restore flow.
-   Cross-platform backup compatibility tests.

### Acceptance criteria

-   Backup creation works offline.
-   Invalid archives are rejected before the current library is changed.
-   Restore conflicts are visible and do not silently overwrite user
    data.
-   Failed restores leave the current library usable.
-   Full backups restore files and library data.
-   Library-only backups restore metadata and clearly mark publication
    files as missing.
-   Cross-platform round-trip tests pass.

## 11. Milestone 7 --- Android MVP hardening and release

**Objective:** Prepare the Android app for real-world use.

### Quality and usability

-   [x] Review all loading, empty, error, and confirmation states.
-   [x] Test accessibility labels, semantics, contrast, and text
    scaling.
-   [x] Test narrow and large Android screens.
-   [x] Test system theme changes.
-   [x] Review import and delete confirmation copy.
-   [ ] Verify app behavior in airplane mode.
-   [x] Review privacy disclosures and permissions.

Progress (7a, 8 Nov 2026):

-   Release permissions: flutter_readium declares network, foreground
    media playback, notification and download permissions, a cleartext
    traffic flag and an exported media service for its read-aloud,
    audiobook and remote-publication features. Reado uses none of them,
    so the app manifest removes them; the release APK now requests no
    permissions at all. Debug and profile builds keep INTERNET for the
    Flutter tool. The WebView opts out of usage metrics and Safe
    Browsing. Re-check the merged manifest when upgrading
    flutter_readium. Re-checked 29 Nov 2026: still no permissions; Media3's
    exported `BluetoothValidationActivity` (open only to the system) is
    now removed too, leaving the launcher and AndroidX's profile receiver
    as the only exported components.
-   Android backup: off (decided 8 Nov 2026). `allowBackup="false"` and
    data extraction rules exclude everything from Google cloud backup
    and device-to-device transfer, so the library never leaves the
    device; people move it with Reado's own backup file. Mention this in
    the store listing's privacy information.
-   Temporary files: none left in the app cache or staging area on the
    phone after imports, backups and restores.
-   Logs: fields are ids, counts, formats and outcomes; paths and long
    text are redacted by the logger, and release builds log warnings and
    errors only.
-   Accessible labels: every icon button has a tooltip; book covers are
    decorative and excluded from semantics, with the title read instead.
-   Small phone with large text: widget tests render the library (list
    and grid, empty, error, missing file), book details, reader (open,
    contents, problems), bookmarks, settings and the restore preview at
    320×568 with 200% text; nothing overflows.
-   Release build on the phone (8 Nov 2026): with no permissions and
    R8 shrinking, importing an EPUB, reading it and adding a bookmark
    worked; the position and bookmark were saved, the log showed no app
    errors and no blocked network calls. A PDF has not yet been opened
    in a release build.
-   Still to do on the device: airplane mode, TalkBack, a tablet-size
    screen and system theme changes.

Polish review, phase 1 (28 Nov 2026): states and wording of the screens
added since 7a (collections and a collection's books, add to
collection, the book picker, edit book, custom covers and the PDF page
chooser, reader search and contents, cropped PDF pages). Each has
loading, empty, error (with retry where it helps) and not-found states;
every failure message says nothing was changed; processing shows
progress and blocks repeats (import button, cover progress dialog, edit
book while saving); leaving unsaved edits asks first. The Contents
button appears only when a book has a table of contents. The import
progress, duplicate, failure and remove-book wording was re-read and
kept: it names what is deleted and that the original file is not
touched. No changes were needed.

Polish review, phase 2 (28 Nov 2026): accessibility. Widget tests now
check Flutter's Android guidelines (48-point touch targets, a spoken
name for every target, text contrast) on every screen added or changed
since 7a and on the library, book details and reader controls (light,
sepia and dark); text scaling stays covered by the 200% small-phone
tests. Fixed: a library or collection row read its text apart from the
tap that opens the book, so they are now one item; the library grid's
"More actions" button and the highlight colours were raised to 48
points (the grid's status row is 48 tall, at the user's choice); the
page overview's background is hidden from screen readers, which use its
buttons; the PDF selection handles' touch area is 48; the cover page
chooser's spinners are labelled and its progress dialog is announced.
Known gap: PDF text selection needs a long press and handles, which
screen readers cannot do (UI_UX_SPECIFICATION.md §12). TalkBack on a
device is still to do.

Polish review, phase 3 (29 Nov 2026): screen sizes and theme. Small
phones: the 320×568, 200% text tests now also cover collections, the
book picker, add to collection, the cover chooser and page chooser, the
highlight editor and list, and the backup dialogs; the highlight
editor's buttons overflowed and now wrap. Large screens: at the user's
choice, text-heavy screens (settings, book details, edit book, the
library list, the Saved lists, collections) and the empty and error
states keep to 640 points, centred, on tablets and in landscape; the
lists still scroll from the margins. Sheets and dialogs were already
640 at most, and the library grid grows to eight columns. Lists and the
grid now keep clear of a camera cutout at the side in landscape. Tests
render a 1280×800 tablet and an 800×360 landscape phone with a cutout,
including the reader's controls, contents and settings. Theme: tests
switch the device between light and dark while the app is open; System
follows it, Light and Dark stay, an open book's "System" reading theme
follows it, and a fixed reading theme does not change. PDF pages have
no System choice and keep their Light or Dark; their bars follow the
app. Not yet checked on the emulator or a device (the emulator would
not start): rotating an open EPUB and PDF, switching dark mode while
reading, and a tablet-size screen.

Polish review, phase 4 (29 Nov 2026): offline, privacy and the name.
The docs now call the app Reado; the application ID, the Dart package
and the repository keep the first name, Thaal. The store listing and
draft privacy policy cover quotes, saved words and their sentences, the
built-in dictionary (no internet), chosen covers and copying to the
clipboard, and say backups do not yet include quotes or saved words; the
backup explanation in the app says so too, at the user's choice. The
release APK requests no permissions; Media3's unused exported
`BluetoothValidationActivity` is now removed (RELEASE.md lists how to
check exported components). A test fails if app code imports a network
package or opens a connection, or if a dependency is added without
review. Airplane mode is still to check on a device (the phone was not
connected and the emulator would not start), so that item stays open.

### Reliability

-   [x] Test app process death during reading.
-   [x] Test app process death during import.
-   [x] Test app process death during backup and restore.
-   [x] Test insufficient storage.
-   [x] Test missing or externally removed files (library-only restore
    shows "File missing"; re-importing the file relinks it).
-   [x] Test corrupted EPUB/PDF files.
-   [x] Test corrupted backup archives.
-   [ ] Test database migration from the prior released schema.
-   [x] Test repeated reader open/close cycles.
-   [x] Test large libraries and representative large publications.

Phone session (7b, 8 Nov 2026, debug build, synthetic test files). The
app was force-stopped over adb at the moment an operation was in
progress, then relaunched; after each step every book file matched its
stored checksum and no reading data pointed at a missing book.

-   Import of a 320 MB PDF killed after the copy: no book added.
-   Full backup killed while the archive was written: library unchanged,
    nothing saved to Downloads.
-   Restore commit: a kill on the journal's appearance landed after the
    commit (it takes well under 100 ms), so the restore completed; a
    full restore of a 300 MB EPUB took 4.8 s. Recovery was tested by
    recreating the state a mid-commit crash leaves (a moved-in book
    directory without a record, plus the journal) with the app stopped:
    on launch it removed that directory, kept the journal's book that
    had a record, and removed the journal and staging areas.
-   Broken files (empty, random bytes, text named .pdf, truncated EPUB
    and PDF, a ZIP that is not an EPUB) were refused; nothing was added.
-   Damaged backups (truncated, one flipped byte, random bytes) were
    refused before anything changed.
-   Library-only restore brought a removed book back as "File missing";
    importing the same file relinked it, keeping its id and checksum.
-   Large files: a 300 MB EPUB imported in 5.3 s.
-   Finding: an interrupted operation's staging files (here 320 MB) stay
    until a launch at least an hour later, because startup cleanup only
    removed entries older than an hour. Fixed: startup now clears all of
    `staging/` (DATABASE_SCHEMA.md §12).
-   Process death while reading: the app was force-stopped 6 s after
    the last page turn; page 7 had been saved and the PDF reopened on
    page 7.
-   Repeated open/close: 10 EPUB and 10 PDF sessions in a row. No
    errors; every PDF reader fragment was released (only the Flutter
    fragment remained). Total memory rose about 35 MB over the first
    measurement, much of it the WebView loading for the first time,
    and did not grow per session; 3 WebView objects were still
    awaiting garbage collection.
-   Large library: with 1,000 synthetic book records added, cold start
    on the debug build was 3.35--3.48 s, against 3.1--3.7 s with
    5 books. Launch timing against the 3 s target belongs to the
    profile-build performance pass.

Emulator session (9 Nov 2026, Pixel 10 emulator, Android 17, debug
build). Storage was filled with a placeholder file.

-   Backup (full and library-only) with no free space: refused in
    under 0.4 s with "There is not enough storage for the backup.
    Nothing was saved."; the staging area was empty afterwards.
-   Reading with no free space: the reader kept working; progress
    saves failed and were logged as warnings, with no message shown.
    Once space was freed the next page turn saved, and the database
    passed an integrity check.
-   Import with room for the picker's copy but not for Reado's: refused
    with "There is not enough free storage on this device."; nothing
    was left in staging, and the picker's copy was released.
-   With space freed, the 320 MB PDF imported in 12 s.
-   Finding: when there is not even room for the file picker's own copy
    in the app cache, `android_file_picker` 2.1.3 fails the pick with a
    `PlatformException` (`unknown_path`) and drops the out-of-space
    cause, and Reado said "The file picker could not be opened.", which
    was misleading. Fixed: the picker wrapper maps that code to
    `PickedFilesUnreadable`, and the library shows "The file could not
    be copied. Check that there is enough free storage and try again."
    (verified on the emulator; the partial copy is cleared).
    Remaining limitation: when several files are picked and only some
    fail to copy, the plugin silently returns the others, so Reado
    cannot report the missing ones.

Emulator session (10 Nov 2026, same emulator and build), with the same
1,000-record test database (1,005 books, all "File missing" because
their files were never copied in):

-   Library list and grid scrolled through repeated flings with no
    errors or layout overflows in the log.
-   Search for a number unique to one title returned exactly that book.
-   Sort by title with the PDF and Finished filters showed the same
    first titles, in the same order, as the matching database query
    (87 books). Clearing the filters restored the full list.
-   Frame timing was not measured: debug builds are not representative
    (`TESTING_STRATEGY.md` §8), and it belongs to the profile pass.

### Reader additions (user request, 10 Nov 2026)

Added before release at the user's request, one phase at a time, each
checked against flutter_readium 0.9.0 first. A UI review of the whole
app follows them.

-   [x] Phase 1: sepia and twilight reading themes (EPUB; PDF pages
    have no colour setting). Shown as chips with colour swatches.
-   [x] Phase 2: page margins and text alignment (EPUB). Margins are a
    slider (50--200 % of the engine default); alignment is Original,
    Left or Justified. A forced alignment turns off the book's own
    styles, so the engine's defaults apply instead; on the emulator
    this also turned on hyphenation. "Original" restores the book's
    styles.
-   [x] Phase 3: font face (EPUB): Original, Serif or Sans-serif, using
    the device's generic families, so no fonts are bundled. "Original"
    sends no family, which restores the book's fonts. Bundled fonts can
    be added later.
-   [x] Phase 4: bottom scrubber to jump through the publication
    (EPUB and PDF). PDF jumps land on the exact page shown ("Page N of
    M"). EPUB jumps use a chapter map rebuilt from the ZIP directory,
    because the engine only jumps within the open chapter; the
    percentage shown afterwards can read slightly low (see
    READER_ENGINE_SPECIFICATION §7.3). Checked on the emulator with the
    2,000-page PDF and the test EPUB. The scrubber is inset from the
    screen edges so it does not trigger Android's back gesture. Its
    track is faint on light pages; that is for the UI pass.
-   [x] Phase 5: text search (EPUB; the engine refuses PDF search on
    Android, so it is hidden for PDF). The search button sits in the
    bottom bar, because the top bar is full at phone width. The search
    runs when the query is submitted. Results show the text around the
    match and its chapter; opening one underlines the match. The last
    search is kept while the book is open. Checked on the emulator: 5
    matches for "paragraph 12" in the test EPUB, the jump and the
    underline, and 1,800 matches for "text" in under 2 seconds.
-   [x] Phase 6: brightness slider in the reader (EPUB and PDF, in
    Reading settings). It sets the brightness of the app's own window
    (`WindowManager.LayoutParams.screenBrightness`) through a small
    `com.sbjglitch.thaal/brightness` channel in `MainActivity`. That
    needs no permission and never changes the device setting. "Match
    system brightness" is on by default. A chosen level applies only
    while a book is open, is remembered on the device, and is not backed
    up. Checked on the emulator: no override until the slider is
    dragged; after a drag the window override was 0.12 (dumpsys); it
    was cleared in the library, restored on reopening the book, kept
    across Home and back, and cleared again by the switch. iOS is
    deferred, and the control is hidden there.

### Collections (user request, 11 Nov 2026)

The Collections tab was a placeholder. Built after the UI review, before
the UI fixes, at the user's request. It uses the existing `collections`
and `collection_books` tables, so the database and backup formats are
unchanged.

-   [x] Collections tab: collections by name with book counts, a New
    collection action (app bar and empty state), and Rename and Delete
    in each row's menu. Names are trimmed, cut at 80 characters, and may
    repeat. Deleting asks first and says the books stay in the library.
-   [x] Collection screen (`/collections/:collectionId`): its books in
    the order they were added, opening the reader (or details when the
    file is missing). Add books opens a searchable picker of the whole
    library with a checkbox per book. Rename and Delete are in the app
    bar menu; a deleted collection shows "Collection not found".
-   [x] Book menu: "Add to collection…" (library and collection
    screens) opens a sheet with a checkbox per collection and a New
    collection row that creates one and adds the book. On a collection
    screen, "Remove from this collection" removes the book with Undo.
    Each change is saved at once; failures are reported and nothing is
    shown as changed.

### UI fixes (user request, 11 Nov 2026)

Fixes from the UI review of the whole app, after Collections.

-   [x] Opening a book while a reader is already open or opening is
    ignored (`openReader` in `router.dart`), so a quick double tap cannot
    stack two readers.
-   [x] The reader opens with its controls hidden, so the top bar no
    longer covers the first lines (user's choice over reserving space
    for the bars).
-   [x] EPUB reader bars, the status bar and the gesture area take the
    reading theme's colours; PDF keeps the app's colours.
-   [x] The reading settings sheet opens at half height over an
    undimmed page and can be dragged up.
-   [x] Sliders have a visible track in every theme (app-wide
    `SliderTheme`). The brightness slider is muted and reads "Auto"
    while matching the system, and shows the percentage otherwise.
-   [x] Contents marks and scrolls to the chapter being read.
-   [x] The search results and contents lists clear the gesture bar.
-   [x] PDF reading settings use a tune icon instead of "Tt".
-   [x] Library sheets (sort and filter, book actions) open above the
    bottom navigation; the sort and filter sheet spans the screen.
-   [x] Grid titles use the full cell width; the menu button sits
    beside the format line.
-   [x] Settings has an About section: version, a privacy note and
    open-source licences.

### Library redesign (user request, 11 Nov 2026)

The home screen rebuilt to the user's design (Paper, "01 Library"). The
user chose to apply its palette to the whole app and to bundle its fonts.

-   [x] Warm paper-and-ink palette for every screen in light and dark,
    with a new decorative `accentWarm` token. The Light and Dark reading
    themes follow it.
-   [x] Fraunces (titles) and Inter (everything else), bundled as
    variable fonts with their OFL licences listed under Open-source
    licences. No network use.
-   [x] Large serif titles on the four tabs; a dark pill Import button.
-   [x] Search folds into an icon beside sort and filter and the layout
    switch.
-   [x] Grid by default, with drawn book covers (cloth colour from the
    book's id, spine, title, author, PDF tag) and a status line with a
    menu button under each.
-   [x] Bottom navigation with drawn line icons and a warm pill for the
    selected tab.
-   [x] Checked on the emulator in light and dark: library grid and
    list, search, Collections and Settings. Not yet checked on the phone.

### Feedback round 1 (user request, 12 Nov 2026)

From a day of use. Done one phase at a time.

-   [x] A. Edit book: title, authors and language from the book menu
    and details screen (`updateBookDetails` writes only those fields).
    Language is chosen from a built-in list and stored as a code.
    Relinking a missing file and merge restore keep the edits.
-   [x] B. Change cover for EPUB and PDF: an image from the phone or,
    for PDF, a page of the book (drawn by Android's `PdfRenderer` over
    a platform channel); reset to the original cover. The new cover is
    made in staging, moved in under a new name, then the record is
    updated; the old file is deleted last. Known limitation: a restored
    backup treats a custom cover as the book's own.
-   [x] C. Separate top and bottom margins for EPUB: their own slider
    (`reader.epub.verticalMargins`, 0--64 dp, backed up), applied as
    padding around the reader view in the page colour. Changing it can
    move the place by up to one page (engine re-pagination; see UI/UX
    §7.6).
-   [x] D. PDF Light and Dark themes; Dark inverts the page, with a
    per-book choice between inverting everything and keeping picture
    hues. The check passed (READER_ENGINE_SPIKE.md finding 18): a
    Flutter colour filter over the engine's view. `reader.pdf.theme` is a
    backed-up setting; the picture choice is `books.pdf_dark_style`
    (database version 2, carried in backups). Checked on the emulator;
    a physical-device check is still due.
-   [x] E. Page turn transitions for EPUB and PDF, built in steps (the
    user's choices, 12 Nov 2026: Slide refined, Cover and Page curl;
    the page follows the finger and edge taps turn too; a page overview
    like the one in the user's video):
    -   [x] E1. Groundwork: the app takes swipes and edge taps
        (`PageTurnGestures`) and plays its own slide over the engine
        (`PageTurnTransition`; READER_ENGINE_SPIKE.md finding 19).
        Checked on the emulator; the turn delay on a physical device is
        still to be measured.
    -   [x] E2. Page overview: a tap zooms the page out to a card with
        its neighbours; swipe through cards, scrub with a marker for
        where you started, tap a card to read. PDF cards show real
        pages (`PdfPagePreviews`); EPUB cards show pages seen in the
        session (`VisitedPages`), others are blank. Checked on the
        emulator. Known limitation: while scrubbing a PDF quickly, the
        middle card can stay blank until the page under the thumb is
        drawn.
    -   [x] E3. Slide, refined: the page follows the finger, in reading
        mode and in the overview; let go early, it slides back and the
        engine is turned back. Checked on the emulator, where the slow
        engine can leave a blank incoming page showing for about 2.5 s;
        not yet checked on a phone.
    -   [x] E4. Cover (`PageTurnStyle.cover`), with the moving page's
        shadow; reading turns only, the overview keeps sliding. Checked
        on the emulator in both directions with the style switched on
        temporarily; the reader uses Slide until the E6 setting.
    -   [x] E5. Page curl, a fragment shader (`shaders/page_curl.frag`).
        Checked on the emulator forward (drag) and back (edge tap) with
        the style switched on temporarily; the reader uses Slide until
        the E6 setting. On the emulator a backward curl starts only
        after the engine has shown the previous page (about 2--3 s).
    -   [x] Fix (the user's report, 12 Nov 2026): during a Curl or Cover
        tap turn the page after the right one showed for a moment, as
        the pages under the turn were counted from the engine's newly
        reported page before the turn had landed. Checked on the
        emulator (PDF, page by page in order).
    -   [x] Fix (13 Nov 2026): the engine also reports the old page
        again during its slide, which showed the old page under the
        curl for a second or two; the pages under a turn are now taken
        once as it starts. PDF pages around the one shown are drawn
        ahead at screen width, so a tap turn has the right page at once.
        Checked on the emulator (PDF, Curl, both directions). Measured
        on the phone (debug build, 27 Nov 2026, 13 turns): forward curls
        start 21--141 ms after the tap and the engine settles under the
        drawn page about 0.25 s after the curl; turning back waited
        about 0.6 s for the engine before unrolling.
    -   [x] Fix (27 Nov 2026): turning back with the curl unrolls the
        drawn previous PDF page at once instead of waiting for the
        engine; drawn pages no longer show a card edge while reading.
        Measured on the phone (debug build, 17 PDF turns both ways):
        every turn finished in 534--665 ms, against about 0.9 s for
        turns back before, and curls started 18--50 ms after the tap.
    -   [x] Fix (the user's report, 27 Nov 2026: turns and the tap to
        show the controls felt laggy). PDF turns jump to the page
        instead of playing the engine's slide (`PdfPageTurns`); the
        check that the engine has settled waits for the app's animation
        to finish; the live view is hidden by covering, never by
        opacity; the PDF colour filter adds no layer in the light theme,
        the overview's cards are recoloured as painted, and a dark PDF
        page zooms as its drawn card. Measured on the phone (profile
        builds, Perfetto): turns 0.34--0.49 s (0.53--0.67 s before),
        with the 100--150 ms frame at the end of each turn gone; frames
        of the dark-theme controls zoom on budget 81% (54% before), up
        to 227 ms frames gone, one 17--25 ms frame left as the zoom
        ends. Hiding the status bar later made no difference and was
        not kept.
    -   [x] PDF margin cropping and zoom (the user's request, 27 Nov
        2026, after comparing a page with ReadEra; Android). The app
        draws PDF pages itself (`PdfRenderer` sessions), finds the
        book's printed area on 12 sample pages (odd and even pages
        apart, outliers left out, nothing printed ever cut off) and
        shows the current page cropped over the hidden engine view; turns,
        the overview and the scrubber use the cropped drawings. "Crop
        margins" setting, on by default, backed up
        (`reader.pdf.cropMargins`). Its own pinch zoom up to 5 times,
        redrawn sharp once still, panned with one finger; turns only at
        normal size. Links in the PDF do nothing while cropping (accepted
        for now). Checked on the emulator (2,000-page PDF, debug build):
        crop found in 1.0--2.0 s, text fills the width, turns, overview,
        setting on and off, pinch, sharp redraw, pan and turning after
        zooming back out. Measured on the phone (debug build, 28 Nov
        2026, 44 turns both ways and 10 zooms): crop found in 0.23 s;
        40 turns settled in 0.32--0.59 s and 4 in 0.77--1.57 s; the
        sharp part of a zoomed page drawn in 142--185 ms (1080 pixels
        wide); no warnings or errors logged.
    -   [x] E6. A "Page turn animation" setting (Slide, Cover, Curl,
        None), one for both formats (`reader.pageTurn`), backed up.
        Checked on the emulator (choosing Curl in the reading settings
        curls the next turn).

-   [x] F. Reading screen (the user's notes, 12 Nov 2026):
    -   [x] F1. The status bar is hidden while reading and comes back
        with the controls (`SystemBars`); the page keeps its size, so
        the book is not laid out again. Checked on the emulator,
        including leaving the book and returning to the app.
    -   [x] F2. A dim footer with the percentage and the page (PDF) or
        location (EPUB, Readium's position number; the total comes from
        the app's map of Readium's positions, `EpubProgressionMap`).
        Shown only, nothing stored. Checked on the emulator with an
        EPUB and a dark PDF.

### Release preparation

-   [x] Configure app icon and launch screen. Launch screen: the app
    background colour, light and dark, with the icon on Android 12+.
    Icon: the user's artwork (`branding/app_icon.png`, 11 Nov 2026) as
    an adaptive icon, generated by `tool/make_android_icons.swift`.
    Checked on the emulator (Android 17): app drawer, app info and
    splash. No monochrome layer yet, so Android 13+ themed icons show
    the colour icon.
-   [x] Configure package/application ID (`com.sbjglitch.thaal`).
-   [x] Configure signing and release build. Release builds use the
    upload key from `android/key.properties` (git-ignored) and fall back
    to the debug key with a warning; verified with a throwaway key. The
    real upload key is still to be created (`docs/RELEASE.md` §1).
-   [x] Verify app version and build number (`1.0.0+1` from
    `pubspec.yaml`).
-   [ ] Prepare store listing assets and privacy information. Draft
    listing text, data safety answers and privacy policy are in
    `docs/RELEASE.md`; the icon, feature graphic, screenshots and a
    hosted policy URL are still needed.
-   [ ] Run release-mode smoke tests.
-   [ ] Create a release candidate.
-   [ ] Resolve all critical and high-severity defects.
-   [ ] Publish to an internal/closed testing track before public
    release.

### Deliverable

Android MVP release candidate and release package.

### Acceptance criteria

-   No known critical data-loss or restore-corruption issue.
-   Core workflows pass on representative Android devices.
-   Offline behavior is verified.
-   Release build installs and runs successfully.
-   User data survives app updates and database migrations.

### Quotes, vocabulary and dictionary (added 28 Nov 2026)

Added to the scope at the user's request, before the rest of the polish
review. Decisions: quotes and words live in a **Saved** tab (formerly
Bookmarks) with Bookmarks, Quotes and Vocabulary sections; a quote is
not marked in the book's text; a vocabulary entry keeps the word, a
copy of its meaning, the sentence it came from, and its book and place;
meanings come from a bundled offline English dictionary if its size and
speed are acceptable (otherwise an online lookup is reconsidered, which
would need the internet permission).

-   [x] Phase 1: Saved tab and quotes (EPUB). Schema version 3 adds
    `quotes`; "Save quote" in the EPUB selection menu; the Quotes
    section lists them newest first, shows one whole, opens its book at
    its place, copies and deletes with undo.
-   [x] Phase 2: dictionary (EPUB). Measured first (28 Nov 2026): with
    synonyms the dictionary adds 7.4 MB to the app and takes 17.1 MB
    once unpacked; without them 5.7 MB and 13.4 MB. The user chose
    synonyms. A full look-up takes about 0.03 ms on a Mac. "Look up" is
    first in the EPUB selection menu and shows meanings in a sheet
    (READER_ENGINE_SPECIFICATION.md §11.6).
-   [x] Phase 3: vocabulary (EPUB). Schema version 4 adds
    `vocabulary_words`. Each word in the look-up sheet can be saved with
    all its meanings, its sentence (found from the text the engine gives
    around the selection) and its place; the user chose to keep words
    when their book is removed, with its title. The Vocabulary section
    lists them, shows one with its sentence and meanings, opens its book
    at its place and deletes with undo.
-   [ ] Phase 4: quotes and vocabulary in backups (a documented backup
    format change; older backups still restore). Until then backups do
    not include quotes or saved words, and the backup explanation says
    "Quotes and saved words are not included yet." (user's choice,
    29 Nov 2026). On hold at the user's request
    (28 Nov 2026), with these decisions already made: new backups become
    format version 2 (`data/quotes.json`, `data/vocabulary.json`; this
    build still restores version 1, and older builds refuse version 2
    clearly); on restore, a word already saved on the phone is kept and
    the backup's copy is skipped and counted.
-   [x] Phase 5: PDF text check on the phone: Android's PdfRenderer
    text and selection APIs (Android 15+) on the app's drawn, cropped
    and zoomed pages. Done 28 Nov 2026 (READER_ENGINE_SPECIFICATION.md
    §11.7): word selection works and lines up on cropped and zoomed
    pages, fast enough to use; page text has no positions, and drags
    must start and end on words. Chosen over bundling a PDF engine: no
    size or licence cost; Android 14 and older go without.
-   [x] Phase 6: PDF selection with Look up, Save quote and Copy (no
    highlights or notes), on the app's drawn page in the Pages layout;
    with Crop margins off the app now draws the whole page too, so the
    engine's page is never shown there. Hidden on Android 14 and older
    and in the Scroll layout; a long press on a page without text does
    nothing. Settled: Android gives no character positions, so the
    vocabulary sentence comes from selecting from the page's start to
    the word (99% exact on the phone's PDFs, within 5 letters otherwise;
    READER_ENGINE_SPECIFICATION.md §11.7); quotes and words store the
    page's locator. Checked on the emulator: a long press selects a
    whole word, a drag extends by whole words across lines, Save quote
    and the saved word land at page 1392, and the word's sentence is its
    own line out of 30 alike. No text in the logs. Phone: checked by the user
    (release build); no errors in its logs.

## 12. Milestone 8 --- iOS completion and release

**Objective:** Complete iOS-specific integration while retaining the
shared Flutter UI and application logic.

### Tasks

-   [ ] Verify iOS build with the pinned Flutter and reader
    dependencies.
-   [ ] Complete iOS document import and export behavior.
-   [ ] Verify app-private file storage and file protection.
-   [ ] Verify Readium navigator lifecycle on iOS.
-   [ ] Test EPUB and PDF on iPhone simulator and physical device.
-   [ ] Test reading progress, bookmarks, and EPUB highlights.
-   [ ] Test app suspension and process termination.
-   [ ] Test iPad layout and resizing.
-   [ ] Test Android-created backup restore on iOS.
-   [ ] Test iOS-created backup restore on Android.
-   [ ] Configure signing, bundle ID, and App Store metadata.
-   [ ] Run release-mode smoke tests.
-   [ ] Prepare TestFlight build and resolve release blockers.

### Deliverable

iOS release candidate.

### Acceptance criteria

-   Core MVP workflows work on iOS.
-   Shared library and settings UI behave correctly.
-   Reader engine behavior is validated on supported iOS devices.
-   Backup interchange works in both directions.
-   iOS-specific permissions, file access, and lifecycle behavior are
    verified.

## 13. Cross-cutting engineering tasks

These tasks apply throughout all milestones.

### Architecture discipline

-   Keep domain models independent of Flutter widgets, Drift rows, and
    reader-plugin types.
-   Keep `flutter_readium` calls inside the reader adapter.
-   Keep platform-specific APIs behind small services.
-   Use repository contracts for data access.
-   Avoid unnecessary abstractions and premature modularization.
-   Record architecture changes and dependency substitutions.

### Claude Code workflow

-   Read `CLAUDE.md`, PRD, architecture, and relevant specification
    before implementation.
-   Give Claude Code one bounded task at a time.
-   Ask it to inspect existing code before changing files.
-   Require a short implementation summary and list of changed files.
-   Require tests for business logic and data workflows.
-   Run formatting, static analysis, tests, and platform builds after
    meaningful changes.
-   Review dependency changes and generated code.
-   Do not accept a feature as complete based only on code generation;
    run it on a device or simulator.
-   Do not allow silent changes to the product scope or architecture.

### Quality gates for each task

A task is done only when: 1. Acceptance criteria are met. 2. Code is
formatted. 3. Static analysis passes. 4. Relevant automated tests pass.
5. Android build remains healthy. 6. iOS build remains healthy where the
task affects shared code or native integration. 7. No unrelated scope
has been introduced. 8. Documentation is updated if behavior or
architecture changed.

## 14. Suggested task breakdown for a solo developer

Avoid estimating the entire project as one large delivery. Use short,
reviewable work items.

Suggested task size: - Small: one focused change, usually a few hours. -
Medium: one feature slice with tests, typically one to two working
days. - Large: split into smaller tasks before implementation.

Example backlog structure:

  -----------------------------------------------------------------------
  Epic                                Example tasks
  ----------------------------------- -----------------------------------
  Reader integration spike            Configure plugin; open EPUB; open
                                      PDF; save locator; validate iOS

  Foundation                          App shell; router; Riverpod;
                                      linting; CI

  Persistence                         Drift setup; tables; DAOs;
                                      repositories; migrations

  Import                              Picker; validation; copy; metadata;
                                      duplicate detection

  Library                             Grid/list; search; sort; filters;
                                      details

  Reader                              EPUB view; PDF view; preferences;
                                      progress restoration

  Annotations                         Bookmarks; highlights; notes;
                                      navigation

  Backup                              Export models; manifest; ZIP;
                                      validation; restore staging

  Release                             Accessibility; performance;
                                      reliability; Android release
  -----------------------------------------------------------------------

Do not assign dates until the technical spike has established the reader
integration effort.

## 15. Risk register and decision gates

  -----------------------------------------------------------------------
  Risk                    When to resolve         Mitigation / gate
  ----------------------- ----------------------- -----------------------
  Reader plugin lacks a   M0                      Prove each critical
  required API                                    workflow before
                                                  building app screens

  Android/iOS feature     M0 and ongoing          Test both platforms
  parity differs                                  early and on every
                                                  plugin upgrade

  Plugin API changes      Every dependency        Pin exact version and
                          upgrade                 run compatibility suite

  Locator cannot be       M0/M4                   Persist complete
  restored reliably                               serialized locator and
                                                  test round trips

  Import and DB state     M2/M3                   Staging, cleanup, and
  become inconsistent                             recoverable file
                                                  operations

  Restore causes data     M6                      Validate first, stage
  loss                                            files, transactional DB
                                                  commit, recovery
                                                  journal

  Large PDF performance   M0/M4/M7                Test representative
  is poor                                         large files and memory
                                                  behavior

  iOS build breaks while  Every milestone         Keep iOS target
  Android evolves                                 compiling continuously

  Scope expands           Every planning review   Require explicit PRD
                                                  change and impact
                                                  assessment
  -----------------------------------------------------------------------

### Go/no-go gates

**Gate A --- End of M0:** Reader integration is feasible on Android and
iOS.

**Gate B --- End of M3:** Imports and library records remain consistent
after failures and app restarts.

**Gate C --- End of M4:** Reading and progress restoration are reliable
for representative EPUB/PDF samples.

**Gate D --- End of M6:** Backup and restore preserve data and do not
destroy the existing library on failure.

**Gate E --- End of M7:** Android release candidate passes core
reliability and offline tests.

## 16. MVP completion checklist

-   [ ] User can import EPUB and PDF files.
-   [ ] Imported files are stored locally and survive app restart.
-   [ ] User can browse, search, sort, and filter the library.
-   [ ] User can read EPUB offline.
-   [ ] User can read PDF offline.
-   [ ] Reading position is restored after reopening.
-   [ ] Reading status and recently opened information are maintained.
-   [ ] User can create and manage bookmarks.
-   [ ] User can create and manage EPUB highlights and notes.
-   [ ] Reading preferences persist.
-   [ ] User can create a full backup.
-   [ ] User can create a library-only backup.
-   [ ] User can restore a valid backup safely.
-   [ ] Invalid or interrupted restore does not destroy the existing
    library.
-   [ ] App core functionality works without an account or network.
-   [ ] Android MVP passes release testing.
-   [ ] iOS target remains buildable and core compatibility has been
    verified.

## 17. Related project documents

  -----------------------------------------------------------------------
  Document                            Role
  ----------------------------------- -----------------------------------
  `PRD.md`                            Defines what the product must do

  `TECHNICAL_ARCHITECTURE.md`         Defines the system design and
                                      technology choices

  `DATABASE_SCHEMA.md`                Defines relational data and
                                      persistence rules

  `BACKUP_FORMAT.md`                  Defines portable archive and
                                      restore behavior

  `READER_ENGINE_SPECIFICATION.md`    Defines reader integration and
                                      EPUB/PDF behavior

  `IMPLEMENTATION_PLAN.md`            Defines milestones, tasks, and
                                      acceptance criteria

  `CLAUDE.md`                         Defines coding-agent rules

  `README.md`                         Defines project setup and developer
                                      commands
  -----------------------------------------------------------------------

------------------------------------------------------------------------

**Implementation decision summary:** Start with a short, mandatory
Readium integration spike on Android and iOS. Then build the shared
Flutter foundation, local persistence, import/library, reader,
annotations, and backup/restore in that order. Release Android first,
but keep the iOS target buildable and validate cross-platform behavior
throughout development.
