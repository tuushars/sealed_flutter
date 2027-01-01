# Sealed app and development status

Sealed is a local-first privacy vault for photos, videos, PDFs, and text files.
It targets Android API 24 and later, and iOS 15 and later. The Stitch export
is the visual reference for the app. The Flutter layouts follow the export's
Obsidian and Emerald palette, bundled Inter typography, onboarding structure,
PIN keypad, dashboard cards, and bottom navigation. Screen layouts display real
vault data and expose the actions currently supported by the app.

## Phase 2 privacy and recovery

**Phase 2 privacy and recovery.** An alternate PIN opens a separate vault with
its own catalog, files, and encryption key. The main vault's Privacy Settings
can issue a one-time recovery code. A valid code resets the main PIN on that
device and preserves the vault. Generate and save a new code after using one.
Recovery requires an existing code and the original device's vault data.

## Animated splash

At launch, a 560 ms reveal traces the emerald shield and fades in the lock
and wordmark while Sealed checks access. The app opens onboarding or PIN
unlock when both are ready. With Reduce Motion, the full mark appears right
away and navigation waits only for the access check.

## Swipe onboarding and motion

Swipe left or right through **Get Started**. Continue advances the same
PageView, and the step indicator tracks the selected page. Mobile scroll views
use a spring at their edges, and quick taps retain brief press feedback.
With Reduce Motion, Continue jumps directly and mobile scrolling uses
clamped edges.

## Biometric unlock controls

Turn **Biometric unlock** on or off in **Settings**. Enabling it requires a
successful device biometric check. With the setting enabled, the lock screen
offers **Unlock with biometrics** to the left of 0 on the PIN keypad. The
lock emblem closes on entry and appears static with Reduce Motion. Face ID or
fingerprint unlock opens the main vault. The alternate vault uses its PIN.

## Passwords and Notes

Open **Passwords** or **Notes** from the current vault's home screen. Both
features support creating, editing, viewing, and deleting entries. Passwords
are masked by default and can be revealed in the editor. A password entry can
also hold a username and website.

The features live in `packages/sealed_passwords` and `packages/sealed_notes`.
They share the active vault's encrypted SQLite catalog. Entry titles, usernames,
passwords, and note text are encrypted at rest. The catalog upgrades in place
for existing installations. Vault lock closes the entry screens, and confirmed
erase removes private entries along with the rest of each vault.

Notes appear as color-tinted cards with an edit date and a short preview.
Previews are saved in the encrypted catalog when a note is created or edited.
Existing notes without a preview show their title and date until saved again.

## Interaction polish

The vault navigation floats above the bottom safe area in a translucent
glass capsule. The Home and Files highlight stretches briefly as it moves
between tabs. Reduce Motion switches the highlight immediately.

Controls use brief press feedback, with animated PIN dots, onboarding content,
vault navigation, and media controls. Reduce Motion and Remove Animations skip
Sealed's motion effects. The vault navigation provides screen-reader selected
states and full-size touch targets, and file previews can be retried.

Larger vault encryption and decryption run on a background isolate. The icon
chooser decodes images at display size, and playback controls update without
rebuilding the player surface. The shared motion components live in
`packages/sealed_ui`.

## App icons and security photos

Choose **Settings → App Icon** to select Sealed, Calculator, Health, Clock, or
Calendar. The five original designs are under `apps/sealed/assets/app_icons/`.
The launcher label is Sealed. iOS presents its system icon-change alert.

Under **Settings → Intruder Detection**, turn on **Log failed PIN attempts**
and then **Take a photo after 5 failed PINs**. Sealed attempts one foreground
front-camera photo at each fifth consecutive failed PIN attempt processed by
the verifier. During capture it displays a camera notice. Permission and a
front camera are required. Tap an attempt in Settings to view a saved photo.
Photos use a separate encrypted local catalog. Clearing the attempt log or
erasing Sealed removes those photos.

On iPhone, Sealed waits for video frames from the front camera and gives
auto-exposure time to settle before taking the photo. It passes the photo
directly to encrypted storage in memory.

## Phase 3 vaults and logging

