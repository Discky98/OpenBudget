# OpenBudget

Personal finance tracker for Android and iOS built with Flutter and SQLite. The app starts with an empty local ledger and works offline.

[Software requirements](docs/SRS.md) · [Software design](docs/SDD.md)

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

OpenBudget shows its logo while opening local storage, then a dashboard outline while reading the ledger. On fast devices these can pass quickly. If storage fails, check free space and tap **Retry**.

Switch tabs to return to where you were reading. Tap the active tab again to jump to the top. Android Back returns from a secondary tab to Home after closing any open editor, menu or keyboard.


- **Settings** lets you switch between 49 currencies at any time. New entries use the selected currency. Existing entries and limits retain their original denominations when edited. Older databases inherit the previous currency or KES.
- The app downloads a public USD rate table from [Currency API](https://github.com/fawazahmed0/exchange-api) on launch or manual refresh. The request includes no transaction data. Settings shows the rate date. Offline, the last valid snapshot or a bundled snapshot from 2026-12-14 is used.
- Converted balances and reports are estimates using the same rates across all months. They can change on refresh. Inputs allow two decimals for all currencies. CSV uses six decimal places to retain small converted amounts.
- **Home** shows the sum of all recorded transactions, including future dates. The income and spending cards follow the selected month. Use the arrows to move one month, or tap the month name to choose a year and month. Select **This month** to return to the current period.
- **Activity** combines note search, income or expense filters and categories. Tap **Newest** to change the order. Largest and smallest compare absolute amounts. The count and net follow the filters. Tap **Reset** to clear them. The Home search icon opens a fresh search.
- **Repeat an entry** by tapping it and choosing the copy icon. Check the new date, amount and note, then save. This makes one additional transaction in the original currency. For a deletion, confirm the trash action and tap **Undo** in the message if needed.
- **Budgets** sets a category limit for the selected month. Alerts appear inside the app at 80%, at the limit and above it. Tap **Copy last month’s limits** to fill only missing categories from the previous month.
- **Reports** compares spending with the preceding month and shows net cash flow, savings rate and category shares. Tap a category bar to open the expenses behind it. Use the share sheet to export that month's records.

The eye control and **Settings → Hide amounts** remember your choice across launches. Editing still shows amounts. When amounts are hidden, CSV export asks for confirmation because the file contains amounts and notes. SQLite uses app-private storage without application-level encryption. There is no cloud sync or restore. Save exports securely before uninstalling.

## Planning and receipt tools

Tap the menu icon at the top left of any main tab, or swipe right from the left edge. Under **Planning & tools**, open Savings goals, Recurring bills, Debts & loans or Scan receipt. Back returns to your previous tab. The four shortcuts are also available on Home. Select TZS or another currency in Settings before creating a plan. Existing plans keep their original currency.

- **Goals** records contributions without moving money. Set a target and deadline. After one elapsed day with a contribution, the estimated finish uses your daily average since creation. Expand History to review or correct contributions.
- **Bills** prepares one entry at a time, weekly, monthly, quarterly or yearly. Choose a reminder 1, 2, 3 or 7 days ahead. Review and save to post an entry, skip it or stop the schedule. A savings entry here is a ledger transaction and does not update Goals.
- **Scan** takes a photo or reads a selected image on the device. Review the merchant, date, amount, category and item text. Numeric dates use year-first or day-first order. Missing dates default to today. Item recognition depends on layout. Verify the currency before saving. Item text remains in the editor and is excluded from the monthly CSV.
- **Loans** tracks money owed in either direction. Enter the principal, optional annual simple interest, number of monthly installments and first due date. Payments reduce the earliest unpaid installment first. The schedule uses fixed interest for the full term. It does not model compounding, fees or early payoff discounts. Recording repayments and savings leaves your cash ledger unchanged.

Allow device notifications for the next outstanding bill or installment. Loans use a two-day lead. The operating system controls delivery. Review overdue entries in the app. This software does not move funds.

Home highlights current-week expense categories at least 50% above the average of the previous four weeks with spending in that category. At least two of those weeks must have activity. Tap an alert to review the underlying entries.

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
