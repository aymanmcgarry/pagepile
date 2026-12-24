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
| No limit on books with Pagepile Unlimited, $4.99 a month | Paid screen | `testBookElevenAsksOnceThenGoesIn`, `testAPaidReaderStaysUnlimitedAfterReopening` |
| A new stack style every month, in an app update. Two are there from the start | Paid screen, Stack styles | `onlyColorBandsAreFreeAndTheNewestStyleIsLast`, `testPickingALockedStyleAsksThenDrawsTheStack` |
| Your month in books, a page made from what you read | Paid screen, Year | `aMonthIsMadeFromTheReadersOwnBooks`, `testTheMonthPageAsksThenOpens` |
| Renews every month until you cancel | Paid screen | `testARenewalKeepsThePlanOn` |
| After cancelling, the paid month stays on | Settings, Get help | `testCancellingKeepsThePaidMonth` |
| When the plan ends every book stays, and can be read, changed and saved | Settings, Get help | `thePlanEndingLocksNoBook`, `testAPlanThatRanOutKeepsEveryBook` |
| A failed payment is explained, and nothing is lost | Paid screen, Settings | `testAPaymentThatFailsIsExplainedAndNothingIsLost`, `testTheGracePeriodKeepsThePlanOnWhileAppleTriesAgain` |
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
- After a refund, or when the plan ends, the limit returns. Every book stays and can still be edited, finished, read again and saved to a file.
- Stack styles other than color bands, and the month pages, need the plan. The chosen style comes back if the reader subscribes again.
- Every style in the app can be used today. Nothing waits for a date, and the app shows nothing that is still to come. The next styles are in `Next/`, outside the app.
- The price page shows by itself once ever: after the reader first moves a page on or puts a finished book on the stack, and has seen My stack. Not for subscribers, not if they have seen the price before, not without a price, never with the rating question. Tests: `testThePricePageComesOnceAfterTheFirstResult`, `testThePricePageStaysAwayOnceSeenAnotherWay`, `testWithNoPriceTheStackStaysOpen`.
- Apple's rating question can only follow finishing a book that was being read: the 2nd, 10th and 30th time. Never while setting up.
- Before iPhone asks about the camera or notifications, one screen with one "Continue" button says why.

## Screens and the states that are checked

| Screen | States |
| --- | --- |
| My stack | empty, one book being read, normal, 2,000 books, free, paid |
| Want to read | empty, normal, free, paid |
| Add a book | nothing typed, found, not found |
| Scan | asking, allowed, refused |
| Page | with and without a page count |
| Year | empty, normal, another country's dates |
| Paid screen | by itself once, from book 11, from a style, from a month, price, no App Store, waiting for approval, payment problem, bought |
| Stack styles | free, paid |
| Month in books | one book, several books |
| Settings | free, renews, cancelled, payment problem, ended |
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