The **Vaults** tab lets you create and switch between named vaults from the
main session. Every vault has its own encrypted catalog, files, and device key.
**Settings → Intruder Detection** can record the timestamps of failed PIN
attempts on this device. Logging is off initially. The log keeps up to 50
entries and can be cleared. Premium entitlements, store purchases, and ads remain planned.

## Latest recovery update

**Forgot PIN?** shows the recovery form only when a recovery code exists.
A valid code resets the main PIN, preserves vault files, and consumes the code.
If a code is lost or was never set up, users can cancel or choose to erase
Sealed. The warning requires typing `ERASE` and pressing **Erase all vault
data**. This removes all vault contents, their encryption
keys, and Sealed access settings on the device. Originals outside Sealed stay
in place. If an authorized erase is interrupted, Sealed retries it before
allowing access or creating a new vault.

## Latest import update

The import sheet offers **Gallery** for photos and videos, **Camera** for
taking a photo, and **Browse files** for the system file browser. All three
use the encrypted importer. Sealed imports camera captures from an app-managed
temporary file and keeps the encrypted vault copy.

## Latest architecture change

Moved the mobile app to `apps/sealed` and split the access and vault features
into `packages/sealed_access` and `packages/sealed_vault`. Melos now bootstraps
the workspace, regenerates routes, runs analysis, and runs Flutter tests.

## Latest lock screen update

The PIN and recovery screens count down from the saved cooldown deadline
and re-enable retries when it expires. A successful biometric unlock clears
the PIN cooldown and resets the failed PIN streak. Camera permission approval is saved
even when the system prompt triggers auto-lock. Security photos still require
the app to be in the foreground and show a capture notice.

## Latest loading update

Sealed shows a centered spinner over a lightly dimmed screen during startup,
PIN and privacy operations, vault and record loading, and app icon changes.
The overlay blocks taps and keeps the current screen in place until the
operation finishes.

## Latest UI revision

Rebuilt splash, onboarding, PIN setup and unlock, and biometric setup using
Stitch screens 01–05 as the references. The dashboard, category views, and
import sheet follow screens 06–10. Viewer headers and video controls, the
decoy settings panel, and recovery key form also use their corresponding
Stitch screens. The Stitch sample files and controls for future phases are
design references.

## Roadmap

| Phase | Status | Scope |
| --- | --- | --- |
| 0 · Planning | Foundation in place | Stitch UX, BLoC, auto_route, SQLite, secure local authentication, and freemium with future IAP and ads |
| 1 · MVP | Implemented | PIN, biometrics, import, encrypted local storage, filtered gallery, in-app viewers, and confirmed deletion |
| 2 · Privacy | Implemented | Background auto-lock, app-switcher protection, alternate PIN and decoy vault, and one-time recovery |
| 3 · Premium | In progress | Named vaults, optional failed-PIN photos, and alternate icons implemented. Premium entitlements, IAP, and ads are pending. |
| 4 · Polish | Implemented | Tap feedback, Reduce Motion, responsive controls, preview retries, background file encryption, and motion tests |
| 5 · Launch | Planned | App icon, screenshots, listings, privacy policy, and store release |

## Android release signing

