# Pagepile

A book tracker for iPhone. Add a book, update your page, and finished books stack up as bands of color.

- 10 books free with every feature, want-to-read unlimited, then $9.99 once.
- No account, no server, no ads, no tracking. Everything stays on the phone.
- SwiftUI, iOS 17 and later, no outside packages.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Core/` | The rules with no screens: books, the free limit, the year, Goodreads files, the book list. Builds and tests on Linux. |
| `Pagepile/` | The app: `App/` (start, saving, purchase), `Look/` (colors, type, shared pieces), `Screens/`. |
| `Tools/` | `build_catalog.py` makes the book list, `screens.sh` builds the app and photographs all 20 steps. |
| `Licenses/` | Font licenses (all SIL Open Font License). |

## Running it

Open `Pagepile.xcodeproj` in Xcode 16 or later. `Pagepile.storekit` lets you test the purchase without the App Store.
Launch with `-demo 11` to open step 11 with sample books (1 to 20, debug builds only).

Core tests: `swift test --package-path Core` (Linux needs `libsqlite3-dev`).

## Automatic runs

- **Core tests**: on every change to `Core/`.
- **Book list**: rebuilds `catalog.sqlite` from Open Library's monthly downloads and puts it on the `catalog` branch.
- **Mac build**: only when pushed to the `mac` branch or started by hand, because Mac minutes are limited. Pictures land on the `screens` branch.

Book titles, authors, page counts and ISBNs come from [Open Library](https://openlibrary.org).
