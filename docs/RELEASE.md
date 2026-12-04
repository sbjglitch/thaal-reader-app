# Android Release Guide

How to build, sign and publish Reado for Android, with draft store and
privacy text. iOS release steps belong to Milestone 8.

## 1. One-time setup: the upload key

Google Play signs the app that users install (Play App Signing). You sign
uploads with your own **upload key**. If the upload key is lost it can be
reset through Play Console support, but keep it backed up anyway.

1.  Create the keystore outside the repository, choosing your own
    password when asked:

    ```bash
    keytool -genkeypair -v -keystore ~/keys/thaal-upload.jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 -alias upload
    ```

    `keytool` ships with Java (the build uses
    `/opt/homebrew/opt/openjdk@21`).

2.  Create `android/key.properties` (git-ignored):

    ```properties
    storeFile=/Users/<you>/keys/thaal-upload.jks
    storePassword=<your password>
    keyAlias=upload
    keyPassword=<your password>
    ```

3.  Back up the keystore and the password somewhere safe (a password
    manager). Never commit either.

Without `android/key.properties`, release builds are signed with the
debug key and the build prints a warning. That is fine for testing on a
phone; Google Play rejects such uploads.

## 2. Each release

1.  Set the version in `pubspec.yaml`: `version: <name>+<code>`, for
    example `1.0.0+1`. The code must increase with every upload.
2.  Run the checks: `./tool/check.sh`.
3.  Build the bundle:

    ```bash
    flutter build appbundle --release
    ```

    Output: `build/app/outputs/bundle/release/app-release.aab`.
4.  Smoke-test a release build on a phone (install
    `flutter build apk --release`): import, open an EPUB and a PDF, turn
    pages, add a bookmark, back up, restore.
5.  Confirm the release APK still requests no permissions:

    ```bash
    "$(ls -d ~/Library/Android/sdk/build-tools/*/ | tail -1)aapt2" dump permissions build/app/outputs/flutter-apk/app-release.apk
    ```

    Only `com.sbjglitch.thaal.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`
    (an internal AndroidX permission) should be listed. Re-check after
    upgrading `flutter_readium`: its manifest declares network and media
    permissions that `android/app/src/main/AndroidManifest.xml` removes.

    Also list the components other apps can open:

    ```bash
    "$(ls -d ~/Library/Android/sdk/build-tools/*/ | tail -1)aapt2" dump xmltree --file AndroidManifest.xml build/app/outputs/flutter-apk/app-release.apk | grep -B2 'exported(0x01010010)=true'
    ```

    Only `MainActivity` and AndroidX's `ProfileInstallReceiver` (which
    needs the `DUMP` permission) should be exported. The plugin's media
    service and Media3's `BluetoothValidationActivity` are removed in the
    manifest. The `<queries>` entries (text processing, the document
    picker, text-to-speech engines) only let the app see which apps
    handle those; they are not permissions.
6.  Upload to the **internal testing** track first, then closed testing,
    before production.

## 3. Release configuration (current)

| Item | Value |
|---|---|
| Application ID | `com.sbjglitch.thaal` |
| App name | Reado |
| Version | from `pubspec.yaml` |
| minSdk / compileSdk | 24 / 37 |
| targetSdk | Flutter default |
| Permissions | none |
| Android backup | off (`allowBackup="false"`, data extraction rules exclude everything) |
| Code shrinking | R8, Flutter defaults |
| Launch screen | app background colour (`#F8F4EB` light, `#1A1512` dark), app icon on Android 12+ |
| App icon | `branding/app_icon.png`; Android icons generated with `swift tool/make_android_icons.swift` (rerun after changing the artwork) |

## 4. Store listing draft

**Short description (80 characters max):**

> Read your EPUB and PDF books offline. No account, no ads, no tracking.

**Full description:**

> Reado is a calm, private reader for the EPUB and PDF books you already
> have.
>
> - Import EPUB and PDF files from your phone.
> - Read offline with your choice of theme, text size and layout.
> - Pick up where you left off: your reading position is saved.
> - Add bookmarks, and highlight passages and write notes in EPUB books.
> - Save quotes, and look up words in the built-in offline English
>   dictionary; keep the ones you want to learn in a vocabulary list.
>   In PDF books, select text to look it up, quote or copy it.
> - Organise your library with search, sorting, filters and collections,
>   and choose your own covers.
> - Back up your library to a file and restore it on this or another
>   phone.
>
> Your books and reading data stay on your device. Reado has no account,
> no ads and no analytics, and it does not use the internet at all.
>
> Reado does not open DRM-protected books.

Store icon: `branding/play_store_icon_512.png`. Assets still needed:
feature graphic (1024×500), at least two phone screenshots.

## 5. Privacy

**Data safety form (draft answers):**

-   Does the app collect or share any of the required user data types?
    **No.**
-   Reado has no network permission, so nothing can leave the device
    through the app. Backups are files the user saves and shares
    themselves.

**Privacy policy (draft text; Google Play requires a public URL):**

> Reado works entirely on your device. It has no account and no
> internet access, and it does not collect, store on any server, or
> share any personal data.
>
> Books you import, cover images you choose, and your reading data
> (progress, bookmarks, highlights, notes, quotes, saved words with the
> sentences they came from, collections and settings) are stored only in
> the app's private storage on your device. They are not included in
> Android's cloud backup or device-to-device transfer.
>
> Word meanings come from a dictionary built into the app, so looking up
> a word does not use the internet. Text you copy goes to your device's
> clipboard.
>
> If you create a backup, Reado writes a file to the location you
> choose. The file is not encrypted; you control where it goes and who
> can read it. Backups do not yet include quotes or saved words.
>
> Uninstalling Reado deletes its data from your device.

Before publishing, add a contact email and the date, and host the text
at a public URL (for example a GitHub Pages page).

## 6. Before the first public release

-   Optional: a monochrome icon layer, so the icon follows the user's
    theme when Android 13+ themed icons are on. It needs the swirl alone
    as a single-colour shape.
-   Complete the Milestone 7 reliability checks in
    `IMPLEMENTATION_PLAN.md`.
-   Run the internal and closed testing tracks.
