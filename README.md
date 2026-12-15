# OpenBudget

Personal finance tracker for Android and iOS built with Flutter and SQLite. The app starts with an empty local ledger and works offline.

## Run

Use Flutter with Dart 3.11 or newer. Connect an Android device or start an emulator. An iOS build requires macOS and Xcode.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Compact Android packages

In PowerShell run `./build-android.ps1` to produce `dist/OpenBudget-arm64-v8a.apk` for modern Android phones. Use `-Architecture all` to keep the 32-bit ARM and x86-64 builds too. Install just the APK matching the device. The underlying command is `flutter build apk --release --split-per-abi`.

The local release build uses the development signing key. Configure your own production signing before distributing it. Run `flutter clean` after packaging to reclaim build cache space. The copies under `dist` are preserved.

## Everyday use

- **Settings** lets you switch between 49 currencies at any time. New entries use the selected currency. Existing entries and limits retain their original denominations when edited. Older databases inherit the previous currency or KES.
- The app downloads a public USD rate table from [Currency API](https://github.com/fawazahmed0/exchange-api) on launch or manual refresh. The request includes no transaction data. Settings shows the rate date. Offline, the last valid snapshot or a bundled snapshot from 2026-12-14 is used.
- Converted balances and reports are estimates using the same rates across all months. They can change on refresh. Inputs allow two decimals for all currencies. CSV uses six decimal places to retain small converted amounts.
- **Home** shows the sum of all recorded transactions, including future dates. The income and spending cards follow the selected month. Tap the month to return to today.
- **Activity** filters by type and searches notes and categories. Tap an entry to edit or delete it.
- **Budgets** sets a category limit for the selected month. Alerts appear inside the app at 80%, at the limit and above it.
- **Reports** compares spending with the preceding month and shows net cash flow, savings rate and category shares. Use the share sheet to export that month's records.

The eye control hides amounts on the dashboard for the current session. Editing and CSV export still expose values. SQLite uses app-private storage without application-level encryption. There is no cloud sync or restore. Save exports securely before uninstalling.

## Neon-compatible development database

The optional mock uses PGlite to run PostgreSQL in memory. It never reads the mobile ledger. Use Node.js 22 or newer.

```sh
cd mock
npm ci
npm test
```

The script loads `schema.sql` and `seed.sql`, verifies two months of fictional data and discards the database. To inspect the SQL on Neon, run both files in order in the same session on an isolated development branch. The schema uses the first day of each month for limits. SQLite uses YYYY-MM.

This is a single-user development schema. Keep database credentials out of the app. A hosted multi-user service would need authentication, data isolation and a sync protocol.

## Contributing

Start each feature on a branch from `develop`. Push one file per commit and open a pull request against `develop`.
