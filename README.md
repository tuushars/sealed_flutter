<p align="center">
  <img src="apps/sealed/assets/app_icons/sealed.png" width="112" alt="Sealed app icon">
</p>

<h1 align="center">Sealed</h1>

<p align="center">An open-source, local-first privacy vault for Android and iOS.</p>

<p align="center">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-35C58B"></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter">
  <img alt="Platforms" src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS-35C58B">
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.tuushars.sealed"><img alt="Get Sealed on Google Play" src="https://img.shields.io/badge/Google%20Play-Install%20Sealed-188038?logo=googleplay&amp;logoColor=white"></a>
</p>

Sealed brings personal files, passwords, and notes together in an encrypted vault on your device. The current release works offline without a Sealed account or cloud service.

## Features

- Import photos, videos, PDFs, and text files from the gallery, file picker, or camera.
- Protect vault access with a six-digit PIN and optional device biometric authentication.
- Store passwords and private notes in the vault's encrypted catalog.
- Create multiple vaults, with an alternate PIN opening a separate decoy vault.
- Set up a one-time recovery code and use it to reset a forgotten PIN on the original device.
- Automatically lock when the app moves to the background and limit repeated failed PIN attempts.
- Optionally log failed PIN attempts on the device and request a security photo after every fifth consecutive failure.
- Choose an alternate launcher icon where supported and use accessibility-aware animations.

Sealed is in early development. Failed-PIN photo capture on physical iPhones needs further verification. See the [development status and roadmap](README_APP_STATUS.md) for the detailed implementation history and known limitations.

## Privacy and security

Sealed uses AES-256-GCM for file content and encrypted metadata in private local storage, with keys protected by device secure storage. PINs use salted PBKDF2-HMAC-SHA256 verifiers. Imported originals remain at their source unless you remove them separately. Native file import and media preview may require temporary plaintext files in the app sandbox, which Sealed attempts to remove after use or during startup cleanup.

Keep a recovery code somewhere secure outside the vault. If it is unavailable and you cannot unlock the app, erasing Sealed is the remaining recovery option. Uninstalling the app or losing its local data can make protected files unrecoverable.

## Getting started

### Prerequisites

- Flutter 3.50.2 with Dart 3.14.2, or a compatible SDK satisfying `sdk: ^3.14.2`.
- Git.
- Android Studio with an Android SDK, Java 17 or later compatible with the configured Gradle version, and an emulator or physical Android device (API 24+).
- For iOS development, macOS with Xcode and an iOS simulator or device (iOS 15+).

Verify the toolchain with `flutter doctor -v`.

### Run locally

Clone the repository and set up the Melos workspace.

```sh
git clone https://github.com/tuushars/sealed_flutter.git
cd sealed_flutter
flutter pub get
dart run melos bootstrap
dart run melos run generate
```

Start an emulator or connect a device, then launch Sealed.

```sh
cd apps/sealed
flutter devices
flutter run
```

A local debug build uses standard development signing. The production Android upload key and its credentials are private. See [release signing notes](README_APP_STATUS.md#android-release-signing) for the release workflow.

## Repository structure

Sealed is a Flutter monorepo powered by Dart workspaces and Melos.

| Path | Responsibility |
| --- | --- |
| [`apps/sealed`](apps/sealed) | App entry point, auto_route navigation, theme, lifecycle, and Android/iOS runners |
| [`packages/sealed_access`](packages/sealed_access) | Onboarding, PIN, biometrics, privacy settings, decoy access, and recovery |
| [`packages/sealed_vault`](packages/sealed_vault) | Vault sessions, import, encryption, SQLite catalog, gallery, and media viewers |
| [`packages/sealed_ui`](packages/sealed_ui) | Shared interface components, motion, and accessibility |
| [`packages/sealed_passwords`](packages/sealed_passwords) | Password list and editor |
| [`packages/sealed_notes`](packages/sealed_notes) | Private note list and editor |

Feature packages organize implementation into screens, widgets, services, stores, and utilities where applicable. The app connects the packages using BLoC/Cubit state, route adapters, and the shared storage interfaces.

## Testing

Run the workspace checks from the repository root.

```sh
dart run melos run analyze
dart run melos run test
```

Run the encrypted-storage integration test on a connected mobile device or emulator.

```sh
cd apps/sealed
flutter test integration_test/vault_repository_test.dart -d <device-id>
```

Exercise native biometrics, pickers, camera behavior, and background locking on real devices when changing those features.

## Contributing

Contributions are welcome. Bug fixes, accessibility improvements, UI polish, documentation, and tests are good places to start.

- Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.
- Browse [open issues](https://github.com/tuushars/sealed_flutter/issues), or open a new issue to discuss a proposed change.
- Review the [project roadmap](README_APP_STATUS.md#roadmap) for current plans and context.

For a suspected security vulnerability, follow the private reporting guidance in [CONTRIBUTING.md](CONTRIBUTING.md#security-reports).

## License

Sealed's original code is licensed under the [MIT License](LICENSE). Bundled third-party material retains its own copyright and license terms. See [Third-party notices](THIRD_PARTY_NOTICES.md) for attribution.
