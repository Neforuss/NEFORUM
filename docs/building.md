# Build NEFORUM

How to build, test and maintain NEFORUM from source.

## Build from source

You need [Flutter 3.47](https://docs.flutter.dev/get-started/install) (Dart 3.13), plus the usual toolchain for your target: Android SDK, Xcode on a Mac for iOS and macOS, Visual Studio 2022 with "Desktop development with C++" for Windows, or for Linux clang, CMake, Ninja, pkg-config and the GTK 3, libsecret and WebKitGTK 4.1 development packages.

```bash
git clone https://github.com/Neforuss/NEFORUM.git
```

```bash
cd NEFORUM/apps/neforum_app && flutter pub get && dart run tool/sync_docs.dart
```

Then run one of the commands below. Android and iOS builds take
`--dart-define=NEFORUM_MOBILE=true`, which leaves out the desktop tray code
(its FFI bindings break the release compiler for phones).

```bash
flutter build apk --release --dart-define=NEFORUM_MOBILE=true
```

```bash
flutter build windows --release
```

Then, for the Windows installer (needs [Inno Setup 6](https://jrsoftware.org/isinfo.php)):

```bash
iscc installer\neforum.iss
```

```bash
flutter build macos --release
```

```bash
flutter build ios --release --dart-define=NEFORUM_MOBILE=true
```

```bash
flutter build linux --release
```

Every push builds all platforms with [GitHub Actions](../.github/workflows/build.yml). A version tag (`v1.4.4`) builds them into a release, which stays a draft until the version is on neforus.com and is then published, with a build attestation for every file (`gh attestation verify <file> --repo Neforuss/NEFORUM`) and `SHA256SUMS`. Code signing is set up through free routes only; see [docs/signing.md](signing.md).

## Project layout

```
packages/neforum_core   Pure-Dart core: data model, 51 platform adapters, text
                        adaptation (counting, threads), quota tracking, OAuth,
                        media hosts, publish service, scheduler, encrypted
                        backup and sync. No Flutter.
apps/neforum_app        Flutter app: design system, screens, keychain storage,
                        sign-in, notifications, background work, tray.
docs/platforms          Per-platform setup guides (bundled into the app).
docs/research           The API research the adapters were built from.
docs/design/STYLE.md    Design rules for contributors.
```

Run the tests:

```bash
cd packages/neforum_core && dart test
```

```bash
cd apps/neforum_app && flutter test --exclude-tags screenshots
```

On a desktop, also run the real app with its native plugins (window, tray, keychain, notifications) against a throwaway data folder:

```bash
cd apps/neforum_app && flutter test integration_test -d windows
```

The core has over 1,000 tests. They pin every adapter's requests and error handling against mocked APIs, including server-side scheduling and taking a scheduled post back. The app tests render every screen at phone, tablet, desktop and ultrawide sizes in both themes, and drive the main flows end to end, text cards and platform-held schedules among them.

## Character catalog

The Symbols and Text styles tabs and the search words for emoji and symbols come from JSON files in `packages/neforum_core/assets/characters`. `tool/generate_character_catalog.dart` makes them from pinned Unicode files: `Blocks.txt`, `UnicodeData.txt` and `NamesList.txt` from the Unicode Character Database, Unicode's CP437, CP1252 and IBMGRAPH tables for Alt codes, and the CLDR English annotations. The tool checks each file against the SHA-256 it holds, and each JSON file records the versions and hashes it was made from. Nothing is typed by hand: block ranges, names, the styled alphabets and the Letterlike Symbols that fill their gaps (script B is U+212C) all come from those files. The kaomoji (`lib/src/characters/kaomoji.dart`) and the upside-down pairs were written for NEFORUM.

To move to a new Unicode version:

1. In `packages/neforum_core/tool/generate_character_catalog.dart`, set `kUnicodeVersion` (and `kCldrVersion` for a new CLDR release) and empty the `sha256` of each source that changes.
2. Delete `packages/neforum_core/.dart_tool/character_sources`, then run `dart run tool/generate_character_catalog.dart` in `packages/neforum_core`. It downloads the files, prints a `PIN` line with the hash of each one that has no hash, and writes the JSON files and the `Blocks.txt` and `UnicodeData.txt` copies the tests read.
3. Paste the printed hashes into the tool and run it again: it now checks them.
4. Update `test/fixtures/unicode/emoji-test.txt` to the same version and run `dart run tool/generate_emoji_tables.dart`, so emoji counting and the catalog agree.
5. Run `dart test test/characters test/text`. The gate tests compare every block with `Blocks.txt`, every cell and style with `UnicodeData.txt`, and send each character through every network's text path. A failure names what Unicode changed.