- Play package name is `com.tuushars.sealed`.
- Release builds use the `sealed-upload` key. The local `apps/sealed/android/key.properties` file provides `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. The relative `storeFile` path starts in `apps/sealed/android`.
- Keep the keystore and its credentials in a private backup. The local signing files are ignored by Git.
- From `apps/sealed`, run `flutter build appbundle --release`. The bundle is written to `build/app/outputs/bundle/release/app-release.aab`.
- The upload certificate SHA-256 is `21:91:DA:8B:B2:A4:0A:58:B1:23:B3:A8:E7:CD:4F:E1:5B:ED:14:3C:F7:AB:F4:E9:CC:E9:E2:C7:EB:EA:D5:43`. Google Play lists the separate app-signing certificate under App integrity after enrolling in Play App Signing.

## Using the vault

1. Complete onboarding, choose a six-digit PIN, and optionally enable biometric unlock.
2. Choose **Import files**, then **Gallery**, **Camera**, or **Browse files**.
   Sealed supports JPG, PNG, GIF, WebP, HEIC, HEIF, MP4, MOV, M4V, PDF, and TXT.
   The limit is 32 MB per file. Image decoding and video playback depend on
   the device codecs.
3. Filter by **Photos**, **Videos**, or **Documents**, then open a file to preview
   it. The Photos view shows thumbnails. **Delete file** asks for confirmation
   and removes the copy inside Sealed.
4. Open **Privacy settings** in the main vault to set the alternate PIN or issue
   a recovery code. Lock the app and enter the alternate PIN to populate the
   separate vault. Device biometrics open the main vault.
5. To reset a forgotten PIN, choose **Forgot PIN?** on the unlock screen.
   Enter the saved recovery code and choose a new main PIN. If biometrics
   are enabled, you can also return to the unlock screen and try them before
   deciding whether to erase the vault.

If an Android picker backgrounds Sealed, the vault locks. A selection
continues importing to the vault where the picker was opened while Sealed is
still running. If Android stops Sealed during selection, open the original
vault and choose the media again. The original gallery and file selections
stay in their original locations.

## Architecture and storage

- The Melos workspace links three private packages with one dependency lockfile.
  `apps/sealed/lib/main.dart` wires the app lifecycle and vault sessions, and
  `apps/sealed/lib/app_router.dart` owns navigation. `packages/sealed_access`
  owns onboarding, authentication, privacy settings, and recovery.
  `packages/sealed_vault` owns the catalog, gallery, and viewers.
- Each feature package groups its implementation under `lib/screens`,
  `lib/widgets`, `lib/services`, `lib/store`, and `lib/utils`. Route adapters in
  the app pass navigation callbacks to feature screens.
- Flutter BLoC manages access, and a separate Cubit manages each vault's file
  operations. Protected pages check the current access session before rendering.
- The versioned access record stores salted PBKDF2-HMAC-SHA256 PIN verifiers,
  biometric preference, a recovery-code verifier, and retry counters in device
  secure storage. Recovery codes have 128 bits of randomness and are shown once.
  PIN and recovery throttles persist across restarts.
  PIN derivation runs off the UI thread using native PBKDF2 on iOS and Android
  API 26 or later. Android API 24–25 uses the existing Dart implementation.
  Both paths derive the same verifier with 600,000 iterations, so stored PINs
  continue to work without migration.
- SQLite stores encrypted filenames, metadata, and thumbnails. File contents
  are stored as AES-256-GCM encrypted payloads in application-private storage.
  A random encryption key per vault is kept in Keychain or Android
  Keystore-backed secure storage. iOS marks the storage directory as excluded
  from backup. Android application backup is disabled.
- The vault locks when backgrounded. Android uses a secure window and iOS covers
  task-switcher snapshots. iOS can still capture active screenshots.
- Native import and playback can need temporary plaintext in the private app
  sandbox. Sealed removes known picker copies after processing and clears its
  Android import and playback staging directories at launch. Video and Android
  PDF preview files are removed when the viewer closes. Originals are outside
  Sealed's control.

## Future sync

Keep the SQLite catalog behind `VaultRepository`. Record IDs are generated on
the device and survive reopening. Future sync will need a versioned change
protocol, tombstones, conflict rules, and encrypted transfer with a separate
cross-device key design. The vault currently works offline. Credentials, device
biometrics, and recovery codes are device-local.

## Run and verify

```sh
flutter pub get
dart run melos bootstrap
dart run melos run generate
dart run melos run analyze
dart run melos run test
cd apps/sealed
flutter test integration_test/vault_repository_test.dart -d <device-id>
flutter run
```

The storage integration test checks encryption at rest, catalog persistence,
delete behavior, and isolation on a mobile simulator or device. Test native
biometric prompts, system pickers, playback codecs, and task-switcher snapshots
on physical Android and iOS devices.

Melos bootstrap and route generation succeeded. Workspace analysis, twenty
Flutter tests, and the encrypted-storage integration test passed, including a large-file round trip and deletion of isolated fixture vaults.
The iOS simulator build succeeded. The Android debug APK built with Gradle
9.9.4 and launched on the `sdk gphone64 arm64` emulator.
