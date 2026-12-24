# Pagepile

A book tracker for iPhone. Add a book, update your page, and finished books stack up as bands of color.

- 10 books free, want-to-read unlimited. Pagepile Unlimited is $4.99 a month: no limit on books, a new stack style every month, and a page for each month of reading.
- No account, no server, no ads, no tracking. Everything stays on the phone.
- SwiftUI, iOS 18 and later, no outside packages.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Core/` | The rules with no screens: books, the free limit, the year, Goodreads files, the book list. Builds and tests on Linux. |
| `Pagepile/` | The app: `App/` (start, saving, purchase), `Look/` (colors, type, shared pieces), `Screens/`. |
| `Next/` | Stack styles for coming updates. Not in the app. |
| `Tools/` | `build_catalog.py` makes the book list, `uat.sh` tests the app on simulated iPhones and iPads. |
| `Licenses/` | Font licenses (all SIL Open Font License). |

## Running it

Open `Pagepile.xcodeproj` in Xcode 26 or later. `Pagepile.storekit` lets you test the purchase without the App Store.
Launch with `-demo 11` to open step 11 with sample books (1 to 25, debug builds only).

## Languages

Every sentence is in `Pagepile/Resources/Localizable.xcstrings` in English, Spanish (Mexico), Portuguese (Brazil) and Japanese. `Tools/words.py` fails when one is missing.

The released app is English only. The Release setting `EXCLUDED_SOURCE_FILE_NAMES = "*.xcstrings"` leaves the other languages out. Delete that line to turn them on, after:

- a fluent reader has checked the paid screen, the renewal words and Settings in each language
- the store page, its pictures, the subscription's name and the web pages are in that language
- the book list has well-known books in that language (today it holds English titles)

## Before each version goes to Apple

- Every month needs an update with a new stack style. Four are drawn and waiting in `Next/`, which is not part of the app. `Next/README.md` says how to add one.
- Turn on the billing grace period in App Store Connect. The app already handles it.

Core tests: `swift test --package-path Core` (Linux needs `libsqlite3-dev`).

## Automatic runs

- **Core tests**: on every change to `Core/`.
- **Book list**: rebuilds `catalog.sqlite` from Open Library's monthly downloads and puts it on the `catalog` branch.
- **Full test**: only when pushed to the `mac` branch or started by hand. Results land on the `results-…` branches. What is tested and why: `PROMISES.md`.

Book titles, authors, page counts and ISBNs come from [Open Library](https://openlibrary.org).
