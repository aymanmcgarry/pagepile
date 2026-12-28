# What Bookstrata promises, and the test that proves it

Core tests run on Linux after every change. The others run on simulated iPhones (`Tools/uat.sh`).

## Promises

| Promise | Where it is said | Test |
| --- | --- | --- |
| The first 10 books are free, with every feature | First screen | `tenBooksAreFreeAndTheEleventhIsRefused…`, `testBookElevenAsksOnceThenGoesIn` |
| Want to read is always free, no limit | Add a book, Settings | `wantToReadIsAlwaysFreeButStartingOneUsesAPlace`, `testSearchFindsAWellKnownBook` |
| Finishing or reading again never asks for money | Plan | `finishingAndReadingAgainNeverNeedPayment` |
| Reading a book again does not use another free book | Get help | `finishingAndReadingAgainNeverNeedPayment`, `testFirstBookFromTypingToTheStack` |
| Deleting a book frees its place | Get help, delete question | `deletingFreesAPlace`, `testFirstBookFromTypingToTheStack` |
| Your page in another paper copy, on an e-reader and in the audiobook, and back again. Free | Page, store page | `findsThePagePercentAndMinute`, `goingThereAndBackLosesNothing`, `testTheSamePlaceIsFoundInEveryCopyAndBack` |
| The lengths of your other copies are remembered | Page | `theNoteAndTheOtherCopiesAreSaved`, `testTheSamePlaceIsFoundInEveryCopyAndBack` |
| Any page can be typed, for a big jump | Page | `testAFarPageCanBeTyped` |
| One note on each book, free | Book details | `theNoteAndTheOtherCopiesAreSaved`, `testANoteIsKeptAndCanBeTakenAway` |
| Finish a book and it joins your stack | First screen | `testFirstBookFromTypingToTheStack` |
| No limit on books with Bookstrata Unlimited, $4.99 a month | Paid screen | `testBookElevenAsksOnceThenGoesIn`, `testAPaidReaderStaysUnlimitedAfterReopening` |
| A new stack style every month, in an app update. Two are there from the start | Paid screen, Stack styles | `onlyColorBandsAreFreeAndTheNewestStyleIsLast`, `testPickingALockedStyleAsksThenDrawsTheStack` |
| Your month in books, a page made from what you read | Paid screen, Year | `aMonthIsMadeFromTheReadersOwnBooks`, `testTheMonthPageAsksThenOpens` |
| Renews every month until you cancel | Paid screen | `testARenewalKeepsThePlanOn` |
| After cancelling, the paid month stays on | Settings, Get help | `testCancellingKeepsThePaidMonth` |
| When the plan ends every book stays, and can be read, changed and saved | Settings, Get help | `thePlanEndingLocksNoBook`, `testAPlanThatRanOutKeepsEveryBook` |
| A failed payment is explained, and nothing is lost | Paid screen, Settings | `testAPaymentThatFailsIsExplainedAndNothingIsLost`, `testTheGracePeriodKeepsThePlanOnWhileAppleTriesAgain` |
| The price comes from Apple | Paid screen | `testNoAppStoreMeansTryAgainAndNeverABlankPrice` |
| An earlier purchase can be restored | Paid screen, Settings | `testRestoring` |
| Not now keeps the 10 free books | Paid screen | `testCancellingChangesNothingAndSaysNothing` |
| Titles, dates, stars, pages and private notes come from Goodreads | Goodreads | `readsARealLookingExport`, `readBooksWithNoDateOrRatingStillComeIn` |
| Bring my newest 10 and want to read, free | Goodreads | `freeImportBringsTheNewestTenAndTheWholeList` |
| Any book works, even one that is not in the list | Type it in | `testFirstBookFromTypingToTheStack`, `testOddTitlesAreKeptWhole` |
| No camera, no problem | Camera refused | `testRefusingTheCameraStillLeadsToABook` |
| Opening a saved copy never removes anything | Back up my books | `importingTwiceAddsNothing`, `aDamagedFileFallsBackToTheSaveBefore` |
| A spreadsheet of every book, free | Back up my books | `everyBookComesBackFromTheSpreadsheet` |
| No account, no server, no tracking | Privacy | `random` set lists every internet address in the app: only our terms, privacy and help pages |

## Why someone comes back next week

They have read more pages, and moving the page on takes three taps and shows how far they are. When the book is done it lands on their stack, which they want to see grow. The reminder is off until they turn it on, so none of this depends on it.

## When something interrupts

Nothing the reader made may be lost.

| What happens | What the app does | Test |
| --- | --- | --- |
| No internet | Everything works except buying. The paid screen says the App Store can't be reached | `testNoAppStoreMeansTryAgainAndNeverABlankPrice`, `testWithNoPriceTheStackStaysOpen` |
| A phone call or another app while moving a page | The new page is saved at once | `testLeavingForAPhoneCallKeepsThePage` |
| The app closes while a new book is being typed | The title, author, pages and photo are still there next time | `testAHalfTypedBookSurvivesTheAppClosing` |
| Another app opens while a note is being typed | The note is saved at once, and closing the page saves it too | `testANoteIsKeptAndCanBeTakenAway` for closing |
| The app closes while a saved book is being edited | The last saved version stays. The unsaved edit is gone | By hand |
| The app closes during a purchase | Apple finishes it later, and nobody pays twice | `testAnInterruptedPurchaseFinishesLaterWithoutPayingTwice` |
| Camera permission removed later | Search and typing still work, with a way to iPhone Settings | `testRefusingTheCameraStillLeadsToABook` |
| Notification permission removed later | The reminder switch in Settings turns off, so it never says on when nothing will come | By hand |
| The phone is full | The app says it didn't save. The books that were there stay | `testAFullPhoneSaysSoAndKeepsTheBookOnScreen`, `aSaveThatFailsLeavesTheBooksThatWereThere` |
| The saved file is damaged | The save before it is used | `aDamagedFileFallsBackToTheSaveBefore` |
| The plan ends | Every book stays and can be edited, saved to a file and deleted | `thePlanEndingLocksNoBook`, `testAPlanThatRanOutKeepsEveryBook` |

## Saved data

- The file on the phone and the copy a reader saves carry a version number (`theFileOnThePhoneCarriesItsVersion`). It is 1.
- Every update must open what earlier versions saved: `opensWhatEarlierVersionsSaved` holds one real file for each version.
- The free copy holds every book, date, star, note, other-copy length and cover photo (`aSavedCopyCarriesTheCoverPhotos`). Deleting a book deletes its photo.
- “Delete all my books” in Settings removes every book, photo, half-typed book and the fallback file, always free (`erasingLeavesNoCopyBehind`, `testDeletingAllMyBooksEmptiesTheApp`). It is also offered when the saved file can't be read, so nobody gets stuck there.
- Oldest iPhone software: iOS 18.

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
| Same place, any copy | nothing known yet, all lengths known |
| My note | empty, written, taken away |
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

`testTheFirstBookIsOnTheStackWellWithinTwoMinutes` times this on a fresh install. A new person must do it within 2 minutes, which only a person can prove.

Four taps and a few letters. Updating a page is three taps: the book, a page button, then Save or Back.

## Left to a person

Real barcodes, scanning in Low Power Mode and on a warm phone, Send feedback opening the email app, notification permission removed later, a new person timed from first opening, Home Screen backup and restore, VoiceOver by ear, and a new person trying it unaided.
