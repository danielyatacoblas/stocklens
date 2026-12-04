# Security policy

## Supported versions

Only the latest release on the [Releases page](https://github.com/danielyatacoblas/stocklens/releases/latest) gets fixes.

## Reporting a vulnerability

Please report it privately with [GitHub private vulnerability reporting](https://github.com/danielyatacoblas/stocklens/security/advisories/new). Don't open a public issue. Include the version, the device and steps to reproduce. You will get an answer within 7 days.

## What the app does with data

- **Camera frames stay on the phone.** They are converted and run through the model in memory; no frame is written to disk or sent anywhere.
- **No network.** The app has no backend, no analytics and no crash reporting. Fonts are bundled and runtime font fetching is disabled.
- **Permissions:** `CAMERA` only. The camera plugin's audio and storage permissions are removed in the Android manifest.
- **Files the app writes** (app-private storage): benchmark exports (CSV/JSON), shelf report CSVs, the theme preference and the onboarding flag.

## Release integrity

- Release APKs are signed with the author's key. The key and its passwords are not in this repository; CI builds use the debug key.
- Every release attaches `SHA256SUMS.txt`. Check a download with `sha256sum -c SHA256SUMS.txt` (or `Get-FileHash` on Windows).
- The model is downloaded by `tool/fetch_models.dart` and checked against a pinned SHA-256 before use.
