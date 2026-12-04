# Contributing

## Branching (gitflow)

| Branch | Purpose | Merges into |
|---|---|---|
| `main` | Released code, one tag per release (`vX.Y.Z`) | — |
| `staging` | Release candidate, checked on a device/emulator | `main` |
| `develop` | Integration of finished work | `staging` |
| `feature/*`, `chore/*`, `docs/*` | One change each, branched from `develop` | `develop` |
| `hotfix/*` | Urgent fix branched from `main` | `main`, then `staging` and `develop` |

Every change lands through a pull request. `main` and `staging` are protected: PR required and CI green.

## Commits

[Conventional Commits](https://www.conventionalcommits.org/): `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`, `ci:`. Small and focused; the PR description explains the why.

## Local checks

```bash
flutter pub get
dart run tool/fetch_models.dart --yes   # optional: real model (13.8 MB, SHA-256 checked)
tool/check.sh                            # format, analyze, tests, debug APK, 16 KB check
```

Goldens are generated on Windows (CI runs tests on `windows-latest`): `flutter test --update-goldens test/goldens`.

## Releases

1. `develop` → PR to `staging`; install the APK on an emulator/device and run `flutter test integration_test -d <device>`.
2. `staging` → PR to `main`; tag `vX.Y.Z` on `main` and update `CHANGELOG.md` (Keep a Changelog, SemVer).
3. Build signed APKs with `flutter build apk --release --split-per-abi` (signing properties live outside the repo, see `android/app/build.gradle.kts`) and attach them to the GitHub Release with `SHA256SUMS.txt`.

## Rules

- No secrets, keystores, `.env` or model binaries in the repo.
- New dependencies: pin exact versions and check the license (no AGPL).
