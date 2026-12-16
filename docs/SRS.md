# OpenBudget Software Requirements Specification

## Purpose and scope

OpenBudget helps one person record transactions, plan monthly expenses, and review spending on Android or iOS. The user owns a local ledger. Core tasks must work without signing in or connecting to a network. This release excludes bank connections, automatic recurring charges, cloud backup and multi-user access.

## Functional requirements and acceptance criteria

| ID | User goal | Required behavior and acceptance check |
| --- | --- | --- |
| FR01 | Start confidently | Show branding while opening SQLite. Show dashboard placeholders while reading the first snapshot. An open or initial read failure must offer Retry without requiring a restart. A slow rate request must leave local records usable. |
| FR02 | Navigate between tasks | Provide Home, Activity, Budgets, Reports and Settings. Restore tab position when revisiting the same month. Reselecting the current tab scrolls to its start. System Back on a secondary tab returns Home once child routes have closed. |
| FR03 | Review another period | Support adjacent arrows and direct selection of a month and year from 1900 through 2200. This month returns to the device month. Cancellation leaves the period intact. Home balance includes all dates while monthly figures follow the selection. |
| FR04 | Record money | Require a positive amount with at most two decimal places, category, date and optional note up to 100 characters. Expenses reduce the balance. Editing retains the original currency. Repeat opens an editable copy dated today and only Save creates a record. |
| FR05 | Recover a deletion | Require confirmation. Offer Undo for seven seconds after deletion under normal timing. Restoring must recover date, amount, category, currency and note even if another record was added. |
| FR06 | Locate transactions | Match notes and categories without case sensitivity. Combine direction and exact category with search. Support newest, oldest, largest and smallest by magnitude. Count and net must reflect the matching records. Reset shows the entire month. |
| FR07 | Plan spending | Show category warnings from 80%, at the cap and above the cap. Copy the preceding month's limits only after confirmation. Running twice must preserve existing categories, amounts and currencies, including across January. |
| FR08 | Investigate reports | Show monthly cash flow, spending by category and comparisons. Tapping a category opens only that month's expenses for it. A salary with the same category name must stay out of the result. |
| FR09 | Control visibility | Save Hide amounts locally. Restarting must preserve masking. Editors still show actual inputs. While hidden, exporting must warn that amounts and notes are visible and allow cancellation before sharing. |
| FR10 | Review multiple currencies | Keep original denominations. Apply one snapshot to all displayed months, identify its date, and allow manual refresh. Use cached or bundled rates offline. Export the selected month in display currency. |

## Quality requirements

- QR01. Never send ledger entries with rate requests. Sharing requires a user action. Inform users that uninstalling may remove local data and CSV contains readable values.
- QR02. Announce loading through semantics. Disable placeholder pulsing when the system requests reduced motion. Avoid artificial startup timers.
- QR03. A fresh install must support an empty ledger. Existing installations must retain records and preferences. Repeated budget copying must be atomic.
- QR04. Verify the main journeys at 390 × 844 logical pixels. Check smaller phones, landscape, large text, screen readers and platform launch screens on devices before distribution.

## Verification

Run flutter analyze and flutter test. The app and currency suites cover arithmetic, dates, validation, persistence, exports and rate conversion. The journeys suite covers FR02–FR09 in representative flows and QR02 reduced motion. For manual acceptance, launch in airplane mode, simulate unavailable storage and retry, check year boundaries, change text size, restart with masking enabled and inspect an exported test month using fictional data. Record device and OS for each run.

## Planning and capture requirements

| ID | User task | Acceptance check |
| --- | --- | --- |
| FR11 | Save for a goal | A TZS 1,500,000 target with TZS 750,000 contributed shows 50%. History, deadline and the projected date survive reopening. Correcting a payment recalculates progress. |
| FR12 | Prepare a recurring entry | Create a weekly, monthly, quarterly or yearly schedule. Only confirmation posts the draft. Skipping advances once and stopping keeps posted entries. A January 31 anchor returns to March 31 after February. Show upcoming bills in-app and request device notifications. |
| FR13 | Scan an expense | Capture or choose an image. Extract merchant, numeric date, total and recognizable items locally. Allow corrections or cancellation. Only Save writes the expense. Test on physical devices with permission granted and denied. |
| FR14 | Investigate unusual spending | With at least two active weeks averaging TZS 20,000 and TZS 75,000 this week, Home must offer the related transactions for review. Exclude future records and income. |
| FR15 | Track loans | Support both directions, principal, optional fixed annual simple interest, monthly schedule, partial repayments, balance and reminder for the next installment. Full repayment must clear the reminder. |

Goal contributions and loan repayments update their own histories. Neither creates a cash entry. A recurring savings transaction does not automatically update a goal. These tools do not initiate transfers.
