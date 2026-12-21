# AGENTS.md

Repository guidance for Codex and other coding agents working on Sealed.

## Project

Sealed is an offline-first Flutter privacy vault for Android and iOS. Android is available on [Google Play](https://play.google.com/store/apps/details?id=com.tuushars.sealed) (package `com.tuushars.sealed`). Do not imply an iOS store release or a security audit unless independently verified. Read [README.md](README.md), [CONTRIBUTING.md](CONTRIBUTING.md), and [README_APP_STATUS.md](README_APP_STATUS.md) before implementing changes.

## Workspace

The root is a Dart pub workspace managed by Melos. Use the existing package boundaries and APIs:

- `apps/sealed`: app entry point, routing, lifecycle, themes, and native integration.
- `packages/sealed_access`: onboarding, authentication, PINs, biometrics, recovery, and privacy controls.
- `packages/sealed_vault`: encrypted storage, catalogs, import, gallery, viewers, and vault sessions.
- `packages/sealed_ui`: reusable UI, motion, and accessibility.
- `packages/sealed_passwords`: password management.
- `packages/sealed_notes`: private notes.

Prefer BLoC/Cubit for feature state and auto_route for navigation. Keep feature-specific logic within its package; avoid duplicating storage or authentication logic. Preserve the existing visual language, accessibility semantics, reduced-motion support, and clear loading/error states. Keep dependency and lockfile changes intentional.

## Setup and verification

Use Flutter 3.50.2 with Dart 3.14.2 or a compatible SDK satisfying `^3.14.2`. Follow platform setup in the README. From the repository root:

```sh
flutter pub get
dart run melos bootstrap
dart run melos run generate
dart run melos run analyze
dart run melos run test
git diff --check
```

For Dart code changes, format the affected Dart files with `dart format`; regenerate routes when their inputs change and review generated diffs. Add regression coverage for behavior changes. Run the application from `apps/sealed` using `flutter run` on a connected device or emulator.

For changes to encrypted storage or vault data lifecycle, run the mobile integration test:

```sh
cd apps/sealed
flutter test integration_test/vault_repository_test.dart -d <device-id>
```

Use physical devices for native biometrics, camera, file pickers, background locking, and permissions where relevant. Never report a test, platform build, or device behavior as verified unless actually checked; explain blockers and distinguish automated tests from manual verification. Documentation-only changes do not require a full mobile build.

## Privacy and security invariants

- Preserve local-first storage, authenticated access, device-protected key handling, encryption at rest, decoy-vault isolation, failed-PIN throttling, and recovery behavior.
- Imported originals stay at their source; never delete them implicitly. Preserve catalog compatibility with migrations and test existing-vault upgrade paths.
- Minimize temporary plaintext and clean it up; never log private media, notes, passwords, PINs, recovery codes, key material, or sensitive file paths.
- Use fictional files and credentials in tests, screenshots, and demonstrations. Never commit private vault data, signing keystores, `key.properties`, tokens, or employer/customer information.
- Discuss changes to storage formats, authentication, recovery, permissions, encryption, network access, analytics, or monetization with the maintainer before introducing them. Update privacy documentation when data handling changes.
- Report suspected vulnerabilities privately through the repository's security-reporting guidance; do not publish exploit details.

## Change workflow

1. Inspect the existing implementation and known limitations; clarify scope only when needed.
2. Keep changes focused on the requested behavior, with tests and documentation as appropriate.
3. Review the complete diff, including generated files, for regressions and accidental disclosures.
4. Record actual verification commands and results, remaining limitations, and any manual device checks.
5. Use descriptive commit messages and follow the contribution guide for pull requests. Do not publish a release, change production signing, or disclose sensitive information without explicit maintainer authorization.
