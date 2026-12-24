# What Pagepile promises, and the test that proves it

Core tests run on Linux after every change. The others run on simulated iPhones (`Tools/uat.sh`).

## Promises

| Promise | Where it is said | Test |
| --- | --- | --- |
| The first 10 books are free, with every feature | First screen | `tenBooksAreFreeAndTheEleventhIsRefused…`, `testBookElevenAsksOnceThenGoesIn` |
| Want to read is always free, no limit | Add a book, Settings | `wantToReadIsAlwaysFreeButStartingOneUsesAPlace`, `testSearchFindsAWellKnownBook` |
| Finishing or reading again never asks for money | Plan | `finishingAndReadingAgainNeverNeedPayment` |
| Reading a book again does not use another free book | Get help | `finishingAndReadingAgainNeverNeedPayment`, `testFirstBookFromTypingToTheStack` |
| Deleting a book frees its place | Get help, delete question | `deletingFreesAPlace`, `testFirstBookFromTypingToTheStack` |
| Finish a book and it joins your stack | First screen | `testFirstBookFromTypingToTheStack` |
| Unlimited books, paid once, no subscription | Paid screen | `testBookElevenAsksOnceThenGoesIn`, `testAPaidReaderStaysUnlimitedAfterReopening` |
| The price comes from Apple | Paid screen | `testNoAppStoreMeansTryAgainAndNeverABlankPrice` |
| An earlier purchase can be restored | Paid screen, Settings | `testRestoring` |
| Not now keeps the 10 free books | Paid screen | `testCancellingChangesNothingAndSaysNothing` |
| Titles, dates, stars and pages come from Goodreads | Goodreads | `readsARealLookingExport`, `readBooksWithNoDateOrRatingStillComeIn` |
| Bring my newest 10 and want to read, free | Goodreads | `freeImportBringsTheNewestTenAndTheWholeList` |
| Any book works, even one that is not in the list | Type it in | `testFirstBookFromTypingToTheStack`, `testOddTitlesAreKeptWhole` |
| No camera, no problem | Camera refused | `testRefusingTheCameraStillLeadsToABook` |
| Opening a saved copy never removes anything | Back up my books | `importingTwiceAddsNothing`, `aDamagedFileFallsBackToTheSaveBefore` |
| No account, no server, no tracking | Privacy | `random` set lists every internet address in the app: only our terms, privacy and help pages |

## Limits

- Books 1 to 10 are free. A book counts once it is being read or finished.
- Book 11 opens the paid screen before anything changes. "Not now" loses nothing.
- After a refund the limit returns, and every book stays and can still be edited.

## Screens and the states that are checked

| Screen | States |
| --- | --- |
| My stack | empty, one book being read, normal, 2,000 books, free, paid |
| Want to read | empty, normal, free, paid |
| Add a book | nothing typed, found, not found |
| Scan | asking, allowed, refused |
| Page | with and without a page count |
| Year | empty, normal, another country's dates |
| Paid screen | price, no App Store, waiting for approval, bought |
| Goodreads | start, found, nothing new |

## From first open to first result

| Step | Why it exists |
| --- | --- |
| First screen: Add your first book | Says what the app does |
| Type a few letters | The app has to know which book |
| Tap the book | Same |
| Reading it now, Finished it or Want to read | Decides where it goes and shows what it costs |

Four taps and a few letters. Updating a page is two taps: the book, then a page button.

## Left to a person

Real barcodes, Home Screen backup and restore, VoiceOver by ear, and a new person trying it unaided.
