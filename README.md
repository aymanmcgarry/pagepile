# Bookstrata

A book tracker for iPhone. Add a book, update your page, and finished books stack up as bands of color.

- 10 books free, want-to-read unlimited. Bookstrata Unlimited is $4.99 a month: no limit on books, a new stack style every month, and a page for each month of reading.
- No account, no server, no ads, no tracking. Everything stays on the phone.
- SwiftUI, iOS 18 and later, no outside packages.

## Where things are

| Folder | What it holds |
| --- | --- |
| `Core/` | The rules with no screens: books, the free limit, the year, Goodreads files, the book list. Builds and tests on Linux. |
| `Bookstrata/` | The app: `App/` (start, saving, purchase), `Look/` (colors, type, shared pieces), `Screens/`. |
| `Next/` | Stack styles for coming updates. Not in the app. |
| `Tools/` | `build_catalog.py` makes the book list, `uat.sh` tests the app on simulated iPhones and iPads. `AppRules/` tests the app's own model without a Mac. `break_lines.py` and `break_screens.py` break the app on purpose and list what no test notices. `compare.swift` finds pages that look different from the approved pictures. |
| `Tools/every_if.py` | Breaks every condition and every step in the screens, found by itself, and tries the tests that come past each one. `Tools/uat.sh screens` runs it on a Mac |
| `Licenses/` | Font licenses (all SIL Open Font License). |

## Running it

Open `Bookstrata.xcodeproj` in Xcode 26 or later. `Bookstrata.storekit` lets you test the purchase without the App Store.
Launch with `-demo 11` to open step 11 with sample books (1 to 26, debug builds only).

## Languages

Every sentence is in `Bookstrata/Resources/Localizable.xcstrings` in English and ten other languages. `es` is the Spanish of Mexico and Latin America, `es-ES` is Spain's, `fr` is for France and Canada. `Tools/words.py` fails when one is missing.

The released app is English only. The Release setting `EXCLUDED_SOURCE_FILE_NAMES = "*.xcstrings Arabic-*.ttf"` leaves the other languages and the Arabic letters out. They go live in two updates: first Spanish (Mexico), Portuguese (Brazil), Japanese and German, then French, Spanish (Spain), Italian, Korean, Traditional Chinese and Arabic. To turn some on, delete that line and run `Tools/words.py --keep es,pt-BR,ja,de` in the release branch, which takes the others out of the lists. A language goes live only after:

- a fluent reader has checked the paid screen, the renewal words and Settings in each language
- the store page, its pictures, the subscription's name and the web pages are in that language
- the book list has well-known books in that language (today it holds English titles)

## Before each version goes to Apple

- Every month needs an update with a new stack style. Four are drawn and waiting in `Next/`, which is not part of the app. `Next/README.md` says how to add one.
- Turn on the billing grace period in App Store Connect. The app already handles it.

## Arabic

The Arabic app runs from right to left. Its letters are Alexandria and El Messiri (SIL Open Font License), saved as `Arabic-*.ttf` with more room above and below each line. Dates always use the calendar the app counts in, numbers use the reader's own digits, and a typed `١٢٠` is page 120. A cover and a spine follow their own title, so an English book keeps its fold on the left. `Tools/uat.sh arabic` opens every screen.

Core tests: `swift test --package-path Core` (Linux needs `libsqlite3-dev`). The app's own model: `swift test --package-path Tools/AppRules`.

## Automatic runs

- **Core tests**: on every change to `Core/`.
- **Book list**: rebuilds `catalog.sqlite` from Open Library's monthly downloads and puts it on the `catalog` branch.
- **Full test**: only when pushed to the `mac` branch or started by hand. Results land on the `results-…` branches. What is tested and why: `PROMISES.md`.

Book titles, authors, page counts and ISBNs come from [Open Library](https://openlibrary.org).
