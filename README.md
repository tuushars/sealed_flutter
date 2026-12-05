# Sealed

For your eyes only. Sealed is a local-first privacy vault for Android and iOS.

## Workspace

```text
apps/
  sealed/          Flutter app, auto_route, theme, and platform runners
packages/
  sealed_access/   Onboarding, PIN, biometrics, decoy setup, and recovery
  sealed_vault/    Import, encrypted storage, gallery, and viewers
```

Each feature package uses `lib/screens`, `lib/widgets`, `lib/services`,
`lib/store`, and `lib/utils`. Its public Dart library exposes the screens, state,
and services the application needs.

Run from the workspace root.

```sh
flutter pub get
dart run melos bootstrap
dart run melos run generate
dart run melos run analyze
dart run melos run test
```

Run the mobile app from `apps/sealed`.

```sh
cd apps/sealed
flutter run
```

See [App and development status](README_APP_STATUS.md) for the roadmap, storage
architecture, and verification details.
