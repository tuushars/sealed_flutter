# Contributing to Sealed

Thanks for helping build Sealed. Contributions of all sizes are welcome, including bug reports, documentation, translations, interface improvements, tests, and code.

## Before starting

- Search existing [issues](https://github.com/tuushars/sealed_flutter/issues) and [pull requests](https://github.com/tuushars/sealed_flutter/pulls) to avoid duplicating work.
- For a feature that changes storage, encryption, authentication, recovery, permissions, navigation, or network behavior, open an issue to discuss the proposal first.
- Provide reproduction steps, device or emulator information, OS version, and expected versus observed behavior when reporting a bug. Use fictional sample media and credentials in screenshots and logs.

## Set up the project

Follow the [README setup instructions](README.md#getting-started) to install the Flutter SDK, configure your tools, bootstrap Melos, generate routes, and run Sealed on a mobile device.

Fork the repository on GitHub and clone your fork.

```sh
git clone https://github.com/<your-username>/sealed_flutter.git
cd sealed_flutter
git remote add upstream https://github.com/tuushars/sealed_flutter.git
git fetch upstream
git switch -c fix/descriptive-name upstream/main
flutter pub get
dart run melos bootstrap
dart run melos run generate
```

Use your own development signing for local builds. Android's debug signing and an iOS simulator are suitable for typical development. Never share production upload keys or signing credentials.

## Where to make changes

| Contribution | Location |
| --- | --- |
| App navigation, lifecycle, native platform integration | `apps/sealed` |
| Authentication, PIN, biometrics, recovery and privacy controls | `packages/sealed_access` |
| Encrypted storage, file import and gallery | `packages/sealed_vault` |
| Shared controls, motion and accessibility | `packages/sealed_ui` |
| Password management | `packages/sealed_passwords` |
| Notes | `packages/sealed_notes` |

Keep feature code in its existing package and use the public package interfaces for cross-package communication. Follow the existing screen, widget, service, store, and utility structure. Prefer BLoC or Cubit for feature state and auto_route for navigation. Route changes should be regenerated with the Melos generate script and checked into the pull request when generated files change.

## Code quality and testing

- Follow the repository's Dart formatting and lint rules.
- Keep changes focused, with clear names and reusable existing components.
- Preserve accessibility semantics, reduced-motion behavior, loading states, and error handling.
- Update affected tests or add regression coverage for behavior that changes.
- Preserve compatibility with existing local vault data and provide migrations for catalog changes.

Before submitting, run the following commands from the workspace root.

```sh
dart format apps/sealed/lib apps/sealed/test apps/sealed/integration_test packages
dart run melos run generate
dart run melos run analyze
dart run melos run test
git diff --check
```

Review the formatter and generator output and keep the diff limited to your contribution. If you change the vault repository or encrypted data lifecycle, run the mobile integration test as documented in the [README](README.md#testing). For native changes, include the Android/iOS versions and devices you actually tested. An emulator cannot verify every biometric or camera behavior.

## Privacy and security changes

Sealed handles sensitive local data. Changes involving encryption, authentication, recovery, imported files, or OS permissions deserve particular care.

- Keep secrets in the existing device secure-storage and encrypted vault mechanisms.
- Ensure access checks, decoy vault isolation, retry throttling, and recovery behavior still work.
- Avoid logging PINs, recovery codes, passwords, key material, private file paths, or vault content.
- Use fictional data for tests. Never include signing keys, `key.properties`, private vault contents, temporary plaintext files, real device photos, or personal information in a PR.
- Discuss any proposed networking, telemetry, monetization, or data-sharing behavior and update relevant privacy documentation when data handling changes.

### Security reports

Use GitHub's [Security tab](https://github.com/tuushars/sealed_flutter/security) to report suspected vulnerabilities privately if private vulnerability reporting is enabled. If it is unavailable, open a minimal issue asking the maintainer for a private contact channel, without including exploit details or sensitive data in the public report.

## Submit a pull request

1. Commit your changes with a clear, descriptive message.
2. Push your branch to your fork and open a pull request against `tuushars/sealed_flutter:main`.
3. Explain the problem and your solution. Link the corresponding issue if there is one.
4. Summarize the verification you performed, including relevant commands, device tests, and any remaining limitations. Add screenshots or a short recording for visible UI changes using demo data.
5. Respond to review feedback and keep the pull request focused on the agreed change.

Review any code generated with AI tools before submitting it. Contributors are responsible for understanding, testing, and documenting their changes.

Be respectful and constructive in issues, reviews, and discussions. By contributing original work, you agree to make it available under Sealed's [MIT License](LICENSE). Preserve the copyright and license notices for any third-party material you bring into the project.
